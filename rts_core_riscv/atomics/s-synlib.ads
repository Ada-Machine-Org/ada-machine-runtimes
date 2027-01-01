--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Sync_Library: the atomic operations of a RISC-V without the
--  extension A. LLVM calls them (-mforced-atomics); loads and stores of up to
--  32 bits need no call. GCC calls __atomic_*, which are made of these
--  (rts_sources/gcc_atomics). On one core, masking interrupts is enough.
--
--  The names __sync_* are those of GCC. Each compiler expects results of 8 and
--  16 bits with its own extension to the whole register, and compares them so
--  (System.Sync_Extension).
--  The names __atomic_*_8 are those of libatomic; the memory order is the
--  strongest in any case and the parameter is ignored.

pragma Restrictions (No_Elaboration_Code);

with System.Sync_Values;

package System.Sync_Library is
   pragma Preelaborate;

   subtype U8 is System.Sync_Values.U8;
   subtype U16 is System.Sync_Values.U16;
   subtype U32 is System.Sync_Values.U32;
   subtype U64 is System.Sync_Values.U64;

   generic
      type Cell_Type is mod <>;
      with function Operation (Old, Value : Cell_Type) return Cell_Type;
      with function Extend (Value : Cell_Type) return U32;
   function Fetch_And_Modify
     (Object : Address; Value : U32) return U32;
   --  Returns the old contents of Object

   generic
      type Cell_Type is mod <>;
      with function Extend (Value : Cell_Type) return U32;
   function Compare_And_Swap
     (Object : Address; Expected, Desired : U32) return U32;
   --  Returns the old contents of Object, which is Expected if it was changed

   generic
      with function Operation (Old, Value : U64) return U64;
   function Fetch_And_Modify_64
     (Object : Address; Value : U64; Order : Integer)
      return U64;

   procedure Lock_Release_1 (Object : Address)
     with Export, Convention => C, External_Name => "__sync_lock_release_1";
   procedure Lock_Release_2 (Object : Address)
     with Export, Convention => C, External_Name => "__sync_lock_release_2";
   procedure Lock_Release_4 (Object : Address)
     with Export, Convention => C, External_Name => "__sync_lock_release_4";

   function Load_8 (Object : Address; Order : Integer) return U64
     with Export, Convention => C, External_Name => "__atomic_load_8";
   procedure Store_8 (Object : Address; Value : U64; Order : Integer)
     with Export, Convention => C, External_Name => "__atomic_store_8";
   function Compare_Exchange_8
     (Object, Expected : Address;
      Desired          : U64;
      Success, Failure : Integer) return U32
     with Export, Convention => C,
          External_Name => "__atomic_compare_exchange_8";
   --  Returns 1 if Object was changed; else 0, and Expected receives the
   --  contents of Object

end System.Sync_Library;
