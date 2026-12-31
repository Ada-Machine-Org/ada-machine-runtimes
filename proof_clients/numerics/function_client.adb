--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Ada.Numerics.Elementary_Functions;
with Ada.Numerics.Long_Elementary_Functions;

package body Function_Client with
  SPARK_Mode
is
   use Ada.Numerics.Elementary_Functions;

   ------------
   -- Square --
   ------------

   --  In one step, the proof of Length_Of takes all the time it has at level 1

   function Square (X : Acceleration) return Float is (X * X) with
     Post => Square'Result in 0.0 .. 10_000.0;

   ---------------
   -- Length_Of --
   ---------------

   function Length_Of (X, Y, Z : Acceleration) return Float is
      Sum : constant Float := Square (X) + Square (Y) + Square (Z);
   begin
      pragma Assert (Sum in 0.0 .. 30_000.0);
      return Sqrt (Sum);
   end Length_Of;

   ---------------
   -- Course_To --
   ---------------

   function Course_To (East, North : Acceleration) return Course is
      Angle : Float;
   begin
      if East = 0.0 and then North = 0.0 then
         return 0.0;
      end if;
      Angle := Arctan (East, North, 360.0);
      pragma Assert (Angle in -180.0 .. 180.0);
      pragma Assert (if East > 0.0 then Angle >= 0.0);
      return (if Angle < 0.0 then Angle + 360.0 else Angle);
   end Course_To;

   ----------------
   -- Duty_Cycle --
   ----------------

   function Duty_Cycle (Phase : Course) return Natural is
     (Natural (500.0 + 500.0 * Sin (Phase, 360.0)));

   ---------------
   -- Smoothing --
   ---------------

   function Smoothing (Time, Time_Constant : Fraction) return Fraction is
     (Exp (-Time / Time_Constant));

   ---------------
   -- Corrected --
   ---------------

   function Corrected (Brightness : Fraction) return Fraction is
     (Brightness ** 2.2);

   -----------
   -- Level --
   -----------

   function Level (X : Reading) return Float is (20.0 * Log (X, 10.0));

   ----------
   -- Tilt --
   ----------

   function Tilt (X : Acceleration) return Float is
     (Arcsin (Float'Max (-1.0, Float'Min (1.0, X / 9.81))));

   ------------------------
   -- Standard_Deviation --
   ------------------------

   function Standard_Deviation (Variance : Long_Float) return Long_Float is
     (Ada.Numerics.Long_Elementary_Functions.Sqrt (Variance));

   ------------------
   -- Heading_East --
   ------------------

   function Heading_East (Heading : Course) return Float is
     (Sin (Heading * (Ada.Numerics.Pi / 180.0)));

   ----------------
   -- Components --
   ----------------

   procedure Components (Heading : Course; East, North : out Float) is
   begin
      East  := Sin (Heading, 360.0);
      North := Cos (Heading, 360.0);
   end Components;

   ---------------
   -- Constants --
   ---------------

   procedure Constants is
   begin
      pragma Assert (Sqrt (0.0) = 0.0);
      pragma Assert (Exp (0.0) = 1.0);
      pragma Assert (Log (1.0) = 0.0);
      pragma Assert (Log (10.0, 10.0) = 1.0);
      pragma Assert (Sin (0.0) = 0.0);
      pragma Assert (Cos (0.0) = 1.0);
      pragma Assert (Log (10.0) in 2.3025 .. 2.3026);
      pragma Assert (Sin (90.0, 360.0) = 1.0);
      pragma Assert (Sin (180.0, 360.0) = 0.0);
      pragma Assert (Cos (90.0, 360.0) = 0.0);
      pragma Assert (Cos (180.0, 360.0) = -1.0);
      pragma Assert (Arctan (1.0, 0.0, 360.0) in 0.0 .. 90.0);
      pragma Assert (Tanh (100.0) <= 1.0);
   end Constants;

end Function_Client;
