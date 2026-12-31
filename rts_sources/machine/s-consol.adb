--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with System.Console_Block;
with System.Console_Ring;   use System.Console_Ring;
with System.Interrupt_Lock;

package body System.Console
  with SPARK_Mode,
       Refined_State => (State => (Up_Write, Up_Read, Down_Write, Down_Read,
                                   Up_Data, Down_Data, Lost))
is
   package Block renames System.Console_Block;

   type Word is mod 2 ** Integer'Size;
   for Word'Size use Integer'Size;

   --  A disabled channel still has a ring for the proof; static conditions on
   --  Has_Output and Has_Input keep the code from using it.

   Up_Size   : constant Ring_Size := Block.Up_Size;
   Down_Size : constant Ring_Size := Block.Down_Size;

   type Storage is array (Offset range <>) of Character
     with Volatile_Components;

   --  The memory is declared in System.Console_Block; these are views of it.
   --  A debug probe may change the read position of the output and the write
   --  position of the input at any time. A processor of 8 bits needs two
   --  instructions for a position, so an interrupt that uses the console could
   --  come between them: positions are read and written under the lock.

   Up_Write   : Word with Volatile, Async_Readers, Async_Writers,
     Effective_Writes, Import,
     Address => Block.Up_Write_Address;
   Up_Read    : Word with Volatile, Async_Readers, Async_Writers,
     Effective_Writes, Import,
     Address => Block.Up_Read_Address;
   Down_Write : Word with Volatile, Async_Readers, Async_Writers,
     Effective_Writes, Import,
     Address => Block.Down_Write_Address;
   Down_Read  : Word with Volatile, Async_Readers, Async_Writers,
     Effective_Writes, Import,
     Address => Block.Down_Read_Address;
   Up_Data    : Storage (0 .. Up_Size - 1) with Volatile, Async_Readers, Async_Writers,
     Effective_Writes, Import,
     Address => Block.Up_Data_Address;
   Down_Data  : Storage (0 .. Down_Size - 1) with Volatile, Async_Readers, Async_Writers,
     Effective_Writes, Import,
     Address => Block.Down_Data_Address;
   Lost       : Word with Volatile, Async_Readers, Async_Writers,
     Effective_Writes, Import, Address => Block.Lost_Address;

   function To_Offset (Position : Word; Size : Ring_Size) return Offset is
     (if Position < Word (Size) then Offset (Position) else 0)
     with Post => To_Offset'Result < Size;
   --  What a probe writes is not trusted: a position outside of the buffer
   --  counts as 0.

   ---------
   -- Put --
   ---------

   procedure Put (Item : Character) is
      Before      : Interrupt_Lock.Previous;
      Write, Read : Word;
      Count       : Word;
      At_Write    : Offset;
   begin
      if Has_Output then
         Interrupt_Lock.Acquire (Before);
         Write := Up_Write;
         Read  := Up_Read;
         At_Write := To_Offset (Write, Up_Size);
         if Is_Full (At_Write, To_Offset (Read, Up_Size), Up_Size) then
            Count := Lost;
            if Count < Word'Last then
               Lost := Count + 1;
            end if;
         else
            --  First the byte, then the position that makes it visible
            Up_Data (At_Write) := Item;
            Up_Write := Word (Next (At_Write, Up_Size));
         end if;
         Interrupt_Lock.Release (Before);
      end if;
   end Put;

   -----------------
   -- Input_Ready --
   -----------------

   function Input_Ready return Boolean is
      Before      : Interrupt_Lock.Previous;
      Write, Read : Word;
   begin
      Interrupt_Lock.Acquire (Before);
      Write := Down_Write;
      Read  := Down_Read;
      Interrupt_Lock.Release (Before);
      return Has_Input
        and then To_Offset (Write, Down_Size) /= To_Offset (Read, Down_Size);
   end Input_Ready;

   -------------
   -- Try_Get --
   -------------

   procedure Try_Get (Item : out Character; Found : out Boolean) is
      Before      : Interrupt_Lock.Previous;
      Write, Read : Word;
      At_Read     : Offset;
   begin
      Item  := ASCII.NUL;
      Found := False;
      if Has_Input then
         Interrupt_Lock.Acquire (Before);
         Write   := Down_Write;
         Read    := Down_Read;
         At_Read := To_Offset (Read, Down_Size);
         if To_Offset (Write, Down_Size) /= At_Read then
            Item      := Down_Data (At_Read);
            Down_Read := Word (Next (At_Read, Down_Size));
            Found     := True;
         end if;
         Interrupt_Lock.Release (Before);
      end if;
   end Try_Get;

   ---------------
   -- Available --
   ---------------

   function Available return Natural is
      Before      : Interrupt_Lock.Previous;
      Write, Read : Word;
   begin
      Interrupt_Lock.Acquire (Before);
      Write := Up_Write;
      Read  := Up_Read;
      Interrupt_Lock.Release (Before);
      return (if Has_Output
              then Used (To_Offset (Write, Up_Size),
                         To_Offset (Read, Up_Size), Up_Size)
              else 0);
   end Available;

   ----------
   -- Read --
   ----------

   procedure Read (Into : out Byte_Array; Last : out Integer) is
      Before      : Interrupt_Lock.Previous;
      Stop, Start : Word;
      Position    : Offset;
      Finish      : Offset;
      Item        : Character;
   begin
      Last := Into'First - 1;
      if Has_Output then
         Interrupt_Lock.Acquire (Before);
         Stop     := Up_Write;
         Start    := Up_Read;
         Interrupt_Lock.Release (Before);
         Finish   := To_Offset (Stop, Up_Size);
         Position := To_Offset (Start, Up_Size);
         while Position /= Finish and then Last < Into'Last loop
            pragma Loop_Invariant (Position < Up_Size);
            pragma Loop_Invariant (Last in Into'First - 1 .. Into'Last - 1);
            pragma Loop_Invariant
              (Last - (Into'First - 1) + Used (Finish, Position, Up_Size)
                 = Used (Finish, Position'Loop_Entry, Up_Size));
            pragma Loop_Invariant
              (for all I in Into'First .. Last => Into (I)'Initialized);
            pragma Loop_Variant (Increases => Last);
            Lemma_Pop (Finish, Position, Up_Size);
            Item := Up_Data (Position);
            Last := Last + 1;
            Into (Last) := Character'Pos (Item);
            Position := Next (Position, Up_Size);
         end loop;
         --  Only now may the writer use the space again
         Interrupt_Lock.Acquire (Before);
         Up_Read := Word (Position);
         Interrupt_Lock.Release (Before);
      end if;
   end Read;

   -------------
   -- Dropped --
   -------------

   function Dropped return Interfaces.Unsigned_32 is
      Before : Interrupt_Lock.Previous;
      Count  : Word;
   begin
      Interrupt_Lock.Acquire (Before);
      Count := Lost;
      Interrupt_Lock.Release (Before);
      return (if Has_Output then Interfaces.Unsigned_32 (Count) else 0);
   end Dropped;

   ----------
   -- Feed --
   ----------

   procedure Feed (Data : Byte; Accepted : out Boolean) is
      Before      : Interrupt_Lock.Previous;
      Write, Read : Word;
      At_Write    : Offset;
   begin
      Accepted := False;
      if Has_Input then
         Interrupt_Lock.Acquire (Before);
         Write    := Down_Write;
         Read     := Down_Read;
         At_Write := To_Offset (Write, Down_Size);
         if not Is_Full (At_Write, To_Offset (Read, Down_Size), Down_Size) then
            Down_Data (At_Write) := Character'Val (Data);
            Down_Write := Word (Next (At_Write, Down_Size));
            Accepted   := True;
         end if;
         Interrupt_Lock.Release (Before);
      end if;
   end Feed;

end System.Console;
