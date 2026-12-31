with Ada.Text_IO;            use Ada.Text_IO;
with Interfaces;             use Interfaces;
with Checks;

procedure Console_Test is

   --  Values the compiler cannot compute in advance: they take the way through
   --  a volatile variable. (No_Inline alone does not hide what a function
   --  returns.)

   generic
      type T is private;
   function Hidden (X : T) return T;

   function Hidden (X : T) return T is
      Copy : T with Volatile;
   begin
      Copy := X;
      return Copy;
   end Hidden;

   function Hide    is new Hidden (Integer);
   function Hide_32 is new Hidden (Integer_32);
   function Hide_64 is new Hidden (Unsigned_64);
   function Hide_F  is new Hidden (Float);

   Initialized : Unsigned_32 := 16#1234_5678# with Volatile;
   Zero        : Unsigned_32 := 0 with Volatile, Export;

   type List is array (Positive range <>) of Integer;

   function Squares (N : Natural) return List with No_Inline;
   --  Result of unknown size: uses the secondary stack

   function Squares (N : Natural) return List is
      Result : List (1 .. N);
   begin
      for J in Result'Range loop
         Result (J) := J * J;
      end loop;
      return Result;
   end Squares;

   Caught : Boolean := False;
begin
   Put_Line ("hello from Ada.Text_IO");

   Checks.Check (Initialized = 16#1234_5678#, "initialized variable");
   Checks.Check (Zero = 0, "variable set to zero");
   Initialized := Initialized + 1;
   Checks.Check (Initialized = 16#1234_5679#, "memory can be written");

   Checks.Check (Hide_32 (1_000_007) / Hide_32 (13) = 76_923, "division");
   Checks.Check (Hide (-17) mod Hide (5) = 3, "mod");
   Checks.Check (Hide (-17) rem Hide (5) = -2, "rem");
   Checks.Check
     (Hide_64 (Unsigned_64'(16#1_0000_0000_0000#)) / Hide_64 (Unsigned_64'(10))
      = 28_147_497_671_065, "64-bit division");
   Checks.Check
     (Hide_64 (Unsigned_64'(16#1234_5678#)) * Hide_64 (Unsigned_64'(16#1_0001#))
      = 16#1234_68AC_5678#, "64-bit multiplication");
   Checks.Check
     (Shift_Right (Hide_64 (Unsigned_64'(16#8000_0000_0000_0000#)), Hide (33))
      = 16#4000_0000#, "64-bit shift");
   Checks.Check
     (Integer (Hide_F (3.0) * Hide_F (7.0) / Hide_F (2.0) + Hide_F (0.75)) = 11,
      "Float");
   Checks.Check (Hide_F (1.5) < Hide_F (2.0), "comparison of Float");

   declare
      S   : constant List := Squares (Hide (5));
      Sum : Natural := 0;
   begin
      for X of S loop
         Sum := Sum + X;
      end loop;
      Checks.Check (Sum = 55, "secondary stack");
      Checks.Check (Hide (42)'Image = " 42", "'Image");
      Checks.Check ("ab" & S (3)'Image & "c" = "ab 9c", "concatenation");
   end;

   begin
      if Hide (1) = 1 then
         raise Constraint_Error;
      end if;
   exception
      when Constraint_Error =>
         Caught := True;
   end;
   Checks.Check (Caught, "local handler");

   Checks.Finish;
end Console_Test;
