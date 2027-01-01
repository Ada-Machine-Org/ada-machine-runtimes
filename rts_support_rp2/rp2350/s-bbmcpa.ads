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

   --  Interrupt of alarm 3 of TIMER0

   Alarm_Interrupt : constant := 3;
end System.BB.MCU_Parameters;
