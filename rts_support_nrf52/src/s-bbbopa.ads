--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Parameters: the clocks of an nRF52. The processor always
--  runs at 64 MHz, from the internal oscillator or from the 32 MHz crystal.

pragma Restrictions (No_Elaboration_Code);

package System.BB.Board_Parameters is
   pragma Pure;

   Main_Clock_Frequency : constant := 64_000_000;

   LFCLK_Hz : constant := 32_768;
   --  What the real-time counters (RTC) count

end System.BB.Board_Parameters;
