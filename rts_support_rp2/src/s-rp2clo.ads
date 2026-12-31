--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.RP2_Clocks: brings the clocks up as System.BB.Board_Parameters
--  says and starts the timer of the runtime. The start-up code calls it before
--  the main program.

pragma Restrictions (No_Elaboration_Code);

with System.Clock_Status;
with System.RP2_Chip;

package System.RP2_Clocks
  with SPARK_Mode,
       Abstract_State => (Hardware with External),
       Initializes    => Hardware
is
   pragma Preelaborate;
   use all type System.Clock_Status.Status;

   procedure Setup (Result : out System.Clock_Status.Status)
     with Global => (In_Out => (Hardware, System.RP2_Chip.Hardware)),
          Always_Terminates,
          Post => Result /= Not_Run;

   procedure Initialize
     with Export, Convention => C, External_Name => "__gnat_clock_init",
          Global => (In_Out => (Hardware, System.RP2_Chip.Hardware),
                     Output => System.Clock_Status.Current),
          Always_Terminates,
          Post => System.Clock_Status.Current /= Not_Run;
end System.RP2_Clocks;
