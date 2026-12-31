--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.MCU_Parameters: the numbers of the SAMD21, data sheet DS40001882

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;

package System.BB.MCU_Parameters is
   pragma Pure;

   Multiplier : constant := 1_465;
   --  The DFLL makes this times the frequency of the 32.768 kHz crystal, the
   --  nearest to 48 MHz

   Clock_Frequency : constant :=
     (if Rts_Config.Crystal_32K then Multiplier * 32_768 else 48_000_000);

   Ticks_Per_Second : constant := Clock_Frequency;
   --  The alarm is SysTick

   Has_FPU            : constant Boolean := False;
   Is_ARMv6m          : constant Boolean := True;
   NVIC_Priority_Bits : constant := 2;

   Last_Interrupt : constant := 27;
   --  RTS_IRQ_COUNT in the family file is one more

end System.BB.MCU_Parameters;
