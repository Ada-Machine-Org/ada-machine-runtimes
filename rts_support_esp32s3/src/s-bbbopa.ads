--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Parameters for the ESP32-S3. Addresses and numbers:
--  components/soc/esp32s3/register/soc and include/soc of ESP-IDF, commit
--  30aaf64.

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;

package System.BB.Board_Parameters is
   pragma Pure;

   package Cfg renames Rts_Config.Cfg;

   CPU_MHz : constant := (if Cfg.CPU_MHz = 0 then 240 else Cfg.CPU_MHz);

   Main_Clock_Frequency : constant := CPU_MHz * 1_000_000;

   Timer_Hz : constant := 16_000_000;
   --  SYSTIMER counts the crystal, 40 MHz, divided by 2.5. So the time does
   --  not depend on the PLL.

   RTC_CNTL_OPTIONS0 : constant := 16#6000_8000#;

   Clock_Survives_Reset : constant Boolean := False;
   RTC_CNTL_CLK_CONF    : constant := 16#6000_8074#;
   --  Not needed here: a reset selects the crystal

   Interrupt_Sources : constant := 99;
   Interrupt_Map     : constant := 16#600C_2000#;
   Interrupt_Status  : constant := 16#600C_218C#;
   --  INTERRUPT_CORE0_PRO_INTR_STATUS_0_REG

   Timer_Source : constant := 57;
   --  ETS_SYSTIMER_TARGET0_INTR_SOURCE

   pragma Compile_Time_Error
     (CPU_MHz not in 80 | 160 | 240, "CPU_MHz must be 0, 80, 160 or 240");
   pragma Compile_Time_Error
     (Cfg.Flash_MB not in 1 | 2 | 4 | 8 | 16 | 32,
      "Flash_MB must be 1, 2, 4, 8, 16 or 32");
end System.BB.Board_Parameters;
