--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.MCU_Parameters for a test only: the micro:bit (nRF51822, Cortex-M0)
--  as QEMU simulates it

pragma Restrictions (No_Elaboration_Code);

package System.BB.MCU_Parameters is
   pragma Pure;

   Clock_Frequency  : constant := 16_000_000;
   Ticks_Per_Second : constant := Clock_Frequency;
   --  The alarm is SysTick

   Has_FPU            : constant Boolean := False;
   Is_ARMv6m          : constant Boolean := True;
   NVIC_Priority_Bits : constant := 2;
   Last_Interrupt     : constant := 31;
end System.BB.MCU_Parameters;
