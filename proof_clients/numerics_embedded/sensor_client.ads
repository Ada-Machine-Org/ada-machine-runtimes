--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

--  What an application can prove with the contracts of the sorting, random
--  number, vector and complex number packages

with Ada.Numerics.Complex_Arrays;  use Ada.Numerics.Complex_Arrays;
with Ada.Numerics.Complex_Types;   use Ada.Numerics.Complex_Types;
with Ada.Numerics.Discrete_Random;
with Ada.Numerics.Real_Arrays;     use Ada.Numerics.Real_Arrays;

package Sensor_Client with
  SPARK_Mode
is
   type Sample is range 0 .. 4095;
   type Index is range 0 .. 15;
   type Samples is array (Index range <>) of Sample;

   subtype Window is Samples (0 .. 8);

   function Median (X : Window) return Sample with
     Post => (for some J in Window'Range => Median'Result = X (J));

   procedure Limits (X : Window; Low, High : out Sample) with
     Post => (for all J in Window'Range => X (J) in Low .. High);

   subtype Vector_3 is Real_Vector (1 .. 3);
   subtype Matrix_3 is Real_Matrix (1 .. 3, 1 .. 3);

   function Calibrated
     (Scale : Matrix_3; Raw, Offset : Vector_3) return Vector_3;
   --  Scale * Raw + Offset

   function Middle (X, Y : Vector_3) return Vector_3 with
     Pre  => (for all J in X'Range =>
                X (J) in -1000.0 .. 1000.0
                  and then Y (J) in -1000.0 .. 1000.0),
     Post => (for all J in X'Range => Middle'Result (J) in -1000.0 .. 1000.0);

   function Turned_Back (Rotation : Matrix_3) return Matrix_3 with
     Post =>
       (for all J in 1 .. 3 =>
          (for all K in 1 .. 3 =>
             Turned_Back'Result (J, K) = Rotation (K, J)));
   --  The inverse of a rotation

   function No_Rotation return Matrix_3 with
     Post =>
       (for all J in 1 .. 3 =>
          (for all K in 1 .. 3 =>
             No_Rotation'Result (J, K) = (if J = K then 1.0 else 0.0)));

   function Gain (Z : Complex) return Float with
     Post => Gain'Result >= 0.0;

   subtype Spectrum is Complex_Vector (0 .. 7);
   subtype Amplitudes is Real_Vector (0 .. 7);

   function Amplitude (Z : Spectrum) return Amplitudes with
     Post => (for all J in Z'Range => Amplitude'Result (J) >= 0.0);

   function Phase (Z : Complex) return Float with
     Pre  => Im (Z) > 0.0,
     Post => Phase'Result in 0.0 .. 180.0;

   procedure Remove_Offset (Z : in out Complex) with
     Post => Re (Z) = 0.0 and then Im (Z) = Im (Z'Old);

   type Channel is mod 16;
   package Random_Channel is new Ada.Numerics.Discrete_Random (Channel);

   procedure Next_Channel
     (Gen  : in out Random_Channel.Generator;
      Last : Channel;
      Next : out Channel)
   with
     Post => Next <= Last;

end Sensor_Client;
