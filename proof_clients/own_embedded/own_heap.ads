--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Own_Heap: an application that takes memory from the heap of the runtime for
--  a buffer of its own.
--  Runtime: any with the embedded profile, for example embedded_rp2350.

with System.Heap;

package Own_Heap
  with SPARK_Mode
is
   use type System.Address;

   procedure Check_Buffer (Size : System.Heap.Bytes; Good : out Boolean)
     with Always_Terminates;

end Own_Heap;
