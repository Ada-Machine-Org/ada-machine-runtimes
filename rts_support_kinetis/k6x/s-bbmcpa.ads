--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.MCU_Parameters: limits of the MK64FX512 (Teensy 3.5) and the
--  MK66FX1M0 (Teensy 3.6). Sources: their reference manuals and data sheets;
--  NXP's hal_nxp, commit 988839a, MK64F12.h and MK66F18.h.

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;

package System.BB.MCU_Parameters is
   pragma Pure;

   package Cfg renames Rts_Config.Cfg;
   use type Cfg.Device_Kind;

   Is_K64 : constant Boolean := Cfg.Device = Cfg.Mk64fx512;
   Is_K66 : constant Boolean := Cfg.Device = Cfg.Mk66fx1m0;
   pragma Compile_Time_Error
     (not (Is_K64 or else Is_K66), "no parameters for this device");

   Is_ARMv6m          : constant Boolean := False;
   Has_FPU            : constant Boolean := True;
   NVIC_Priority_Bits : constant := 4;

   Last_Interrupt  : constant := 99;
   --  That of the K66. The K64 ends at 85, but Ada.Interrupts.Names is the same
   --  for both. RTS_IRQ_COUNT in the family file is one more.
   Alarm_Interrupt : constant := 49;
   --  Of channel 1 of the PIT

   Max_CPU_MHz   : constant := (if Is_K64 then 120 else 180);
   Max_Run_MHz   : constant := 120;
   --  Above it the K66 needs the high-speed run mode
   Max_Bus_MHz   : constant := 60;
   Max_Flash_MHz : constant := (if Cfg.CPU_MHz > Max_Run_MHz then 28 else 25);

   --  The PLL of the K66 is another one: a faster input, and its output is
   --  halved

   Min_PLL_MHz  : constant := (if Is_K64 then 48 else 90);
   Max_PLL_MHz  : constant := (if Is_K64 then 120 else 180);
   First_VDIV   : constant := (if Is_K64 then 24 else 16);
   --  Factor for VDIV0 = 0
   PLL_Halved   : constant Boolean := Is_K66;
   High_Ref_MHz : constant := (if Is_K64 then 4 else 16);
   Low_Ref_MHz  : constant := (if Is_K64 then 2 else 8);
   --  Input of the PLL: 2 .. 4 MHz or 8 .. 16 MHz

   Is_KL          : constant Boolean := False;
   Has_FlexBus    : constant Boolean := True;
   Has_Code_Cache : constant Boolean := Is_K66;
end System.BB.MCU_Parameters;
