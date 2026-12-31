--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.MCU_Parameters for a test only: the MPS2 board with a Cortex-M7 with a double-precision FPU
--  as QEMU simulates it

pragma Restrictions (No_Elaboration_Code);

package System.BB.MCU_Parameters is
   pragma Pure;

   Clock_Frequency  : constant := 25_000_000;
   Ticks_Per_Second : constant := Clock_Frequency;
   --  The alarm is SysTick. SYSCLK_FRQ in QEMU's hw/arm/mps2.c

   Has_FPU            : constant Boolean := True;
   Is_ARMv6m          : constant Boolean := False;
   NVIC_Priority_Bits : constant := 4;
   Last_Interrupt     : constant := 31;
end System.BB.MCU_Parameters;
