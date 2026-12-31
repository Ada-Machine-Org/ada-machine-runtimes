--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with System.Heap_Blocks;
with System.Soft_Links;

package body System.Heap
  with SPARK_Mode    => Off,
       Refined_State => (Memory => null)
is
   use System.Heap_Blocks;
   use System.Soft_Links;
   use System.Storage_Elements;

   Heap_Start : Character
     with Import, Convention => C, External_Name => "__heap_start";
   Heap_End   : Character
     with Import, Convention => C, External_Name => "__heap_end";

   Total : Count := 0;
   --  Units of the heap; 0 until the first call, or if there is no memory

   Largest : constant := (Count'Last - 2) * Unit_Bytes;

   function First return Integer_Address is
     ((To_Integer (Heap_Start'Address) + Unit_Bytes - 1)
         / Unit_Bytes * Unit_Bytes);
   --  Address of the first unit

   procedure Prepare;
   --  Sets Total and makes one block of the heap, once. Under the lock.

   function Header (Item : Address) return Count is
     (if To_Integer (Item) mod Unit_Bytes = 0
        and then To_Integer (Item) > First
        and then (To_Integer (Item) - First) / Unit_Bytes <= Bytes (Total)
      then Count ((To_Integer (Item) - First) / Unit_Bytes) - 1
      else Count'Last);
   --  The unit before Item; Count'Last if Item cannot be from this heap

   -------------
   -- Prepare --
   -------------

   procedure Prepare is
      Last : constant Integer_Address := To_Integer (Heap_End'Address);
   begin
      if Total = 0 and then Last >= First + Unit_Bytes then
         Total := Count (Bytes'Min ((Last - First) / Unit_Bytes,
                                    Bytes (Count'Last)));

         declare
            Mem : Blocks (0 .. Total - 1)
              with Import, Address => To_Address (First);
         begin
            Format (Mem);
         end;
      end if;
   end Prepare;

   --------------
   -- Allocate --
   --------------

   function Allocate (Size : Bytes) return Address is
      Unit : Count := Count'Last;
   begin
      if Size > Largest then
         return Null_Address;
      end if;

      Lock_Task.all;
      Prepare;

      if Total > 0 then
         declare
            Mem : Blocks (0 .. Total - 1)
              with Import, Address => To_Address (First);
         begin
            Allocate
              (Mem    => Mem,
               Needed => 1 + Count ((Size + Unit_Bytes - 1) / Unit_Bytes),
               Result => Unit);
         end;
      end if;

      Unlock_Task.all;

      return (if Unit < Total
              then To_Address (First + (Bytes (Unit) + 1) * Unit_Bytes)
              else Null_Address);
   end Allocate;

   -------------
   -- Release --
   -------------

   procedure Release (Item : Address; Done : out Boolean) is
   begin
      Done := False;
      Lock_Task.all;

      if Total > 0 then
         declare
            Mem : Blocks (0 .. Total - 1)
              with Import, Address => To_Address (First);
         begin
            Release (Mem, Header (Item), Done);
         end;
      end if;

      Unlock_Task.all;
   end Release;

   --------------
   -- Capacity --
   --------------

   function Capacity (Item : Address) return Bytes is
      Unit : Count;
      Room : Bytes := 0;
   begin
      --  The lock, because Item may be no memory in use any more, and another
      --  task may be giving it out again

      Lock_Task.all;
      Unit := Header (Item);

      if Unit < Total then
         declare
            Mem : Blocks (0 .. Total - 1)
              with Import, Address => To_Address (First);
         begin
            if In_Use (Mem, Unit) then
               Room := Bytes (Length (Mem, Unit) - 1) * Unit_Bytes;
            end if;
         end;
      end if;

      Unlock_Task.all;
      return Room;
   end Capacity;

end System.Heap;
