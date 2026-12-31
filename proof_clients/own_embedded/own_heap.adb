--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with System.Storage_Elements; use System.Storage_Elements;

package body Own_Heap
  with SPARK_Mode
is
   procedure Check_Buffer (Size : System.Heap.Bytes; Good : out Boolean) is
      Buffer : System.Address;
      Room   : System.Heap.Bytes;
      Done   : Boolean;
   begin
      Buffer := System.Heap.Allocate (Size);
      Good := Buffer /= System.Null_Address;

      if Good then
         pragma Assert (To_Integer (Buffer) mod 8 = 0);
         pragma Assert (To_Integer (Buffer) >= 8);
         pragma Assert (To_Integer (Buffer) + Size >= To_Integer (Buffer));
         --  The end of the buffer does not wrap around
         Room := System.Heap.Capacity (Buffer);
         pragma Assert (Room mod 8 = 0);
         pragma Assert (To_Integer (Buffer) + Room >= To_Integer (Buffer));
      end if;

      System.Heap.Release (Buffer, Done);
      pragma Assert (if Done then Good);

      Room := System.Heap.Capacity (To_Address (4));
      pragma Assert (Room = 0);
      System.Heap.Release (System.Null_Address, Done);
      pragma Assert (not Done);
   end Check_Buffer;

end Own_Heap;
