--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Parameters: the clock plan. All of it is static, and the
--  compiler refuses a plan that the chip cannot run.
--
--  The processor gets crystal / 2 * PLL_Div / CPU_Div. The timers of the
--  kernel (GPT) and the PIT count the crystal itself, so that times are right
--  whatever the processor runs at.

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;
with System.BB.MCU_Parameters;

package System.BB.Board_Parameters is
   pragma Pure;

   package Cfg renames Rts_Config.Cfg;
   package MCU renames System.BB.MCU_Parameters;

   MHz : constant := Cfg.CPU_MHz;

   Step_MHz    : constant := MCU.Crystal_Hz / 2_000_000;
   Min_PLL_Div : constant := 54;
   Max_PLL_Div : constant := 108;

   Min_MHz : constant := Min_PLL_Div * Step_MHz;
   Max_MHz : constant := Max_PLL_Div * Step_MHz;
   --  What the PLL can give, before CPU_Div

   CPU_Div : constant :=
     (if    MHz mod Step_MHz = 0 and then MHz in Min_MHz .. Max_MHz then 1
      elsif MHz * 2 mod Step_MHz = 0
        and then MHz * 2 in Min_MHz .. Max_MHz then 2
      elsif MHz * 3 mod Step_MHz = 0
        and then MHz * 3 in Min_MHz .. Max_MHz then 3
      elsif MHz * 4 mod Step_MHz = 0
        and then MHz * 4 in Min_MHz .. Max_MHz then 4
      elsif MHz * 5 mod Step_MHz = 0
        and then MHz * 5 in Min_MHz .. Max_MHz then 5
      elsif MHz * 6 mod Step_MHz = 0
        and then MHz * 6 in Min_MHz .. Max_MHz then 6
      elsif MHz * 7 mod Step_MHz = 0
        and then MHz * 7 in Min_MHz .. Max_MHz then 7
      elsif MHz * 8 mod Step_MHz = 0
        and then MHz * 8 in Min_MHz .. Max_MHz then 8
      else 0);
   pragma Compile_Time_Error
     (CPU_Div = 0,
      "no setting of the PLL gives CPU_MHz; 600, 528, 480, 450 and 396 work");

   PLL_Div : constant := MHz * CPU_Div / Step_MHz;

   Main_Clock_Frequency : constant := MHz * 1_000_000;
   pragma Compile_Time_Error
     (Main_Clock_Frequency > MCU.Max_CPU_Hz,
      "CPU_MHz is above the limit of this chip");

   IPG_Div : constant :=
     (Main_Clock_Frequency + MCU.Max_IPG_Hz - 1) / MCU.Max_IPG_Hz;
   IPG_Clock_Frequency : constant := Main_Clock_Frequency / IPG_Div;
   --  Of the peripherals and their registers
   pragma Compile_Time_Error
     (IPG_Div not in 1 .. 4, "no divider for the peripheral clock");

   Core_Voltage_Code : constant :=
     (if Main_Clock_Frequency > MCU.Max_CPU_Hz_At_1V15 then 18
      elsif Main_Clock_Frequency >= 460_000_000 then 15
      else 14);
   --  0.8 V + 25 mV for each: 1.25 V, 1.175 V or 1.15 V. The data sheet asks
   --  for 1.15 V up to 528 MHz. PJRC gives more from 460 MHz, because that was
   --  not enough for some chips.

   Timer_Clock_Frequency : constant := MCU.Crystal_Hz;
   --  Of GPT and PIT

   Temperature_Limit : constant := Cfg.Temperature_Limit;
   pragma Compile_Time_Error
     (Temperature_Limit not in 0 | 40 .. MCU.Max_Temperature,
      "Temperature_Limit must be 0 (not watched) or 40 .. 95");
end System.BB.Board_Parameters;
