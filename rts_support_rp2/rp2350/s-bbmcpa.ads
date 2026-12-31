--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.MCU_Parameters: addresses and limits of the RP2350.
--  Source: hardware/regs/*.h of the pico-sdk 2.3.1, commit
--  079c6f39023649b154152db30f1d781e884879bc, src/rp2350/hardware_regs.

pragma Restrictions (No_Elaboration_Code);

package System.BB.MCU_Parameters is
   pragma Pure;

   --  Processor

   Has_FPU            : constant Boolean := True;
   Is_ARMv6m          : constant Boolean := False;
   NVIC_Priority_Bits : constant := 4;
   Last_Interrupt     : constant := 51;

   --  Clock of the processor

   Default_MHz     : constant := 150;
   Max_MHz         : constant := 150;
   Max_MHz_At_1V10 : constant := 150;

   --  Base addresses

   Clocks_Base  : constant := 16#4001_0000#;
   Resets_Base  : constant := 16#4002_0000#;
   XOSC_Base    : constant := 16#4004_8000#;
   PLL_Sys_Base : constant := 16#4005_0000#;
   PLL_USB_Base : constant := 16#4005_8000#;
   Timer_Base   : constant := 16#400B_0000#;

   Watchdog_Base : constant := 16#400D_8000#;
   PSM_Base      : constant := 16#4001_8000#;

   --  What a reset by the watchdog covers: all but the two oscillators

   Watchdog_Resets : constant := 16#01FF_FFF3#;

   --  Offsets in the clock unit

   Resus_Ctrl : constant := 16#84#;

   --  A clock divider of one

   Undivided : constant := 16#0001_0000#;

   --  Offsets in TIMER0

   INTR : constant := 16#3C#;
   INTE : constant := 16#40#;
   INTF : constant := 16#44#;

   --  Bits of the reset unit

   All_Resets      : constant := 16#1FFF_FFFF#;
   Reset_IO_QSPI   : constant := 2 ** 7;
   Reset_Pads_QSPI : constant := 2 ** 10;
   Reset_PLL_Sys   : constant := 2 ** 14;
   Reset_PLL_USB   : constant := 2 ** 15;
   Reset_Syscfg    : constant := 2 ** 20;
   Reset_Timer     : constant := 2 ** 23;
   Reset_USB       : constant := 2 ** 28;

   --  Interrupt of alarm 3 of TIMER0

   Alarm_Interrupt : constant := 3;
end System.BB.MCU_Parameters;
