--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.MCU_Parameters for a test only: the MPS2 board with the image AN505 (Cortex-M33)
--  as QEMU simulates it

pragma Restrictions (No_Elaboration_Code);

package System.BB.MCU_Parameters is
   pragma Pure;

   Clock_Frequency  : constant := 20_000_000;
   Ticks_Per_Second : constant := Clock_Frequency;
   --  The alarm is SysTick

   Has_FPU            : constant Boolean := True;
   Is_ARMv6m          : constant Boolean := False;
   NVIC_Priority_Bits : constant := 3;
   Last_Interrupt     : constant := 91;
end System.BB.MCU_Parameters;
