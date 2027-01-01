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
      No_Crystal,      --  the crystal did not start
      No_PLL,          --  the PLL did not lock
      No_Power_Mode,   --  no high-speed run mode (Teensy 3.6 above 120 MHz)
      No_Switch);      --  a switch did not answer
   for Status use (0, 1, 2, 3, 4, 5);
   for Status'Size use 32;
   --  After the last four the processor runs from the crystal or from the
   --  internal oscillator, at 16 or about 21 MHz. The timer behind
   --  Ada.Real_Time counts the clock of the buses, so all times are too long.

   Current : Status := Not_Run
     with Volatile, Async_Readers, Export,
          External_Name => "__clock_status";
   --  Written once, by the start-up code before any elaboration
end System.Clock_Status;
