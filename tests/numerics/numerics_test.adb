with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;
with Ada.Numerics;                      use Ada.Numerics;
with Checks;                            use Checks;
with Interfaces;                        use Interfaces;

procedure Numerics_Test is

   --  LLVM must not know the operands: they pass through a volatile variable

   generic
      type T is private;
   function Hidden (X : T) return T;

   function Hidden (X : T) return T is
      Copy : T with Volatile;
   begin
      Copy := X;
      return Copy;
   end Hidden;

   function H is new Hidden (Integer_8);
   function H is new Hidden (Integer_16);
   function H is new Hidden (Integer_32);
   function H is new Hidden (Integer_64);
   function H is new Hidden (Unsigned_8);
   function H is new Hidden (Unsigned_16);
   function H is new Hidden (Unsigned_32);
   function H is new Hidden (Unsigned_64);
   function H is new Hidden (Float);
   function H is new Hidden (Long_Long_Float);

   --  Each quotient and remainder has to give back the dividend

   generic
      type T is range <>;
      with function H (X : T) return T is <>;
   function Signed return Boolean;

   function Signed return Boolean is
      Good : Boolean := True;
      X    : T := T'First;
      Y    : T := T'Last;
      Q, R : T;
   begin
      for J in 1 .. 40 loop
         if Y /= 0 and then Y /= -1 then
            Q := H (X) / H (Y);
            R := H (X) rem H (Y);
            Good := Good and then Q * H (Y) + R = X
              and then (if Y > 0 then R in 1 - Y .. Y - 1
                        else R in Y + 1 .. -(Y + 1))
              and then (R = 0 or else (R < 0) = (X < 0));
         end if;
         X := X / 3 + T (J);
         Y := -Y / 5 + T (J);
         if J mod 8 = 0 then
            X := T'Last - T (J);
         elsif J mod 8 = 4 then
            X := T'First + T (J);
            Y := T (J);
         end if;
      end loop;
      return Good;
   end Signed;

   generic
      type T is mod <>;
      with function H (X : T) return T is <>;
   function Unsigned return Boolean;

   function Unsigned return Boolean is
      Good : Boolean := True;
      X    : T := T'Last;
      Y    : T := T'Last / 7;
      Q, R : T;
   begin
      for J in T range 1 .. 40 loop
         if Y /= 0 then
            Q := H (X) / H (Y);
            R := H (X) mod H (Y);
            Good := Good and then Q * H (Y) + R = X and then R < Y;
         end if;
         X := X * 5 + J;
         Y := Y / 3 + J;
         if J mod 8 = 0 then
            Y := T'Last / J;
         end if;
      end loop;
      return Good;
   end Unsigned;

   function Signed_8 is new Signed (Integer_8);
   function Signed_16 is new Signed (Integer_16);
   function Signed_32 is new Signed (Integer_32);
   function Signed_64 is new Signed (Integer_64);
   function Unsigned_8_Good is new Unsigned (Unsigned_8);
   function Unsigned_16_Good is new Unsigned (Unsigned_16);
   function Unsigned_32_Good is new Unsigned (Unsigned_32);
   function Unsigned_64_Good is new Unsigned (Unsigned_64);

   function Near (X, Y : Float) return Boolean is
     (abs (X - Y) <= 4.0 * Float'Model_Epsilon * Float'Max (abs Y, 1.0));

begin
   Check (Signed_8, "Integer_8");
   Check (Signed_16, "Integer_16");
   Check (Signed_32, "Integer_32");
   Check (Signed_64, "Integer_64");
   Check (Unsigned_8_Good, "Unsigned_8");
   Check (Unsigned_16_Good, "Unsigned_16");
   Check (Unsigned_32_Good, "Unsigned_32");
   Check (Unsigned_64_Good, "Unsigned_64");

   Check (Near (Sqrt (H (2.0)), 1.414_213_56), "Sqrt");
   Check (Near (Sin (H (1.0)), 0.841_470_98), "Sin");
   Check (Near (Cos (H (1.0)), 0.540_302_31), "Cos");
   Check (Near (Tan (H (1.0)), 1.557_407_72), "Tan");
   Check (Near (Arctan (H (1.0)), Pi / 4.0), "Arctan");
   Check (Near (Arctan (H (1.0), H (-1.0)), 3.0 * Pi / 4.0), "Arctan 2");
   Check (Near (Arcsin (H (0.5)), Pi / 6.0), "Arcsin");
   Check (Near (Arccos (H (0.5)), Pi / 3.0), "Arccos");
   Check (Near (Exp (H (1.0)), e), "Exp");
   Check (Near (Log (H (10.0)), 2.302_585_09), "Log");
   Check (Near (H (2.0) ** H (0.5), 1.414_213_56), "**");
   Check (Integer (H (Float'(-2.5))) = -3, "rounding to Integer");
   Check (Float'Floor (H (-2.5)) = -3.0, "Floor");

   Check (abs (H (Long_Long_Float'(1.0)) / H (3.0) * 3.0 - 1.0)
          <= 2.0 * Long_Long_Float'Model_Epsilon, "Long_Long_Float");
   Finish;
end Numerics_Test;
