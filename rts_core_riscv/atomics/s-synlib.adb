--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Interfaces;            use Interfaces;
with System.Interrupt_Lock; use System.Interrupt_Lock;
with System.Sync_Extension; use System.Sync_Extension;
with System.Sync_Values;    use System.Sync_Values;

package body System.Sync_Library is

   ----------------------
   -- Fetch_And_Modify --
   ----------------------

   function Fetch_And_Modify
     (Object : Address; Value : U32) return U32
   is
      Cell   : Cell_Type with Volatile, Import, Address => Object;
      Before : Previous;
      Old    : Cell_Type;
   begin
      Acquire (Before);
      Old  := Cell;
      Cell := Operation (Old, Cell_Type'Mod (Value));
      Release (Before);
      return Extend (Old);
   end Fetch_And_Modify;

   ----------------------
   -- Compare_And_Swap --
   ----------------------

   function Compare_And_Swap
     (Object : Address; Expected, Desired : U32) return U32
   is
      Cell   : Cell_Type with Volatile, Import, Address => Object;
      Before : Previous;
      Old    : Cell_Type;
   begin
      Acquire (Before);
      Old := Cell;
      if Old = Cell_Type'Mod (Expected) then
         Cell := Cell_Type'Mod (Desired);
      end if;
      Release (Before);
      return Extend (Old);
   end Compare_And_Swap;

   -------------------------
   -- Fetch_And_Modify_64 --
   -------------------------

   function Fetch_And_Modify_64
     (Object : Address; Value : U64; Order : Integer)
      return U64
   is
      pragma Unreferenced (Order);
      Cell   : U64 with Volatile, Import, Address => Object;
      Before : Previous;
      Old    : U64;
   begin
      Acquire (Before);
      Old  := Cell;
      Cell := Operation (Old, Value);
      Release (Before);
      return Old;
   end Fetch_And_Modify_64;

   --------------------
   -- Lock_Release_* --
   --------------------

   procedure Lock_Release_1 (Object : Address) is
      Cell : U8 with Volatile, Import, Address => Object;
   begin
      Cell := 0;
   end Lock_Release_1;

   procedure Lock_Release_2 (Object : Address) is
      Cell : U16 with Volatile, Import, Address => Object;
   begin
      Cell := 0;
   end Lock_Release_2;

   procedure Lock_Release_4 (Object : Address) is
      Cell : U32 with Volatile, Import, Address => Object;
   begin
      Cell := 0;
   end Lock_Release_4;

   ------------
   -- Load_8 --
   ------------

   function Load_8 (Object : Address; Order : Integer) return U64 is
      pragma Unreferenced (Order);
      Cell   : U64 with Volatile, Import, Address => Object;
      Before : Previous;
      Result : U64;
   begin
      Acquire (Before);
      Result := Cell;
      Release (Before);
      return Result;
   end Load_8;

   -------------
   -- Store_8 --
   -------------

   procedure Store_8 (Object : Address; Value : U64; Order : Integer)
   is
      pragma Unreferenced (Order);
      Cell   : U64 with Volatile, Import, Address => Object;
      Before : Previous;
   begin
      Acquire (Before);
      Cell := Value;
      Release (Before);
   end Store_8;

   ------------------------
   -- Compare_Exchange_8 --
   ------------------------

   function Compare_Exchange_8
     (Object, Expected : Address;
      Desired          : U64;
      Success, Failure : Integer) return U32
   is
      pragma Unreferenced (Success, Failure);
      Cell   : U64 with Volatile, Import, Address => Object;
      Wanted : U64 with Import, Address => Expected;
      Before : Previous;
      Old    : U64;
   begin
      Acquire (Before);
      Old := Cell;
      if Old = Wanted then
         Cell := Desired;
      end if;
      Release (Before);

      if Old = Wanted then
         return 1;
      else
         Wanted := Old;
         return 0;
      end if;
   end Compare_Exchange_8;

   ---------------
   -- Instances --
   ---------------

   function Swap is new Second (U8);
   function Nand is new System.Sync_Values.Nand (U8);
   function Swap is new Second (U16);
   function Nand is new System.Sync_Values.Nand (U16);
   function Swap is new Second (U32);
   function Nand is new System.Sync_Values.Nand (U32);

   function Test_And_Set_1 is new Fetch_And_Modify (U8, Swap, Extend)
     with Export, Convention => C,
          External_Name => "__sync_lock_test_and_set_1";
   function Add_1 is new Fetch_And_Modify (U8, "+", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_add_1";
   function Subtract_1 is new Fetch_And_Modify (U8, "-", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_sub_1";
   function Conjunct_1 is new Fetch_And_Modify (U8, "and", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_and_1";
   function Disjunct_1 is new Fetch_And_Modify (U8, "or", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_or_1";
   function Exclusive_1 is new Fetch_And_Modify (U8, "xor", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_xor_1";
   function Negated_1 is new Fetch_And_Modify (U8, Nand, Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_nand_1";
   function Compare_1 is new Compare_And_Swap (U8, Extend)
     with Export, Convention => C,
          External_Name => "__sync_val_compare_and_swap_1";

   function Test_And_Set_2 is new Fetch_And_Modify (U16, Swap, Extend)
     with Export, Convention => C,
          External_Name => "__sync_lock_test_and_set_2";
   function Add_2 is new Fetch_And_Modify (U16, "+", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_add_2";
   function Subtract_2 is new Fetch_And_Modify (U16, "-", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_sub_2";
   function Conjunct_2 is new Fetch_And_Modify (U16, "and", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_and_2";
   function Disjunct_2 is new Fetch_And_Modify (U16, "or", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_or_2";
   function Exclusive_2 is new Fetch_And_Modify (U16, "xor", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_xor_2";
   function Negated_2 is new Fetch_And_Modify (U16, Nand, Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_nand_2";
   function Compare_2 is new Compare_And_Swap (U16, Extend)
     with Export, Convention => C,
          External_Name => "__sync_val_compare_and_swap_2";

   function Test_And_Set_4 is new Fetch_And_Modify (U32, Swap, Extend)
     with Export, Convention => C,
          External_Name => "__sync_lock_test_and_set_4";
   function Add_4 is new Fetch_And_Modify (U32, "+", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_add_4";
   function Subtract_4 is new Fetch_And_Modify (U32, "-", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_sub_4";
   function Conjunct_4 is new Fetch_And_Modify (U32, "and", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_and_4";
   function Disjunct_4 is new Fetch_And_Modify (U32, "or", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_or_4";
   function Exclusive_4 is new Fetch_And_Modify (U32, "xor", Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_xor_4";
   function Negated_4 is new Fetch_And_Modify (U32, Nand, Extend)
     with Export, Convention => C,
          External_Name => "__sync_fetch_and_nand_4";
   function Compare_4 is new Compare_And_Swap (U32, Extend)
     with Export, Convention => C,
          External_Name => "__sync_val_compare_and_swap_4";

   function Swap is new Second (U64);
   function Nand is new System.Sync_Values.Nand (U64);

   function Exchange_8 is new Fetch_And_Modify_64 (Swap)
     with Export, Convention => C, External_Name => "__atomic_exchange_8";
   function Add_8 is new Fetch_And_Modify_64 ("+")
     with Export, Convention => C, External_Name => "__atomic_fetch_add_8";
   function Subtract_8 is new Fetch_And_Modify_64 ("-")
     with Export, Convention => C, External_Name => "__atomic_fetch_sub_8";
   function Conjunct_8 is new Fetch_And_Modify_64 ("and")
     with Export, Convention => C, External_Name => "__atomic_fetch_and_8";
   function Disjunct_8 is new Fetch_And_Modify_64 ("or")
     with Export, Convention => C, External_Name => "__atomic_fetch_or_8";
   function Exclusive_8 is new Fetch_And_Modify_64 ("xor")
     with Export, Convention => C, External_Name => "__atomic_fetch_xor_8";
   function Negated_8 is new Fetch_And_Modify_64 (Nand)
     with Export, Convention => C, External_Name => "__atomic_fetch_nand_8";

end System.Sync_Library;
