--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Parameters: the clock plan. All of it is static, and the
--  compiler refuses a plan that the chip cannot run.
--
--  All Teensy boards have a crystal of 16 MHz. The PLL makes PLL_MHz of it,
--  and each clock is PLL_MHz with a divider of its own.

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;
with System.BB.MCU_Parameters;

package System.BB.Board_Parameters is
   pragma Pure;

   package MCU renames System.BB.MCU_Parameters;

   MHz : constant := Rts_Config.Cfg.CPU_MHz;
   pragma Compile_Time_Error
     (MHz > MCU.Max_CPU_MHz, "CPU_MHz is above the limit of this chip");

   Crystal_MHz : constant := 16;

   --  The PLL runs as fast as it can, so that other units can use it too

   CPU_Div : constant := Integer'Min (16, MCU.Max_PLL_MHz / MHz);
   PLL_MHz : constant := MHz * CPU_Div;
   VCO_MHz : constant := PLL_MHz * (if MCU.PLL_Halved then 2 else 1);

   Last_VDIV : constant := MCU.First_VDIV + 31;

   Ref_MHz : constant :=
     (if VCO_MHz mod MCU.High_Ref_MHz = 0
        and then VCO_MHz / MCU.High_Ref_MHz in MCU.First_VDIV .. Last_VDIV
      then MCU.High_Ref_MHz
      elsif VCO_MHz mod MCU.Low_Ref_MHz = 0
        and then VCO_MHz / MCU.Low_Ref_MHz in MCU.First_VDIV .. Last_VDIV
      then MCU.Low_Ref_MHz
      else 0);
   pragma Compile_Time_Error
     (Ref_MHz = 0 or else PLL_MHz < MCU.Min_PLL_MHz,
      "no setting of the PLL gives CPU_MHz; try a multiple of 12");

   PRDIV : constant :=
     Crystal_MHz / Integer'Max (1, Ref_MHz);
   VDIV  : constant :=
     Integer'Max (MCU.First_VDIV, VCO_MHz / Integer'Max (1, Ref_MHz));

   --  Whole dividers of the clock of the processor

   Bus_Ratio   : constant := (MHz + MCU.Max_Bus_MHz - 1) / MCU.Max_Bus_MHz;
   Flash_Ratio : constant :=
     (MHz + MCU.Max_Flash_MHz - 1) / MCU.Max_Flash_MHz;
   pragma Compile_Time_Error
     (CPU_Div * Flash_Ratio > 16 or else Flash_Ratio > 8,
      "no divider for the flash; CPU_MHz is too low");

   High_Speed : constant Boolean := MHz > MCU.Max_Run_MHz;

   Main_Clock_Frequency  : constant := MHz * 1_000_000;
   Bus_Clock_Frequency   : constant := Main_Clock_Frequency / Bus_Ratio;
   Timer_Clock_Frequency : constant := Bus_Clock_Frequency;
   --  Of the PIT. Main_Clock_Frequency / Bus_Ratio is a whole number, see
   --  below.
   pragma Compile_Time_Error
     (Main_Clock_Frequency mod Bus_Ratio /= 0,
      "the clock of the buses would not be a whole number");
end System.BB.Board_Parameters;
