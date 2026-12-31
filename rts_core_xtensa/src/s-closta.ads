--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Clock_Status: how the clocks came up, for the application and for a
--  debug probe (symbol __clock_status)

pragma Restrictions (No_Elaboration_Code);

package System.Clock_Status with SPARK_Mode is
   pragma Preelaborate;

   type Status is
     (Not_Run,
      PLL,          --  as configured
      Reduced,      --  ESP32 that is not rated for 240 MHz: 160 MHz instead
      Failed);      --  ESP32-S3: the PLL did not report that it is ready. The
                    --  processor runs from the crystal, 40 MHz. All times of
                    --  Ada.Real_Time are right in spite of that.
   for Status use (0, 1, 2, 3);
   for Status'Size use 32;

   Current : Status := Not_Run
     with Volatile, Async_Readers, Export,
          External_Name => "__clock_status";
   --  Written once, by the start-up code before any elaboration
end System.Clock_Status;
