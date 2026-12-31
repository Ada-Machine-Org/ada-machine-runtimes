--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Clock_Status: how the clocks came up, for the application and for a
--  debug probe (symbol __clock_status)

pragma Restrictions (No_Elaboration_Code);

package System.Clock_Status with SPARK_Mode is
   pragma Preelaborate;

   type Status is
     (Not_Run,
      Running,       --  as configured
      No_Crystal,    --  the crystal did not start: the processor runs from the
                     --  ring oscillator, a few MHz, and all times are wrong
      No_PLL);       --  a PLL did not lock: USB may not work, the processor
                     --  may run at the frequency of the crystal; the timer is
                     --  right
   for Status use (0, 1, 2, 3);
   for Status'Size use 32;

   Current : Status := Not_Run
     with Volatile, Async_Readers, Export,
          External_Name => "__clock_status";
   --  Written once, by the start-up code before any elaboration
end System.Clock_Status;
