--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Chip_Start: what the start-up code calls when .data and .bss are
--  ready: caches, voltage and clocks, temperature sensor.

pragma Restrictions (No_Elaboration_Code);

with System.Clock_Status;
with System.IMXRT_Clocks;
with System.IMXRT_MPU;
with System.IMXRT_Temperature;

package System.Chip_Start
  with SPARK_Mode,
       Abstract_State => (Hardware with External),
       Initializes    => Hardware
is
   pragma Preelaborate;
   use all type System.Clock_Status.Status;

   procedure Initialize
     with Export, Convention => C, External_Name => "__gnat_clock_init",
          Global => (In_Out => (Hardware, System.IMXRT_Clocks.Hardware,
                                System.IMXRT_MPU.Hardware,
                                System.IMXRT_Temperature.Hardware),
                     Output => System.Clock_Status.Current),
          Always_Terminates,
          Post => System.Clock_Status.Current /= Not_Run;
end System.Chip_Start;
