--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.MCU_Parameters: limits of the MK20DX256VLH7 on the Teensy 3.1 and
--  3.2. Sources: K20 Sub-Family Reference Manual (K20P64M72SF1RM) and data
--  sheet; mbed-os 5.15.9, MK20DX256.h.

pragma Restrictions (No_Elaboration_Code);

package System.BB.MCU_Parameters is
   pragma Pure;

   Is_ARMv6m          : constant Boolean := False;
   Has_FPU            : constant Boolean := False;
   NVIC_Priority_Bits : constant := 4;

   Last_Interrupt  : constant := 94;
   --  RTS_IRQ_COUNT in the family file is one more
   Alarm_Interrupt : constant := 69;
   --  Of channel 1 of the PIT

   Max_CPU_MHz   : constant := 72;
   Max_Run_MHz   : constant := 72;
   Max_Bus_MHz   : constant := 50;
   Max_Flash_MHz : constant := 25;

   Min_PLL_MHz  : constant := 48;
   Max_PLL_MHz  : constant := 100;
   First_VDIV   : constant := 24;    --  factor for VDIV0 = 0
   PLL_Halved   : constant Boolean := False;
   High_Ref_MHz : constant := 4;     --  input of the PLL: 2 .. 4 MHz
   Low_Ref_MHz  : constant := 2;

   Is_KL          : constant Boolean := False;
   Has_FlexBus    : constant Boolean := False;
   Has_Code_Cache : constant Boolean := False;
end System.BB.MCU_Parameters;
