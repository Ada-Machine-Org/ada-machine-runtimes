--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.MCU_Parameters: limits of the MKL26Z64 on the Teensy LC.
--  Sources: KL26 Sub-Family Reference Manual (KL26P121M48SF4RM) and data
--  sheet; mbed-os 5.15.9, MKL26Z4.h.

pragma Restrictions (No_Elaboration_Code);

package System.BB.MCU_Parameters is
   pragma Pure;

   Is_ARMv6m          : constant Boolean := True;
   Has_FPU            : constant Boolean := False;
   NVIC_Priority_Bits : constant := 2;

   Last_Interrupt  : constant := 31;
   --  RTS_IRQ_COUNT in the family file is one more
   Alarm_Interrupt : constant := 22;
   --  Both channels of the PIT share it

   Max_CPU_MHz   : constant := 48;
   Max_Run_MHz   : constant := 48;
   Max_Bus_MHz   : constant := 24;
   Max_Flash_MHz : constant := 24;    --  has the clock of the bus

   Min_PLL_MHz  : constant := 48;
   Max_PLL_MHz  : constant := 100;
   First_VDIV   : constant := 24;     --  factor for VDIV0 = 0
   PLL_Halved   : constant Boolean := False;
   High_Ref_MHz : constant := 4;      --  input of the PLL: 2 .. 4 MHz
   Low_Ref_MHz  : constant := 2;

   Is_KL          : constant Boolean := True;
   --  The divider of the bus follows that of the processor
   Has_FlexBus    : constant Boolean := False;
   Has_Code_Cache : constant Boolean := False;
end System.BB.MCU_Parameters;
