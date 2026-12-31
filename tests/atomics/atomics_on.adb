with Checks;
with System;

package body Atomics_On is

   Strongest : constant Integer := 5;

   function Exchange
     (Object : System.Address; Value : Word; Model : Integer := Strongest)
      return Word
     with Import, Convention => Intrinsic,
          External_Name => "__atomic_exchange_n";
   function Compare_Exchange
     (Object, Expected : System.Address;
      Desired          : Word;
      Weak             : Boolean := False;
      Success, Failure : Integer := Strongest) return Boolean
     with Import, Convention => Intrinsic,
          External_Name => "__atomic_compare_exchange_n";
   function Fetch_Add
     (Object : System.Address; Value : Word; Model : Integer := Strongest)
      return Word
     with Import, Convention => Intrinsic,
          External_Name => "__atomic_fetch_add";
   function Fetch_Sub
     (Object : System.Address; Value : Word; Model : Integer := Strongest)
      return Word
     with Import, Convention => Intrinsic,
          External_Name => "__atomic_fetch_sub";
   function Fetch_And
     (Object : System.Address; Value : Word; Model : Integer := Strongest)
      return Word
     with Import, Convention => Intrinsic,
          External_Name => "__atomic_fetch_and";
   function Fetch_Or
     (Object : System.Address; Value : Word; Model : Integer := Strongest)
      return Word
     with Import, Convention => Intrinsic,
          External_Name => "__atomic_fetch_or";
   function Fetch_Xor
     (Object : System.Address; Value : Word; Model : Integer := Strongest)
      return Word
     with Import, Convention => Intrinsic,
          External_Name => "__atomic_fetch_xor";
   function Fetch_Nand
     (Object : System.Address; Value : Word; Model : Integer := Strongest)
      return Word
     with Import, Convention => Intrinsic,
          External_Name => "__atomic_fetch_nand";

   Cells : array (1 .. 3) of aliased Word with Volatile;
   Cell  : Word renames Cells (2);
   --  With neighbours, which must not change

   Expected : Word with Volatile;

   ---------
   -- Run --
   ---------

   procedure Run is
      Old  : Word;
      Good : Boolean := True;

      procedure Expect (Before, After : Word);

      procedure Expect (Before, After : Word) is
      begin
         Good := Good and then Old = Before and then Cell = After;
      end Expect;

      High : constant Word := Word'Last / 2 + 1;

      Starts : constant array (1 .. 3) of Word := (High, Word'Last, 16#55#);
   begin
      Cells := (others => 16#55#);

      Old := Exchange (Cell'Address, High);
      Expect (16#55#, High);
      Old := Fetch_Add (Cell'Address, High + 3);
      Expect (High, 3);
      Old := Fetch_Sub (Cell'Address, 4);
      Expect (3, Word'Last);
      Old := Fetch_And (Cell'Address, High + 6);
      Expect (Word'Last, High + 6);
      Old := Fetch_Or (Cell'Address, 1);
      Expect (High + 6, High + 7);
      Old := Fetch_Xor (Cell'Address, 5);
      Expect (High + 7, High + 2);
      Old := Fetch_Nand (Cell'Address, High + 3);
      Expect (High + 2, High - 3);
      Checks.Check (Good, Name & ": arithmetic");

      --  Negative as well as positive values: the result of a routine for
      --  narrow types is compared in a whole register

      for Start of Starts loop
         Cell := Start;
         Expected := Start;
         Good := Good
           and then Compare_Exchange (Cell'Address, Expected'Address, 1)
           and then Cell = 1 and then Expected = Start;
         Expected := Start;
         Good := Good
           and then not Compare_Exchange (Cell'Address, Expected'Address, 2)
           and then Cell = 1 and then Expected = 1;
      end loop;
      Checks.Check (Good, Name & ": compare and exchange");

      Checks.Check (Cells (1) = 16#55# and then Cells (3) = 16#55#,
                    Name & ": neighbours unchanged");
   end Run;

end Atomics_On;
