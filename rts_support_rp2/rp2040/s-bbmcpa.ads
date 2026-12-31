--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.MCU_Parameters: addresses and limits of the RP2040.
--  Source: hardware/regs/*.h of the pico-sdk 2.3.1, commit
--  079c6f39023649b154152db30f1d781e884879bc, src/rp2040/hardware_regs.

pragma Restrictions (No_Elaboration_Code);

package System.BB.MCU_Parameters is
   pragma Pure;

   --  Processor

   Has_FPU            : constant Boolean := False;
   Is_ARMv6m          : constant Boolean := True;
   NVIC_Priority_Bits : constant := 2;
   Last_Interrupt     : constant := 31;

   --  Clock of the processor

   Default_MHz     : constant := 125;
   Max_MHz         : constant := 200;
   Max_MHz_At_1V10 : constant := 133;

   --  Base addresses

   Clocks_Base  : constant := 16#4000_8000#;
   Resets_Base  : constant := 16#4000_C000#;
   XOSC_Base    : constant := 16#4002_4000#;
   PLL_Sys_Base : constant := 16#4002_8000#;
   PLL_USB_Base : constant := 16#4002_C000#;
   Timer_Base   : constant := 16#4005_4000#;

   Watchdog_Base : constant := 16#4005_8000#;
   PSM_Base      : constant := 16#4001_0000#;

   --  What a reset by the watchdog covers: all but the two oscillators

   Watchdog_Resets : constant := 16#0001_FFFC#;

   --  Offsets in the clock unit

   Resus_Ctrl : constant := 16#78#;

   --  A clock divider of one

   Undivided : constant := 16#0000_0100#;

   --  Offsets in the timer

   INTR : constant := 16#34#;
   INTE : constant := 16#38#;
   INTF : constant := 16#3C#;

   --  Bits of the reset unit

   All_Resets      : constant := 16#01FF_FFFF#;
   Reset_IO_QSPI   : constant := 2 ** 6;
   Reset_Pads_QSPI : constant := 2 ** 9;
   Reset_PLL_Sys   : constant := 2 ** 12;
   Reset_PLL_USB   : constant := 2 ** 13;
   Reset_Syscfg    : constant := 2 ** 18;
   Reset_Timer     : constant := 2 ** 21;
   Reset_USB       : constant := 2 ** 24;

   --  Interrupt of alarm 3

   Alarm_Interrupt : constant := 3;
end System.BB.MCU_Parameters;
