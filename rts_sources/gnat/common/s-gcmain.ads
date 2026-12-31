------------------------------------------------------------------------------
--                                                                          --
--                         GNAT RUNTIME COMPONENTS                          --
--                                                                          --
--       S Y S T E M . G E N E R I C _ C _ M A T H _ I N T E R F A C E      --
--                                                                          --
--                                 S p e c                                  --
--                                                                          --
--          Copyright (C) 1992-2025, Free Software Foundation, Inc.         --
--                                                                          --
-- GNAT is free software;  you can  redistribute it  and/or modify it under --
-- terms of the  GNU General Public License as published  by the Free Soft- --
-- ware  Foundation;  either version 3,  or (at your option) any later ver- --
-- sion.  GNAT is distributed in the hope that it will be useful, but WITH- --
-- OUT ANY WARRANTY;  without even the  implied warranty of MERCHANTABILITY --
-- or FITNESS FOR A PARTICULAR PURPOSE.                                     --
--                                                                          --
-- As a special exception under Section 7 of GPL version 3, you are granted --
-- additional permissions described in the GCC Runtime Library Exception,   --
-- version 3.1, as published by the Free Software Foundation.               --
--                                                                          --
-- You should have received a copy of the GNU General Public License and    --
-- a copy of the GCC Runtime Library Exception along with this program;     --
-- see the files COPYING3 and COPYING.RUNTIME respectively.  If not, see    --
-- <http://www.gnu.org/licenses/>.                                          --
--                                                                          --
-- GNAT was originally developed  by the GNAT team at  New York University. --
-- Extensive contributions were provided by Ada Core Technologies Inc.      --
--                                                                          --
------------------------------------------------------------------------------

--  This is the Ada Cert Math specific version of s-gcmain.ads.

--  @llrset s-gcmain.ads
--  Generic C Math Interface
--  ========================
--  Provide the elementary mathematical functions support library packages.

--  This package is an implementation of the Ada elementary functions
--  using the C math library. The C library is assumed to be conforming
--  with ISO/IEC 9899:1999 (C99). In particular, all identities specified
--  in chapter F.9 must hold. Furthermore, the accuracy of the various
--  functions is assumed to be sufficient for the strict mode specified
--  in Annex G of the Ada standard.

--  For environments where this is not true, the generic Ada implementations
--  should be used. These only require the standard arithmetic operations.

--  Typically, the generic functions are imported from C as follows.
--  For the C type "float":
--    function Sin (X : Float) return Float;
--    pragma Import (C, Sin, "sinf");

--  or for the C type "double":
--    function Sin (X : Long_Float) return Long_Float;
--    pragma Import (C, Sin, "sin");

--  or for the C type "long double":
--    function Sin (X : Long_Long_Float) return Long_Long_Float
--    pragma Import (C, Sin, "sinl");

with Ada.Numerics; use Ada.Numerics;

generic
   type Float_Type is digits <>;

   with function C_Sqrt  (X    : Float_Type) return Float_Type is <>;
   with function C_Log   (X    : Float_Type) return Float_Type is <>;
   with function C_Exp   (X    : Float_Type) return Float_Type is <>;
   with function C_Pow   (X, Y : Float_Type) return Float_Type is <>;

   with function C_Sin   (X    : Float_Type) return Float_Type is <>;
   with function C_Cos   (X    : Float_Type) return Float_Type is <>;
   with function C_Tan   (X    : Float_Type) return Float_Type is <>;

   with function C_Asin  (X    : Float_Type) return Float_Type is <>;
   with function C_Acos  (X    : Float_Type) return Float_Type is <>;
   with function C_Atan2 (Y, X : Float_Type) return Float_Type is <>;

   with function C_Sinh  (X    : Float_Type) return Float_Type is <>;
   with function C_Cosh  (X    : Float_Type) return Float_Type is <>;
   with function C_Tanh  (X    : Float_Type) return Float_Type is <>;

   with function C_Asinh (X    : Float_Type) return Float_Type is <>;
   with function C_Acosh (X    : Float_Type) return Float_Type is <>;
   with function C_Atanh (Y    : Float_Type) return Float_Type is <>;

package System.Generic_C_Math_Interface is
pragma Pure (Generic_C_Math_Interface);

   --  The contracts are for analysis only. They tell GNATprove what the
   --  functions of Ada.Numerics.Elementary_Functions and
   --  Ada.Numerics.Long_Elementary_Functions return. They are not executed:
   --  the documented exceptions are raised as before, and where a precondition
   --  is about overflow, the result without it is an infinity.

   --  The bounds are the ones of the results, which are rounded. They hold for
   --  all implementations of the functions, with and without an instruction
   --  for the square root, and for the 32 bits of Long_Float on AVR.

   pragma Assertion_Policy (Pre  => Ignore,
                            Post => Ignore);

   --  pragma Assert (Float_Type'Signed_Zeros);
   --  Assertion fails on e500v2 targets
   pragma Assert (Float_Type'Machine_Radix = 2);

   function Sqrt (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Sqrt (Float_Type)
   --  This function shall return the square root of <X>
     Pre  => X >= 0.0,
     Post => Sqrt'Result >= 0.0
       and then (if X = 0.0 then Sqrt'Result = 0.0)
       and then (if X > 0.0 then Sqrt'Result > 0.0)
       and then (if X = 1.0 then Sqrt'Result = 1.0)
       and then (if X <= 1.0 then Sqrt'Result in X .. 1.0)
       and then (if X >= 1.0 then Sqrt'Result in 1.0 .. X)

       --  Without an instruction for it, the result has an error of up to two
       --  units in the last place: the root of 4.0 can be 1.9999999.

       and then
         (if X >= Float_Type'Base'Model_Small then
            Sqrt'Result * Sqrt'Result
              >= X * (1.0 - 4.0 * Float_Type'Base'Model_Epsilon)
            and then
            Sqrt'Result * Sqrt'Result
              * (1.0 - 4.0 * Float_Type'Base'Model_Epsilon) <= X)

       --  At these arguments, the result is not above the exact one

       and then (if X <= 4.0 then Sqrt'Result <= 2.0)
       and then (if X <= 100.0 then Sqrt'Result <= 10.0)
       and then (if X <= 10_000.0 then Sqrt'Result <= 100.0)
       and then (if X <= 1_000_000.0 then Sqrt'Result <= 1000.0);

   function Log (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Log (Float_Type)
   --  This function shall return the logarithm of <X>
     Pre  => X > 0.0,
     Post => (if X = 1.0 then Log'Result = 0.0)
       and then (if X > 1.0 then Log'Result > 0.0)
       and then (if X < 1.0 then Log'Result < 0.0)
       and then Log'Result <= X - 1.0

       --  Limits at some powers of 10.0, with a distance to the exact ones

       and then (if X >= 1.0E-6 then Log'Result >= -13.816)
       and then (if X >= 0.001 then Log'Result >= -6.9078)
       and then (if X >= 10.0 then Log'Result >= 2.3025)
       and then (if X <= 10.0 then Log'Result <= 2.3026)
       and then (if X <= 1000.0 then Log'Result <= 6.9078)
       and then (if X <= 1.0E6 then Log'Result <= 13.816)
       and then Log'Result
                  <= 0.6932 * Float_Type'Base (Float_Type'Machine_Emax)
       and then Log'Result >=
         0.6932 * Float_Type'Base (Float_Type'Machine_Emin
                                    - Float_Type'Machine_Mantissa);

   function Log (X, Base : Float_Type'Base) return Float_Type'Base with
   --  @llr Log (Float_Type; Float_Type)
   --  This function shall compute the logarithm of <X> with the specified base
     Pre  => X > 0.0 and then Base > 0.0 and then Base /= 1.0,
     Post => Log'Result = Log (X) / Log (Base)
       and then (if X = 1.0 then Log'Result = 0.0)
       and then (if X = Base then Log'Result = 1.0)
       and then (if (X > 1.0 and then Base > 1.0)
                   or else (X < 1.0 and then Base < 1.0)
                 then Log'Result > 0.0)
       and then (if (X > 1.0 and then Base < 1.0)
                   or else (X < 1.0 and then Base > 1.0)
                 then Log'Result < 0.0)
       and then (if Base >= 2.0 then Log'Result in
                   Float_Type'Base (Float_Type'Machine_Emin
                                    - Float_Type'Machine_Mantissa - 1) ..
                   Float_Type'Base (Float_Type'Machine_Emax + 1));

   function Exp (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Exp (Float_Type)
   --  This function shall compute the exponent of <X>
     Pre  => X < Float_Type'Base (Float_Type'Machine_Emax) * 0.69314_71805,
     Post => Exp'Result >= 0.0
       and then (if X = 0.0 then Exp'Result = 1.0)
       and then (if X >= 0.0 then Exp'Result >= 1.0)
       and then (if X <= 0.0 then Exp'Result <= 1.0)
       and then Exp'Result >= 1.0 + X - 4.0 * Float_Type'Base'Model_Epsilon
       and then (if X in 0.0 .. 1.0 then Exp'Result <=
                   1.0 + 1.75 * X + 4.0 * Float_Type'Base'Model_Epsilon)
       and then (if X <= 10.0 then Exp'Result <= 22_026.5)
       and then (if X in -1.0 .. 0.0 then Exp'Result <=
                   1.0 + 0.625 * X + 4.0 * Float_Type'Base'Model_Epsilon)
       and then (if X > -Float_Type'Base (Float_Type'Machine_Emax)
                            * 0.69314_71805
                 then Exp'Result > 0.0);

   function "**" (Left, Right : Float_Type'Base) return Float_Type'Base with
   --  @llr "**" (Float_Type; Float_Type)
   --  This function shall compute <Left> to the power of <Right>
     Pre  => Left >= 0.0
       and then (if Left = 0.0 then Right > 0.0)

       --  The result is finite, and Right is not so large that the function
       --  returns a NaN. The body has the logarithm of a Left near 1.0 with an
       --  absolute error, which a large Right multiplies.

       and then
         (Left = 0.0
           or else (Left <= 1.0 and then Right in 0.0 .. 1.0E5)
           or else (Left >= 1.0 and then Right in -1.0E5 .. 1.0)
           or else Right * Log (Left) in
             -1.0E6 .. 0.692 * Float_Type'Base (Float_Type'Machine_Emax)
                         - 0.25 * Float_Type'Base'Model_Epsilon * abs Right),
     Post => "**"'Result >= 0.0
       and then (if Right = 0.0 then "**"'Result = 1.0)
       and then (if Right = 1.0 then "**"'Result = Left)
       and then (if Left  = 1.0 then "**"'Result = 1.0)
       and then (if Left  = 0.0 then "**"'Result = 0.0)
       and then (if (Left <= 1.0 and then Right >= 0.0)
                   or else (Left >= 1.0 and then Right <= 0.0)
                 then "**"'Result <= 1.0)
       and then (if (Left <= 1.0 and then Right <= 0.0)
                   or else (Left >= 1.0 and then Right >= 0.0)
                 then "**"'Result
                   >= 1.0 - 2.0 * Float_Type'Base'Model_Epsilon);

   function Sin (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Sin (Float_Type)
   --  This function shall return the sine of <X>
     Post => Sin'Result in -1.0 .. 1.0
       and then (if X >= 0.0 then Sin'Result <= X)
       and then (if X <= 0.0 then Sin'Result >= X)

       --  Pi as a Float is above Pi, and its sine is negative

       and then (if X in 0.0 .. 3.1415925 then Sin'Result >= 0.0)
       and then (if X in -3.1415925 .. 0.0 then Sin'Result <= 0.0)
       and then (if X in 3.1415927 .. 6.283185 then Sin'Result <= 0.0)
       and then (if X in 0.0 .. 1.5707963 then Sin'Result >= 0.636 * X)
       and then (if X in -1.5707963 .. 0.0 then Sin'Result <= 0.636 * X);

   function Sin (X, Cycle : Float_Type'Base) return Float_Type'Base with
   --  @llr Sin (Float_Type; Float_Type)
   --  This function shall return the sine of <X> with the specified base
     Pre  => Cycle > 0.0,
     Post => Sin'Result in -1.0 .. 1.0
       and then (if X = 0.0 then Sin'Result = 0.0)
       and then
         (if Cycle >= 8.0 * Float_Type'Base'Model_Small then
            (if X = Cycle / 4.0 then Sin'Result = 1.0)
            and then (if X = -Cycle / 4.0 then Sin'Result = -1.0)
            and then (if abs X = Cycle / 2.0 then Sin'Result = 0.0)
            and then (if abs X = Cycle then Sin'Result = 0.0)
            and then (if X in 0.0 .. Cycle / 2.0 then Sin'Result >= 0.0)
            and then (if X in Cycle / 2.0 .. Cycle then Sin'Result <= 0.0)
            and then (if X in -Cycle / 2.0 .. 0.0 then Sin'Result <= 0.0)
            and then
              (if X in -Cycle .. -Cycle / 2.0 then Sin'Result >= 0.0));

   function Cos (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Cos (Float_Type)
   --  This function shall return the cosine of <X>
     Post => Cos'Result in -1.0 .. 1.0
       and then Cos'Result >= 1.0 - abs X
       and then (if X in -1.5707963 .. 1.5707963 then Cos'Result >= 0.0)
       and then (if abs X in 1.5707964 .. 4.712388 then Cos'Result <= 0.0)
       and then (if abs X in 4.712389 .. 7.853981 then Cos'Result >= 0.0);

   function Cos (X, Cycle : Float_Type'Base) return Float_Type'Base with
   --  @llr Cos (Float_Type; Float_Type)
   --  This function shall return the cosine of <X> with the specified base
     Pre  => Cycle > 0.0,
     Post => Cos'Result in -1.0 .. 1.0
       and then
         (if Cycle >= 8.0 * Float_Type'Base'Model_Small then
            (if X = 0.0 then Cos'Result = 1.0)
            and then (if abs X = Cycle / 4.0 then Cos'Result = 0.0)
            and then (if abs X = Cycle / 2.0 then Cos'Result = -1.0)
            and then (if abs X <= Cycle / 4.0 then Cos'Result >= 0.0)

            --  With a distance to 0.75 * Cycle, which can be inexact

            and then
              (if abs X in Cycle / 4.0 ..
                           Cycle * (0.75 - Float_Type'Base'Model_Epsilon)
               then Cos'Result <= 0.0)
            and then
              (if abs X in Cycle * (0.75 + Float_Type'Base'Model_Epsilon) ..
                           Cycle
               then Cos'Result >= 0.0));

   function Tan (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Tan (Float_Type)
   --  This function shall return the tangent of <X>
     Post => (if X = 0.0 then Tan'Result = 0.0)
       and then (if X in 0.0 .. 1.5707963 then Tan'Result >= X)
       and then (if X in -1.5707963 .. 0.0 then Tan'Result <= X)
       and then (if X in -0.785398 .. 0.785398
                 then Tan'Result in -1.0 .. 1.0);

   function Tan (X, Cycle : Float_Type'Base) return Float_Type'Base with
   --  @llr Tan (Float_Type; Float_Type)
   --  This function shall return the tangent of <X> with the specified base
     Pre  => Cycle > 0.0
       and then abs (Float_Type'Base'Remainder (X, Cycle) / Cycle) /= 0.25,
     Post => (if X = 0.0 then Tan'Result = 0.0)
       and then
         (if Cycle >= 8.0 * Float_Type'Base'Model_Small then
            (if abs X = Cycle / 2.0 then Tan'Result = 0.0)
            and then (if X in 0.0 .. Cycle / 4.0 then Tan'Result >= 0.0)
            and then (if X in -Cycle / 4.0 .. 0.0 then Tan'Result <= 0.0));

   function Cot (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Cot (Float_Type)
   --  This function shall return the cotangent of <X>
     Pre  => abs X >= 8.0 * Float_Type'Base'Model_Small,
     Post => Cot'Result = 1.0 / Tan (X)
       and then (if X in 0.0 .. 1.5707963 then Cot'Result >= 0.0)
       and then (if X in -1.5707963 .. 0.0 then Cot'Result <= 0.0);

   function Cot (X, Cycle : Float_Type'Base) return Float_Type'Base with
   --  @llr Cot (Float_Type; Float_Type)
   --  This function shall return the cotangent of <X> with the specified base
     Pre  => Cycle > 0.0
       and then abs (Float_Type'Base'Remainder (X, Cycle) / Cycle) /= 0.5
       and then abs (Float_Type'Base'Remainder (X, Cycle) / Cycle)
                  >= 8.0 * Float_Type'Base'Model_Small;

   function Arcsin (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Arcsin (Float_Type)
   --  This function shall return the inverse sine of <X>
     Pre  => X in -1.0 .. 1.0,
     Post => Arcsin'Result in -Pi / 2.0 .. Pi / 2.0
       and then (if X = 0.0 then Arcsin'Result = 0.0)
       and then (if X = 1.0 then Arcsin'Result = Pi / 2.0)
       and then (if X = -1.0 then Arcsin'Result = -Pi / 2.0)
       and then (if X >= 0.0 then Arcsin'Result >= 0.0)
       and then (if X <= 0.0 then Arcsin'Result <= 0.0)
       and then abs Arcsin'Result
                  >= abs X * (1.0 - 4.0 * Float_Type'Base'Model_Epsilon)
       and then abs Arcsin'Result <= 1.571 * abs X;

   function Arcsin (X, Cycle : Float_Type'Base) return Float_Type'Base with
   --  @llr Arcsin (Float_Type; Float_Type)
   --  This function shall return the inverse sine of <X> with the specified
   --  base
     Pre  => X in -1.0 .. 1.0 and then Cycle > 0.0,
     Post => Arcsin'Result in -Cycle / 4.0 .. Cycle / 4.0
       and then (if X = 0.0 then Arcsin'Result = 0.0)
       and then (if X = 1.0 then Arcsin'Result = Cycle / 4.0)
       and then (if X = -1.0 then Arcsin'Result = -Cycle / 4.0)
       and then (if X >= 0.0 then Arcsin'Result >= 0.0)
       and then (if X <= 0.0 then Arcsin'Result <= 0.0);

   function Arccos (X  : Float_Type'Base) return Float_Type'Base with
   --  @llr Arccos (Float_Type)
   --  This function shall return the inverse cosine of <X>
     Pre  => X in -1.0 .. 1.0,
     Post => Arccos'Result in 0.0 .. Pi
       and then (if X = 1.0 then Arccos'Result = 0.0)
       and then (if X = -1.0 then Arccos'Result >= 3.1415925)
       and then (if X >= 0.0 then Arccos'Result <= Pi / 2.0)
       and then (if X <= 0.0 then Arccos'Result >= 1.5707962);

   function Arccos  (X, Cycle    : Float_Type'Base) return Float_Type'Base with
   --  @llr Arccos (Float_Type; Float_Type)
   --  This function shall return the inverse cosine of <X> with the specified
   --  base
     Pre  => X in -1.0 .. 1.0
       and then Cycle >= 8.0 * Float_Type'Base'Model_Small,
     Post => Arccos'Result in 0.0 .. Cycle / 2.0
       and then (if X = 1.0 then Arccos'Result = 0.0)
       and then (if X = 0.0 then Arccos'Result = Cycle / 4.0)
       and then (if X = -1.0 then Arccos'Result = Cycle / 2.0)
       and then (if X >= 0.0 then Arccos'Result <= Cycle / 4.0)
       and then (if X <= 0.0 then Arccos'Result >= Cycle
                   * (0.25 - Float_Type'Base'Model_Epsilon));

   function Arctan
     (Y : Float_Type'Base;
      X : Float_Type'Base := 1.0) return Float_Type'Base with
   --  @llr Arctan (Float_Type; Float_Type)
   --  This function shall compute the principal value of the inverse tangent
   --  of <Y> / <X>
     Pre  => X /= 0.0 or else Y /= 0.0,
     Post => Arctan'Result in -Pi .. Pi
       and then (if X > 0.0 and then Y = 0.0 then Arctan'Result = 0.0)
       and then (if X = 0.0 and then Y > 0.0 then Arctan'Result = Pi / 2.0)
       and then (if X = 0.0 and then Y < 0.0 then Arctan'Result = -Pi / 2.0)
       and then (if X < 0.0 and then Y = 0.0 then abs Arctan'Result = Pi)
       and then (if Y > 0.0 then Arctan'Result >= 0.0)
       and then (if Y < 0.0 then Arctan'Result <= 0.0)
       and then (if X >= 0.0 then abs Arctan'Result <= Pi / 2.0)
       and then (if X <= 0.0 then abs Arctan'Result >= Pi / 2.0)
       and then (if X >= abs Y then abs Arctan'Result <= Pi / 4.0)
       and then (if X <= -abs Y then abs Arctan'Result >= 2.356)
       and then (if abs X <= abs Y
                 then abs Arctan'Result in 0.785398 .. 2.3562)
       and then (if X >= 1.0 then abs Arctan'Result <= abs Y);

   function Arctan
     (Y     : Float_Type'Base;
      X     : Float_Type'Base := 1.0;
      Cycle : Float_Type'Base) return Float_Type'Base with
   --  @llr Arctan (Float_Type; Float_Type; Float_Type)
   --  This function shall compute the principal value of the inverse tangent
   --  of <Y> / <X> with the specified base
     Pre  => (X /= 0.0 or else Y /= 0.0)
       and then Cycle in 8.0 * Float_Type'Base'Model_Small ..
                         Float_Type'Base'Last / 4.0,
     Post => (if X > 0.0 and then Y = 0.0 then Arctan'Result = 0.0)
       and then (if X = 0.0 and then Y > 0.0
                 then Arctan'Result = Cycle / 4.0)
       and then (if X = 0.0 and then Y < 0.0
                 then Arctan'Result = -Cycle / 4.0)
       and then (if X < 0.0 and then Y = 0.0
                 then abs Arctan'Result = Cycle / 2.0)
       and then (if Y > 0.0 then Arctan'Result >= 0.0)
       and then (if Y < 0.0 then Arctan'Result <= 0.0)

       --  For some cycles, the result can be the next number above Cycle / 2.0
       --  or Cycle / 4.0. For the usual ones it is not.

       and then abs Arctan'Result
                  <= Cycle * (0.5 + Float_Type'Base'Model_Epsilon)
       and then (if X >= 0.0 then abs Arctan'Result
                   <= Cycle * (0.25 + Float_Type'Base'Model_Epsilon))
       and then (if X <= 0.0 then abs Arctan'Result
                   >= Cycle * (0.25 - Float_Type'Base'Model_Epsilon))
       and then (if X >= abs Y then abs Arctan'Result
                   <= Cycle * (0.125 + Float_Type'Base'Model_Epsilon))
       and then
         (if Cycle in 1.0 | 2.0 | 24.0 | 60.0 | 100.0 | 360.0 | 400.0
          then abs Arctan'Result <= Cycle / 2.0
            and then (if X >= 0.0
                      then abs Arctan'Result <= Cycle / 4.0));

   function Arccot
     (X : Float_Type'Base;
      Y : Float_Type'Base := 1.0) return Float_Type'Base with
   --  @llr Arccot (Float_Type; Float_Type)
   --  This function shall compute the principal value of the inverse cotangent
   --  of <Y> / <X>
     Pre  => X /= 0.0 or else Y /= 0.0,
     Post => Arccot'Result = Arctan (Y, X);

   function Arccot
     (X     : Float_Type'Base;
      Y     : Float_Type'Base := 1.0;
      Cycle : Float_Type'Base) return Float_Type'Base with
   --  @llr Arccot (Float_Type; Float_Type; FLoat_Type)
   --  This function shall compute the principal value of the inverse cotangent
   --  of <Y> / <X> with the specified base
     Pre  => (X /= 0.0 or else Y /= 0.0)
       and then Cycle in 8.0 * Float_Type'Base'Model_Small ..
                         Float_Type'Base'Last / 4.0,
     Post => Arccot'Result = Arctan (Y, X, Cycle);

   function Sinh (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Sinh (Float_Type)
   --  This function shall return the hyperbolic sine of <X>
     Pre  => abs X < Float_Type'Base (Float_Type'Machine_Emax) * 0.69314_71805,
     Post => (if X = 0.0 then Sinh'Result = 0.0)
       and then (if X >= 0.0 then Sinh'Result >= X)
       and then (if X <= 0.0 then Sinh'Result <= X)
       and then (if X in -1.0 .. 1.0
                 then abs Sinh'Result <= 1.1753 * abs X);

   function Cosh (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Cosh (Float_Type)
   --  This function shall return the hyperbolic cosine of <X>
     Pre  => abs X < Float_Type'Base (Float_Type'Machine_Emax) * 0.69314_71805,
     Post => Cosh'Result >= 1.0
       and then Cosh'Result >= abs X
       and then (if X = 0.0 then Cosh'Result = 1.0)
       and then (if X in -1.0 .. 1.0 then Cosh'Result <= 1.5431);

   function Tanh (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Tanh (Float_Type)
   --  This function shall return the hyperbolic tangent of <X>
     Post => Tanh'Result in -1.0 .. 1.0
       and then (if X >= 0.0 then Tanh'Result in 0.0 .. X)
       and then (if X <= 0.0 then Tanh'Result in X .. 0.0);

   function Coth (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Coth (Float_Type)
   --  This function shall return the hyperbolic cotangent of <X>
     Pre  => abs X >= 8.0 * Float_Type'Base'Model_Small,
     Post => Coth'Result = 1.0 / Tanh (X)
       and then (if X > 0.0 then Coth'Result >= 1.0 else Coth'Result <= -1.0);

   function Arcsinh (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Arcsinh (Float_Type)
   --  This function shall return the inverse hyperbolic sine of <X>
     Post => (if X >= 0.0 then Arcsinh'Result >= 0.0)
       and then (if X <= 0.0 then Arcsinh'Result <= 0.0)
       and then abs Arcsinh'Result
                  * (1.0 - 4.0 * Float_Type'Base'Model_Epsilon) <= abs X
       and then abs Arcsinh'Result
                  <= 0.6932 * Float_Type'Base (Float_Type'Machine_Emax + 1);

   function Arccosh (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Arccosh (Float_Type)
   --  This function shall return the inverse hyperbolic cosine of <X>
     Pre  => X >= 1.0,
     Post => Arccosh'Result in 0.0 .. X
       and then (if X = 1.0 then Arccosh'Result = 0.0)
       and then Arccosh'Result
                  <= 0.6932 * Float_Type'Base (Float_Type'Machine_Emax + 1);

   function Arctanh (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Arctanh (Float_Type)
   --  This function shall return the inverse hyperbolic tangent of <X>
     Pre  => abs X < 1.0,
     Post => (if X = 0.0 then Arctanh'Result = 0.0)
       and then (if X >= 0.0 then Arctanh'Result >= 0.0)
       and then (if X <= 0.0 then Arctanh'Result <= 0.0)
       and then abs Arctanh'Result
                  >= abs X * (1.0 - 4.0 * Float_Type'Base'Model_Epsilon)
       and then abs Arctanh'Result
                  <= 0.35 * Float_Type'Base (Float_Type'Machine_Mantissa + 1);

   function Arccoth (X : Float_Type'Base) return Float_Type'Base with
   --  @llr Arccoth (Float_Type)
   --  This function shall return the inverse hyperbolic cotangent of <X>
     Pre  => abs X > 1.0,
     Post => (if X > 0.0 then Arccoth'Result >= 0.0)
       and then (if X < 0.0 then Arccoth'Result <= 0.0)
       and then abs Arccoth'Result
                  <= 0.35 * Float_Type'Base (Float_Type'Machine_Mantissa + 1);

end System.Generic_C_Math_Interface;
