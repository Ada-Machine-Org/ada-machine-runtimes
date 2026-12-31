--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.RP2_Chip: the steps of the clock set-up that differ between RP2040
--  and RP2350. Only System.RP2_Clocks calls them. This is the version for the
--  RP2040.

pragma Restrictions (No_Elaboration_Code);

package System.RP2_Chip
  with SPARK_Mode,
       Abstract_State => (Hardware with External),
       Initializes    => Hardware
is
   pragma Preelaborate;

   procedure Raise_Voltage
     with Global => (In_Out => Hardware), Always_Terminates;
   --  The core voltage that the frequency needs. The caller then waits.

   procedure Start_Peripheral_Clocks
     with Global => (In_Out => Hardware), Always_Terminates;
   --  clk_peri from clk_sys, the others from the USB PLL. Undivided, except
   --  that of the RTC.

   procedure Start_Ticks
     with Global => (In_Out => Hardware), Always_Terminates;
   --  One pulse per microsecond from clk_ref, for the timers and the watchdog
end System.RP2_Chip;
