--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Parameters: the settings of the PLL that give SYSCLK_MHz

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;
with System.BB.MCU_Parameters;

package System.BB.Board_Parameters is
   pragma Pure;

   package Cfg renames Rts_Config.Cfg;
   package MCU renames System.BB.MCU_Parameters;

   pragma Compile_Time_Error
     (Cfg.SYSCLK_MHz not in 12 .. MCU.Max_CPU,
      "SYSCLK_MHz must be 12 .. 120");

   CPU_Div  : constant := (MCU.Min_DPLL + Cfg.SYSCLK_MHz - 1) / Cfg.SYSCLK_MHz;
   DPLL_MHz : constant := Cfg.SYSCLK_MHz * CPU_Div;
   --  The PLL cannot run slower than Min_DPLL

   pragma Compile_Time_Error
     (DPLL_MHz not in MCU.Min_DPLL .. MCU.Max_DPLL, "error in the runtime");

   Main_Clock_Frequency : constant := Cfg.SYSCLK_MHz * 1_000_000;

   Reference_Hz : constant := (if Cfg.Crystal_32K then 32_768 else 1_000_000);
   Ratio_32     : constant := 32 * 1_000_000 * DPLL_MHz / Reference_Hz;
   --  The PLL multiplies its reference by Ratio_32 / 32. The fraction makes
   --  the clock at most 9 ppm too slow with the crystal.

end System.BB.Board_Parameters;
