with Ada.Numerics;
with Checks;     use Checks;
with Interfaces; use Interfaces;

package body Function_Contracts is

   subtype R is Real'Base;

   Eps  : constant R := R'Model_Epsilon;
   Emax : constant R := R (Real'Machine_Emax);

   --  The arguments of the contracts at which something changes. Each is
   --  tested with its neighbours and both signs.

   Limits : constant array (Positive range <>) of R :=
     (0.0, 1.0, 2.0, 4.0, 10.0, 100.0, 10_000.0, 1_000_000.0, 0.5,
      0.785398, 1.5707963, 3.1415925, 4.712388, 6.2831853, 1.0E15,
      Emax * 0.69314_71805, R'Model_Small, 8.0 * R'Model_Small, R'Last,
      3202.85375_97656_25, 1489.11486_81640_625);
   --  At the last two, sinf and cosf of avr-libc return 1.0000001

   Seed : Unsigned_32 := 1;

   function Random return Unsigned_32;

   function Argument (K : Positive) return R;
   --  The K-th argument: limits, then random numbers of all magnitudes

   Limit_Count : constant Positive := 6 * Limits'Length;

   generic
      with function Holds (X : R) return Boolean;
   procedure Test (Of_Function : String);

   function Random return Unsigned_32 is
   begin
      Seed := Seed xor Shift_Left (Seed, 13);
      Seed := Seed xor Shift_Right (Seed, 17);
      Seed := Seed xor Shift_Left (Seed, 5);
      return Seed;
   end Random;

   function Argument (K : Positive) return R is
      X : R;
      N : Unsigned_32;
   begin
      if K <= Limit_Count then
         X := Limits ((K - 1) / 6 + 1);
         case (K - 1) mod 3 is
            when 0      => null;
            when 1      => X := (if X = 0.0 then 0.0 else R'Pred (X));
            when others => X := (if X = R'Last then X else R'Succ (X));
         end case;
         return (if (K - 1) mod 6 < 3 then X else -X);
      end if;

      N := Random;
      X := R (N and 16#FF_FFFF#) / 16#1.0#E6;
      if (N and 16#1000_0000#) /= 0 then
         X := 1.0 - X * 2.0 ** (-Integer (Shift_Right (N, 24) and 15));
      elsif (N and 16#2000_0000#) /= 0 then
         X := X * Emax;
      else
         X := X * 2.0 ** (Integer (Random and 127) - 63);
      end if;
      return (if (N and 16#8000_0000#) /= 0 then X else -X);
   end Argument;

   procedure Test (Of_Function : String) is
      Good : Boolean := True;
   begin
      for K in 1 .. Limit_Count + Count loop
         Good := Holds (Argument (K)) and then Good;
      end loop;
      Check (Good, Name & Of_Function);
   end Test;

   function Finite (X : R) return Boolean is (abs X <= R'Last);
   --  False for a NaN

   function Is_Sqrt (X : R) return Boolean is
      Y : R;
   begin
      if X < 0.0 then
         return True;
      end if;
      Y := Sqrt (X);
      return Finite (Y)
        and then (if X = 0.0 then Y = 0.0 else Y > 0.0)
        and then (if X <= 1.0 then Y in X .. 1.0)
        and then (if X >= 1.0 then Y in 1.0 .. X)
        and then (if X >= R'Model_Small
                  then Y * Y >= X * (1.0 - 4.0 * Eps)
                    and then Y * Y * (1.0 - 4.0 * Eps) <= X)
        and then (if X <= 4.0 then Y <= 2.0)
        and then (if X <= 100.0 then Y <= 10.0)
        and then (if X <= 10_000.0 then Y <= 100.0)
        and then (if X <= 1_000_000.0 then Y <= 1000.0);
   end Is_Sqrt;

   function Is_Log (X : R) return Boolean is
      Y : R;
   begin
      if X <= 0.0 then
         return True;
      end if;
      Y := Log (X);
      return (if X = 1.0 then Y = 0.0)
        and then (if X > 1.0 then Y > 0.0)
        and then (if X < 1.0 then Y < 0.0)
        and then Y <= X - 1.0
        and then (if X >= 1.0E-6 then Y >= -13.816)
        and then (if X >= 0.001 then Y >= -6.9078)
        and then (if X >= 10.0 then Y >= 2.3025)
        and then (if X <= 10.0 then Y <= 2.3026)
        and then (if X <= 1000.0 then Y <= 6.9078)
        and then (if X <= 1_000_000.0 then Y <= 13.816)
        and then Y <= 0.6932 * Emax
        and then Y >=
          0.6932 * R (Real'Machine_Emin - Real'Machine_Mantissa);
   end Is_Log;

   function Is_Exp (X : R) return Boolean is
      Y : R;
   begin
      if X >= Emax * 0.69314_71805 then
         return True;
      end if;
      Y := Exp (X);
      return Finite (Y)
        and then Y >= 0.0
        and then (if X = 0.0 then Y = 1.0)
        and then (if X >= 0.0 then Y >= 1.0)
        and then (if X <= 0.0 then Y <= 1.0)
        and then Y >= 1.0 + X - 4.0 * Eps
        and then (if X in 0.0 .. 1.0 then Y <= 1.0 + 1.75 * X + 4.0 * Eps)
        and then (if X <= 10.0 then Y <= 22_026.5)
        and then (if X in -1.0 .. 0.0 then Y <= 1.0 + 0.625 * X + 4.0 * Eps)
        and then (if X > -Emax * 0.69314_71805 then Y > 0.0);
   end Is_Exp;

   function Is_Power (X : R) return Boolean is
      Y : constant R := R (Random and 16#FFFF#) / 1000.0 - 32.0;
      Z : R := 1.0 + Eps * R (1 + (Random and 15));
   begin
      --  A power of a number near 1.0, just below the overflow

      if not Finite (Z ** (0.691 * Emax / (Log (Z) + 0.25 * Eps))) then
         return False;
      end if;

      if X < 0.0 or else (X = 0.0 and then Y <= 0.0) then
         return True;
      elsif X > 0.0 and then abs (Y * Log (X)) > 0.692 * Emax then
         return True;
      end if;
      Z := X ** Y;
      return Finite (Z)
        and then Z >= 0.0
        and then X ** 1.0 = X
        and then (if X > 0.0 then X ** 0.0 = 1.0)
        and then (if X = 1.0 then Z = 1.0)
        and then (if X = 0.0 then Z = 0.0)
        and then (if (X <= 1.0 and then Y >= 0.0)
                    or else (X >= 1.0 and then Y <= 0.0)
                  then Z <= 1.0)
        and then (if (X <= 1.0 and then Y <= 0.0)
                    or else (X >= 1.0 and then Y >= 0.0)
                  then Z >= 1.0 - 2.0 * Eps);
   end Is_Power;

   function Is_Sin (X : R) return Boolean is
      Y : constant R := Sin (X);
   begin
      return Y in -1.0 .. 1.0
        and then (if X >= 0.0 then Y <= X)
        and then (if X <= 0.0 then Y >= X)
        and then (if X in 0.0 .. 3.1415925 then Y >= 0.0)
        and then (if X in -3.1415925 .. 0.0 then Y <= 0.0)
        and then (if X in 3.1415927 .. 6.283185 then Y <= 0.0)
        and then (if X in 0.0 .. 1.5707963 then Y >= 0.636 * X)
        and then (if X in -1.5707963 .. 0.0 then Y <= 0.636 * X);
   end Is_Sin;

   function Is_Cos (X : R) return Boolean is
      Y : constant R := Cos (X);
   begin
      return Y in -1.0 .. 1.0
        and then Y >= 1.0 - abs X
        and then (if X in -1.5707963 .. 1.5707963 then Y >= 0.0)
        and then (if abs X in 1.5707964 .. 4.712388 then Y <= 0.0)
        and then (if abs X in 4.712389 .. 7.853981 then Y >= 0.0);
   end Is_Cos;

   function Is_Tan (X : R) return Boolean is
      Y : constant R := Tan (X);
   begin
      return Finite (Y)
        and then (if X = 0.0 then Y = 0.0)
        and then (if X in 0.0 .. 1.5707963 then Y >= X)
        and then (if X in -1.5707963 .. 0.0 then Y <= X)
        and then (if X in -0.785398 .. 0.785398 then Y in -1.0 .. 1.0);
   end Is_Tan;

   function Are_Periodic (X : R) return Boolean is
      Cycle : constant R :=
        (if (Random and 1) = 0 then 360.0
         else 0.1 + R (Random and 16#FF_FFFF#) / 1000.0);
      Q     : constant R := Cycle / 4.0;
      Z     : constant R := R (Random and 16#FFFF#) / 65535.0;

      function Is_Right (X : R) return Boolean;

      function Is_Right (X : R) return Boolean is
         S : constant R := Sin (X, Cycle);
         C : constant R := Cos (X, Cycle);
      begin
         return S in -1.0 .. 1.0
           and then C in -1.0 .. 1.0
           and then (if X in 0.0 .. Cycle / 2.0 then S >= 0.0)
           and then (if X in Cycle / 2.0 .. Cycle then S <= 0.0)
           and then (if X in -Cycle / 2.0 .. 0.0 then S <= 0.0)
           and then (if X in -Cycle .. -Cycle / 2.0 then S >= 0.0)
           and then (if abs X <= Cycle / 4.0 then C >= 0.0)
           and then (if abs X in Cycle / 4.0 .. Cycle * (0.75 - Eps)
                     then C <= 0.0)
           and then (if abs X in Cycle * (0.75 + Eps) .. Cycle
                     then C >= 0.0);
      end Is_Right;

   begin
      return Sin (0.0, Cycle) = 0.0
        and then Sin (Q, Cycle) = 1.0
        and then Sin (-Q, Cycle) = -1.0
        and then Sin (2.0 * Q, Cycle) = 0.0
        and then Sin (-2.0 * Q, Cycle) = 0.0
        and then Sin (Cycle, Cycle) = 0.0
        and then Cos (0.0, Cycle) = 1.0
        and then Cos (Q, Cycle) = 0.0
        and then Cos (-Q, Cycle) = 0.0
        and then Cos (2.0 * Q, Cycle) = -1.0
        and then Tan (0.0, Cycle) = 0.0
        and then Tan (2.0 * Q, Cycle) = 0.0
        and then Tan (0.999 * Z * Q, Cycle) >= 0.0
        and then Tan (-0.999 * Z * Q, Cycle) <= 0.0
        and then Is_Right (X)
        and then Is_Right (Z * Cycle)
        and then Is_Right (-Z * Cycle);
   end Are_Periodic;

   function Is_Arcsin (X : R) return Boolean is
      Y : R;
   begin
      if abs X > 1.0 then
         return True;
      end if;
      Y := Arcsin (X);
      return Y in -Ada.Numerics.Pi / 2.0 .. Ada.Numerics.Pi / 2.0
        and then (if X = 1.0 then Y = Ada.Numerics.Pi / 2.0)
        and then (if X = -1.0 then Y = -Ada.Numerics.Pi / 2.0)
        and then (if X >= 0.0 then Y >= 0.0)
        and then (if X <= 0.0 then Y <= 0.0)
        and then abs Y >= abs X * (1.0 - 4.0 * Eps)
        and then abs Y <= 1.571 * abs X;
   end Is_Arcsin;

   function Is_Arccos (X : R) return Boolean is
      Y : R;
   begin
      if abs X > 1.0 then
         return True;
      end if;
      Y := Arccos (X);
      return Y in 0.0 .. Ada.Numerics.Pi
        and then (if X = 1.0 then Y = 0.0)
        and then (if X = -1.0 then Y >= 3.1415925)
        and then (if X >= 0.0 then Y <= Ada.Numerics.Pi / 2.0)
        and then (if X <= 0.0 then Y >= 1.5707962);
   end Is_Arccos;

   function Is_Arctan (X : R) return Boolean is
      Y     : constant R := Argument (1 + Integer (Random and 255));
      Cycle : constant R :=
        (if (Random and 1) = 0 then 360.0 else 0.1 + R (Random and 1023));
      Z     : R;
   begin
      if X = 0.0 and then Y = 0.0 then
         return True;
      end if;
      Z := Arctan (Y, X, Cycle);
      return (if X > 0.0 and then Y = 0.0 then Z = 0.0)
        and then (if X = 0.0 then abs Z = Cycle / 4.0)
        and then (if X < 0.0 and then Y = 0.0 then abs Z = Cycle / 2.0)
        and then (if Y > 0.0 then Z >= 0.0)
        and then (if Y < 0.0 then Z <= 0.0)
        and then abs Z <= Cycle * (0.5 + Eps)
        and then (if X >= 0.0 then abs Z <= Cycle * (0.25 + Eps))
        and then (if X <= 0.0 then abs Z >= Cycle * (0.25 - Eps))
        and then (if X >= abs Y then abs Z <= Cycle * (0.125 + Eps))
        and then (if Cycle = 360.0
                  then abs Z <= 180.0
                    and then (if X >= 0.0 then abs Z <= 90.0));
   end Is_Arctan;

   function Are_Hyperbolic (X : R) return Boolean is
      S, C, T : R;
   begin
      T := Tanh (X);
      if not (T in -1.0 .. 1.0
                and then (if X >= 0.0 then T in 0.0 .. X else T in X .. 0.0))
      then
         return False;
      elsif abs X >= Emax * 0.69314_71805 then
         return True;
      end if;
      S := Sinh (X);
      C := Cosh (X);
      return Finite (S)
        and then (if X >= 0.0 then S >= X)
        and then (if X <= 0.0 then S <= X)
        and then Finite (C)
        and then C >= 1.0
        and then C >= abs X
        and then (if abs X <= 1.0
                  then abs S <= 1.1753 * abs X and then C <= 1.5431);
   end Are_Hyperbolic;

   function Are_Inverse (X : R) return Boolean is
      Y : R := Arcsinh (X);
   begin
      if not ((if X >= 0.0 then Y >= 0.0)
                and then (if X <= 0.0 then Y <= 0.0)
                and then abs Y * (1.0 - 4.0 * Eps) <= abs X
                and then abs Y <= 0.6932 * (Emax + 1.0))
      then
         return False;
      end if;

      if X >= 1.0 then
         Y := Arccosh (X);
         return Y in 0.0 .. X
           and then (if X = 1.0 then Y = 0.0)
           and then Y <= 0.6932 * (Emax + 1.0);
      elsif abs X < 1.0 then
         Y := Arctanh (X);
         return (if X >= 0.0 then Y >= 0.0)
           and then (if X <= 0.0 then Y <= 0.0)
           and then abs Y >= abs X * (1.0 - 4.0 * Eps)
           and then abs Y <= 0.35 * R (Real'Machine_Mantissa + 1);
      end if;
      return True;
   end Are_Inverse;

   procedure Test_Sqrt is new Test (Is_Sqrt);
   procedure Test_Log is new Test (Is_Log);
   procedure Test_Exp is new Test (Is_Exp);
   procedure Test_Power is new Test (Is_Power);
   procedure Test_Sin is new Test (Is_Sin);
   procedure Test_Cos is new Test (Is_Cos);
   procedure Test_Tan is new Test (Is_Tan);
   procedure Test_Periodic is new Test (Are_Periodic);
   procedure Test_Arcsin is new Test (Is_Arcsin);
   procedure Test_Arccos is new Test (Is_Arccos);
   procedure Test_Arctan is new Test (Is_Arctan);
   procedure Test_Hyperbolic is new Test (Are_Hyperbolic);
   procedure Test_Inverse is new Test (Are_Inverse);

   procedure Run is
   begin
      Test_Sqrt ("Sqrt");
      Test_Log ("Log");
      Test_Exp ("Exp");
      Test_Power ("**");
      Test_Sin ("Sin");
      Test_Cos ("Cos");
      Test_Tan ("Tan");
      Test_Periodic ("Sin, Cos, Tan with a cycle");
      Test_Arcsin ("Arcsin");
      Test_Arccos ("Arccos");
      Test_Arctan ("Arctan with a cycle");
      Test_Hyperbolic ("Sinh, Cosh, Tanh");
      Test_Inverse ("Arcsinh, Arccosh, Arctanh");
   end Run;

end Function_Contracts;
