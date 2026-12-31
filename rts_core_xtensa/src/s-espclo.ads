--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Esp_Clocks: brings the clocks up as System.BB.Board_Parameters says.
--  The start code calls it before the main program. The linker script puts
--  this unit into internal memory, because the clock of the flash changes with
--  that of the bus.

pragma Restrictions (No_Elaboration_Code);

with System.Clock_Status;

package System.Esp_Clocks
  with SPARK_Mode,
       Abstract_State => (Hardware with External),
       Initializes    => Hardware
is
   pragma Preelaborate;

   procedure Setup (Result : out System.Clock_Status.Status)
     with Global => (In_Out => Hardware), Always_Terminates;

   procedure Initialize
     with Export, Convention => C, External_Name => "__gnat_clock_init",
          Global => (In_Out => Hardware,
                     Output => System.Clock_Status.Current),
          Always_Terminates;
end System.Esp_Clocks;
