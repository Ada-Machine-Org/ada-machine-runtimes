--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Clock_Status: how the clocks came up, for the application and for a
--  debug probe (symbol __clock_status)

pragma Restrictions (No_Elaboration_Code);

package System.Clock_Status with SPARK_Mode is
   pragma Preelaborate;

   type Status is
     (Not_Run,
      PLL_From_HSE,    --  as configured
      PLL_From_HSI,    --  the crystal did not start; right frequency, less
                       --  accurate
      No_Clock_Unit,   --  a simulator without clock control
      Failed);         --  the PLL did not lock: 16 MHz, and all times wrong
   for Status use (0, 1, 2, 3, 4);
   for Status'Size use 32;

   Current : Status := Not_Run
     with Volatile, Async_Readers, Export,
          External_Name => "__clock_status";
   --  Written once, by the start-up code before any elaboration
end System.Clock_Status;
