--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.IMXRT_Temperature: the sensor in the chip raises interrupt 64 when
--  the chip is hotter than Temperature_Limit. The runtime then stops the
--  program like after a fault (System.Faults), which also lets the chip cool
--  down. An application that wants to do something else sets the limit to 0.

pragma Restrictions (No_Elaboration_Code);

package System.IMXRT_Temperature
  with SPARK_Mode,
       Abstract_State => (Hardware with External),
       Initializes    => Hardware
is
   pragma Preelaborate;

   Panic_Interrupt : constant := 64;

   --  Each chip is measured in the factory at 25 degrees and at one higher
   --  temperature. The count of the sensor falls when it gets warmer.

   Room : constant := 25;

   type Count is range 0 .. 4095;
   type Degrees is range 0 .. 255;

   type Calibration is record
      Hot_Temperature : Degrees;
      Hot_Count       : Count;
      Room_Count      : Count;
   end record;

   function Is_Valid (C : Calibration) return Boolean is
     (C.Hot_Temperature in 60 .. 150 and then C.Hot_Count > 0
      and then C.Room_Count > C.Hot_Count)
     with Global => null;

   function Count_At (T : Degrees; C : Calibration) return Integer is
     (Integer (C.Hot_Count)
      + (Integer (C.Hot_Temperature) - Integer (T))
        * (Integer (C.Room_Count) - Integer (C.Hot_Count))
        / (Integer (C.Hot_Temperature) - Room))
     with Pre => Is_Valid (C), Global => null;
   --  What the sensor shows at the temperature T

   procedure Watch (Limit : Degrees; OK : out Boolean)
     with Global => (In_Out => Hardware), Always_Terminates;
   --  Starts the sensor. Not OK: the chip has no calibration, or the limit is
   --  outside of what the sensor can show. The interrupt is not enabled here.

end System.IMXRT_Temperature;
