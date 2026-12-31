--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Clock_Status: how the processor clock came up, for the application
--  and for a debug probe (symbol __clock_status). Ada.Real_Time does not
--  depend on it.

pragma Restrictions (No_Elaboration_Code);

package System.Clock_Status with SPARK_Mode is
   pragma Preelaborate;

   type Status is
     (Not_Run,
      As_Configured,   --  the registers have the values for CPU_MHz
      Failed);         --  they do not; a simulator without clock control
   for Status use (0, 1, 2);
   for Status'Size use 32;

   Current : Status := Not_Run
     with Volatile, Async_Readers, Export,
          External_Name => "__clock_status";
   --  Written once, by the start-up code before any elaboration
end System.Clock_Status;
