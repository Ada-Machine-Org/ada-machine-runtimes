--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Console: the character channel of the runtime, two ring buffers in
--  RAM (README section 10.3, decision D15). System.Text_IO is its producer of
--  output and its reader of input; applications see Console_FIFO.
--
--  Any task and any interrupt handler may write. Each byte is stored with
--  interrupts masked, so bytes of two writers may alternate but are not lost.

with Interfaces;
with Rts_Config;

package System.Console
  with SPARK_Mode, Preelaborate,
       Abstract_State =>
         (State with External =>
            (Async_Readers, Async_Writers, Effective_Writes)),
       Initializes    => State
is
   use type Interfaces.Unsigned_32;

   subtype Byte is Interfaces.Unsigned_8;
   type Byte_Array is array (Natural range <>) of Byte;

   Has_Output : constant Boolean := Rts_Config.Console_Size > 0;
   Has_Input  : constant Boolean := Rts_Config.Console_Input_Size > 0;

   function Capacity return Natural is
     (if Has_Output then Integer'Max (Rts_Config.Console_Size, 2) - 1 else 0)
     with Global => null;
   --  One byte of the ring stays free. The smallest ring has two.

   --  Used by the runtime

   procedure Put (Item : Character)
     with Global => (In_Out => State), Always_Terminates;
   --  Stores Item, or counts it as dropped. Never waits.

   function Input_Ready return Boolean
     with Volatile_Function, Global => (Input => State),
          Post => (if Input_Ready'Result then Has_Input);

   procedure Try_Get (Item : out Character; Found : out Boolean)
     with Global => (In_Out => State), Always_Terminates,
          Post => (if Found then Has_Input else Item = ASCII.NUL);

   --  Used by the application, through Console_FIFO

   function Available return Natural
     with Volatile_Function, Global => (Input => State),
          Post => Available'Result <= Capacity;

   procedure Read (Into : out Byte_Array; Last : out Integer)
     with Global => (In_Out => State),
          Relaxed_Initialization => Into,
          Always_Terminates,
          Pre  => Into'Last < Natural'Last,
          Post => Last in Into'First - 1 .. Integer'Max (Into'First - 1,
                                                         Into'Last)
            and then Last - (Into'First - 1) <= Capacity
            and then (for all I in Into'First .. Last => Into (I)'Initialized);

   function Dropped return Interfaces.Unsigned_32
     with Volatile_Function, Global => (Input => State),
          Post => Dropped'Result
                    <= (if Has_Output then 2 ** Integer'Size - 1 else 0);

   procedure Feed (Data : Byte; Accepted : out Boolean)
     with Global => (In_Out => State), Always_Terminates,
          Post => (if Accepted then Has_Input);

end System.Console;
