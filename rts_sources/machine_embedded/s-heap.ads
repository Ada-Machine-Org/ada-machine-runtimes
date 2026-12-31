--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Heap: the heap of the runtime, all memory between __heap_start and
--  __heap_end of the linker script. "new" and Unchecked_Deallocation come here
--  through System.Memory, exceptions through System.Exceptions.Reserve.
--
--  Nothing here raises an exception, and nothing has to be initialized before
--  the first call. The global lock of System.Soft_Links protects the heap, so
--  a call may come from any task and from a protected handler. The time of
--  Allocate grows with the number of blocks; that of Release is constant.

with System.Storage_Elements;

package System.Heap
  with SPARK_Mode, Preelaborate,
       Abstract_State =>
         (Memory with External =>
            (Async_Readers, Async_Writers, Effective_Writes)),
       Initializes    => Memory
is
   use type System.Storage_Elements.Integer_Address;

   subtype Bytes is System.Storage_Elements.Integer_Address;
   --  A number of bytes. Not Storage_Count, as the request of a program may be
   --  larger than that: it gets Null_Address, not a failed check.

   Alignment : constant := 8;
   --  Of all memory from this heap, on every processor. Where a type needs
   --  more, the memory has more. That is not said here: GNATprove takes
   --  Standard'Maximum_Alignment from the host, unless it is given a
   --  description of the target, and would believe too much.

   function Is_Possible (Item : Address) return Boolean is
     (Item /= Null_Address
      and then System.Storage_Elements.To_Integer (Item) mod Alignment = 0)
     with Ghost, Global => null;
   --  Allocate can return Item, as far as its value shows

   function Allocate (Size : Bytes) return Address
     with Side_Effects, Global => (In_Out => Memory), Always_Terminates,
          Post => Allocate'Result = Null_Address
            or else
              (Is_Possible (Allocate'Result)
               and then Size <= Bytes'Last - System.Storage_Elements.To_Integer
                                               (Allocate'Result));
   --  Memory for Size bytes with the greatest alignment that types can have.
   --  Null_Address if there is no block of that size. Size 0 gives memory of
   --  its own too.

   procedure Release (Item : Address; Done : out Boolean)
     with Global => (In_Out => Memory), Always_Terminates,
          Post => (if Done then Is_Possible (Item));
   --  Gives back what Allocate has returned. Not Done, and nothing changed, if
   --  Item is not memory in use.

   function Capacity (Item : Address) return Bytes
     with Volatile_Function, Global => (Input => Memory),
          Post => Capacity'Result mod Alignment = 0
            and then (if not Is_Possible (Item) then Capacity'Result = 0)
            and then Capacity'Result
              <= Bytes'Last - System.Storage_Elements.To_Integer (Item);
   --  Bytes that the memory at Item has, at least as many as were asked for;
   --  0 if it is not memory in use.

end System.Heap;
