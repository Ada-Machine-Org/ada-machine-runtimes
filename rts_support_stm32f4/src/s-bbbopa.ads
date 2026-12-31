--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Parameters: the clock plan. All of it is static, and the
--  compiler refuses a plan that the chip cannot run.
--
--  The PLL multiplies 1 MHz, taken from the crystal or, if that does not
--  start, from the internal oscillator. So both give the same clock, only the
--  accuracy differs, and Clock_Frequency is true in both cases.

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;
with System.BB.MCU_Parameters;

package System.BB.Board_Parameters is
   pragma Pure;

   package Cfg renames Rts_Config.Cfg;
   package MCU renames System.BB.MCU_Parameters;

   HSI_Hz    : constant := 16_000_000;
   VCO_In_Hz : constant := 1_000_000;

   MHz : constant :=
     (if Cfg.SYSCLK_MHz /= 0 then Cfg.SYSCLK_MHz
      elsif MCU.Is_F401 then 84
      elsif MCU.Is_F411 then 96
      else 168);
   --  Without a choice of the user: the fastest clock with which the PLL also
   --  gives the 48 MHz of USB.

   PLL_P : constant :=
     (if MHz * 8 <= 432 then 8
      elsif MHz * 6 <= 432 then 6
      elsif MHz * 4 <= 432 then 4
      else 2);
   PLL_N : constant := MHz * PLL_P;
   --  The highest frequency of the VCO that is allowed: least jitter

   PLL_Q : constant := (PLL_N + 47) / 48;
   --  Exactly 48 MHz if PLL_N is a multiple of 48, else as near below

   PLL_M_HSE : constant := Integer'Max (Cfg.HSE_Hz / VCO_In_Hz, 2);
   PLL_M_HSI : constant := HSI_Hz / VCO_In_Hz;
   Use_HSE   : constant Boolean := Cfg.HSE_Hz /= 0;

   VCO_Hz    : constant := VCO_In_Hz * PLL_N;
   SYSCLK_Hz : constant := VCO_Hz / PLL_P;

   Main_Clock_Frequency : constant := SYSCLK_Hz;
   --  Also that of the AHB: its prescaler is 1

   APB1_Div : constant :=
     (if SYSCLK_Hz <= MCU.Max_APB1 then 1
      elsif SYSCLK_Hz <= 2 * MCU.Max_APB1 then 2 else 4);
   APB2_Div : constant := (if SYSCLK_Hz <= MCU.Max_APB2 then 1 else 2);

   Flash_Wait_States : constant :=
     (if    SYSCLK_Hz <=  30_000_000 then 0
      elsif SYSCLK_Hz <= (if MCU.Is_F411 then 64_000_000 else 60_000_000)
                                     then 1
      elsif SYSCLK_Hz <=  90_000_000 then 2
      elsif SYSCLK_Hz <= 120_000_000 then 3
      elsif SYSCLK_Hz <= 150_000_000 then 4
      else 5);
   --  At 2.7 to 3.6 V

   VOS : constant :=        --  regulator voltage scale, PWR_CR [15:14]
     (if MCU.Is_F401 then (if SYSCLK_Hz <= 60_000_000 then 1 else 2)
      elsif MCU.Is_F411 then
        (if SYSCLK_Hz <= 64_000_000 then 1
         elsif SYSCLK_Hz <= 84_000_000 then 2 else 3)
      elsif MCU.Is_F446 then
        (if SYSCLK_Hz <= 120_000_000 then 1
         elsif SYSCLK_Hz <= 144_000_000 then 2 else 3)
      else (if SYSCLK_Hz <= 144_000_000 then 0 else 1));

   Overdrive : constant Boolean :=
     MCU.Has_Overdrive and then SYSCLK_Hz > 168_000_000;

   pragma Compile_Time_Error
     (Cfg.HSE_Hz mod VCO_In_Hz /= 0, "HSE_Hz must be a whole number of MHz");
   pragma Compile_Time_Error
     (Cfg.HSE_Hz not in 0 | 4_000_000 .. 26_000_000,
      "HSE_Hz must be 0 (no crystal) or 4 .. 26 MHz");
   pragma Compile_Time_Error
     (SYSCLK_Hz > MCU.Max_SYSCLK,
      "SYSCLK_MHz is above the limit of this device");
   pragma Compile_Time_Error
     (VCO_Hz not in MCU.Min_VCO .. MCU.Max_VCO,
      "SYSCLK_MHz is too low for the PLL of this device");
end System.BB.Board_Parameters;
