with Ada.Numerics.Elementary_Functions;
with Ada.Numerics.Long_Elementary_Functions;
with Checks; use Checks;
with Function_Contracts;

--  The contracts in System.Generic_C_Math_Interface are not executed. Here
--  they are, with the same limits, for both instances.

procedure Contracts_Numerics_Test is

   package Single is new Function_Contracts
     (Float, "Float ", 200,
      Ada.Numerics.Elementary_Functions.Sqrt,
      Ada.Numerics.Elementary_Functions.Log,
      Ada.Numerics.Elementary_Functions.Exp,
      Ada.Numerics.Elementary_Functions."**",
      Ada.Numerics.Elementary_Functions.Sin,
      Ada.Numerics.Elementary_Functions.Cos,
      Ada.Numerics.Elementary_Functions.Tan,
      Ada.Numerics.Elementary_Functions.Sin,
      Ada.Numerics.Elementary_Functions.Cos,
      Ada.Numerics.Elementary_Functions.Tan,
      Ada.Numerics.Elementary_Functions.Arcsin,
      Ada.Numerics.Elementary_Functions.Arccos,
      Ada.Numerics.Elementary_Functions.Arctan,
      Ada.Numerics.Elementary_Functions.Sinh,
      Ada.Numerics.Elementary_Functions.Cosh,
      Ada.Numerics.Elementary_Functions.Tanh,
      Ada.Numerics.Elementary_Functions.Arcsinh,
      Ada.Numerics.Elementary_Functions.Arccosh,
      Ada.Numerics.Elementary_Functions.Arctanh);

   package Double is new Function_Contracts
     (Long_Float, "Long_Float ", 100,
      Ada.Numerics.Long_Elementary_Functions.Sqrt,
      Ada.Numerics.Long_Elementary_Functions.Log,
      Ada.Numerics.Long_Elementary_Functions.Exp,
      Ada.Numerics.Long_Elementary_Functions."**",
      Ada.Numerics.Long_Elementary_Functions.Sin,
      Ada.Numerics.Long_Elementary_Functions.Cos,
      Ada.Numerics.Long_Elementary_Functions.Tan,
      Ada.Numerics.Long_Elementary_Functions.Sin,
      Ada.Numerics.Long_Elementary_Functions.Cos,
      Ada.Numerics.Long_Elementary_Functions.Tan,
      Ada.Numerics.Long_Elementary_Functions.Arcsin,
      Ada.Numerics.Long_Elementary_Functions.Arccos,
      Ada.Numerics.Long_Elementary_Functions.Arctan,
      Ada.Numerics.Long_Elementary_Functions.Sinh,
      Ada.Numerics.Long_Elementary_Functions.Cosh,
      Ada.Numerics.Long_Elementary_Functions.Tanh,
      Ada.Numerics.Long_Elementary_Functions.Arcsinh,
      Ada.Numerics.Long_Elementary_Functions.Arccosh,
      Ada.Numerics.Long_Elementary_Functions.Arctanh);

   --  Arguments that need more than one step to get into the first quadrant,
   --  for which an earlier version took the wrong quadrant

   type Integers is array (Positive range <>) of Long_Long_Integer;

   Single_Up   : constant Integers := (1_048_966, 1_050_009, 1_051_806);
   Single_Down : constant Long_Long_Integer := 1_052_860;
   Double_Up   : constant Integers :=
     (562_949_953_421_369, 562_949_953_422_412, 562_949_953_423_499);

   function Sine_1 (X : Long_Long_Integer) return Float is
     (Ada.Numerics.Elementary_Functions.Sin (Float (X)));

   function Sine_2 (X : Long_Long_Integer) return Long_Float is
     (Ada.Numerics.Long_Elementary_Functions.Sin (Long_Float (X)));

begin
   Single.Run;
   Double.Run;

   Check ((for all X of Single_Up => Sine_1 (X) in 0.5 .. 0.9)
            and then Sine_1 (Single_Down) in -0.9 .. -0.5,
          "Float quadrant of large arguments");
   Check (Long_Float'Digits < 15
            or else (for all X of Double_Up => Sine_2 (X) in 0.5 .. 0.8),
          "Long_Float quadrant of large arguments");
   Finish;
end Contracts_Numerics_Test;
