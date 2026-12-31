--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Clock_Status: how the clocks came up, for the application (symbol
--  __clock_status)

pragma Restrictions (No_Elaboration_Code);

package System.Clock_Status with SPARK_Mode is
   pragma Preelaborate;

   type Status is
     (Not_Run,
      As_Configured,
      No_Voltage,      --  the converter did not reach the voltage
      No_PLL,          --  the PLL did not lock
      No_Switch);      --  a divider or a switch did not answer
   for Status use (0, 1, 2, 3, 4);
   for Status'Size use 32;
   --  After the last three the processor stays on the crystal, 24 MHz. Time
   --  is right even then, because the timers always count the crystal.

   Current : Status := Not_Run
     with Volatile, Async_Readers, Export,
          External_Name => "__clock_status";
   --  Written once, by the start-up code before any elaboration
end System.Clock_Status;
