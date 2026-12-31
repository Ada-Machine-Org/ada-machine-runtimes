--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Memory of the embedded profile: what the compiler calls for "new"
--  and Unchecked_Deallocation, on System.Heap. The spec is that of FSF GNAT.

with System.Heap;
with System.Storage_Elements;

package body System.Memory is
   use System.Storage_Elements;

   function Memory_Copy
     (Target, Source : Address; Size : size_t) return Address
     with Import, Convention => C, External_Name => "memcpy";

   -----------
   -- Alloc --
   -----------

   function Alloc (Size : size_t) return System.Address is
      Result : Address;
   begin
      if Size = size_t'Last then
         raise Storage_Error with "object too large";
      end if;

      Result := System.Heap.Allocate (System.Heap.Bytes (Size));

      if Result = Null_Address then
         raise Storage_Error with "heap exhausted";
      end if;

      return Result;
   end Alloc;

   ----------
   -- Free --
   ----------

   procedure Free (Ptr : System.Address) is
      Done : Boolean;
   begin
      if Ptr /= Null_Address then
         System.Heap.Release (Ptr, Done);

         if not Done then
            raise Program_Error with "memory is not allocated, or freed twice";
         end if;
      end if;
   end Free;

   -------------
   -- Realloc --
   -------------

   function Realloc
     (Ptr : System.Address; Size : size_t) return System.Address
   is
      Old    : constant size_t :=
        (if Ptr = Null_Address then 0
         else size_t (System.Heap.Capacity (Ptr)));
      Result : Address;
      Ignore : Address;
   begin
      if Size /= size_t'Last and then Size <= Old then
         return Ptr;
      end if;

      Result := Alloc (Size);

      if Ptr /= Null_Address then
         Ignore := Memory_Copy (Result, Ptr, Old);
         Free (Ptr);
      end if;

      return Result;
   end Realloc;

end System.Memory;
