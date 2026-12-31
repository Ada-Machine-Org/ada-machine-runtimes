--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Parameters for the ESP32-S3. Numbers:
--  components/soc/esp32s3/include/soc of ESP-IDF, commit 30aaf64.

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

   Clock_Survives_Reset : constant Boolean := False;
   --  A reset selects the crystal

   Interrupt_Sources : constant := 99;

   Timer_Source : constant := 57;
   --  ETS_SYSTIMER_TARGET0_INTR_SOURCE

   pragma Compile_Time_Error
     (CPU_MHz not in 80 | 160 | 240, "CPU_MHz must be 0, 80, 160 or 240");
   pragma Compile_Time_Error
     (Cfg.Flash_MB not in 1 | 2 | 4 | 8 | 16 | 32,
      "Flash_MB must be 1, 2, 4, 8, 16 or 32");
end System.BB.Board_Parameters;
