--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

--  What an application can prove with the contracts of the elementary
--  functions. No assertion here follows from the types alone.

package Function_Client with
  SPARK_Mode
is
   subtype Acceleration is Float range -100.0 .. 100.0;
   subtype Course is Float range 0.0 .. 360.0;
   subtype Fraction is Float range 0.0 .. 1.0;
   subtype Reading is Float range 1.0 .. 4096.0;

   function Length_Of (X, Y, Z : Acceleration) return Float with
     Post => Length_Of'Result in 0.0 .. 1000.0;
   --  The length of a vector

   function Course_To (East, North : Acceleration) return Course;

   function Duty_Cycle (Phase : Course) return Natural with
     Post => Duty_Cycle'Result <= 1000;
   --  A sine for a timer with a period of 1000

   function Smoothing (Time, Time_Constant : Fraction) return Fraction with
     Pre => Time_Constant >= 0.01;
   --  The part of the old value that remains in a filter of the first order

   function Corrected (Brightness : Fraction) return Fraction;
   --  Gamma correction

   function Level (X : Reading) return Float with
     Post => Level'Result in 0.0 .. 121.0;
   --  In decibel

   function Tilt (X : Acceleration) return Float with
     Post => Tilt'Result in -1.571 .. 1.571;
   --  The angle at which a sensor sees X m/s**2 of the gravity

   function Standard_Deviation (Variance : Long_Float) return Long_Float with
     Pre  => Variance in 0.0 .. 1.0E6,
     Post => Standard_Deviation'Result in 0.0 .. 1000.0;

   function Heading_East (Heading : Course) return Float with
     Post => Heading_East'Result in -1.0 .. 1.0;

   procedure Components (Heading : Course; East, North : out Float) with
     Post => (if Heading <= 180.0 then East >= 0.0 else East <= 0.0)
       and then (if Heading in 90.0 .. 269.0 then North <= 0.0)
       and then (if Heading <= 90.0 then North >= 0.0);
   --  A wind that blows to Heading

   procedure Constants with
     Ghost;
   --  Values that are exact

end Function_Client;
