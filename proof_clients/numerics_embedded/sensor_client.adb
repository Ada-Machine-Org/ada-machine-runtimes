--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Ada.Containers.Generic_Array_Sort;

package body Sensor_Client with
  SPARK_Mode
is
   procedure Sort is
     new Ada.Containers.Generic_Array_Sort (Index, Sample, Samples);

   ------------
   -- Median --
   ------------

   function Median (X : Window) return Sample is
      Y : Samples := X;
   begin
      Sort (Y);
      pragma Assert (for all J in Y'Range => (if J <= 4 then Y (J) <= Y (4)));
      return Y (4);
   end Median;

   ------------
   -- Limits --
   ------------

   procedure Limits (X : Window; Low, High : out Sample) is
      Y : Samples := X;
   begin
      Sort (Y);
      Low  := Y (Y'First);
      High := Y (Y'Last);
   end Limits;

   ----------------
   -- Calibrated --
   ----------------

   function Calibrated
     (Scale : Matrix_3; Raw, Offset : Vector_3) return Vector_3
   is (Scale * Raw + Offset);

   ------------
   -- Middle --
   ------------

   function Middle (X, Y : Vector_3) return Vector_3 is (0.5 * (X + Y));

   -----------------
   -- Turned_Back --
   -----------------

   function Turned_Back (Rotation : Matrix_3) return Matrix_3 is
     (Transpose (Rotation));

   -----------------
   -- No_Rotation --
   -----------------

   function No_Rotation return Matrix_3 is (Unit_Matrix (3));

   ----------
   -- Gain --
   ----------

   function Gain (Z : Complex) return Float is (Modulus (Z));

   ---------------
   -- Amplitude --
   ---------------

   function Amplitude (Z : Spectrum) return Amplitudes is (Modulus (Z));

   -----------
   -- Phase --
   -----------

   function Phase (Z : Complex) return Float is (Argument (Z, 360.0));

   -------------------
   -- Remove_Offset --
   -------------------

   procedure Remove_Offset (Z : in out Complex) is
   begin
      Set_Re (Z, 0.0);
   end Remove_Offset;

   ------------------
   -- Next_Channel --
   ------------------

   procedure Next_Channel
     (Gen  : in out Random_Channel.Generator;
      Last : Channel;
      Next : out Channel) is
   begin
      Next := Random_Channel.Random (Gen, 0, Last);
   end Next_Channel;

end Sensor_Client;
