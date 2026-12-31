--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Parameters for the ESP32. Addresses and numbers:
--  components/soc/esp32/register/soc and include/soc of ESP-IDF, commit
--  30aaf64.

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;

package System.BB.Board_Parameters is
   pragma Pure;

   package Cfg renames Rts_Config.Cfg;

   CPU_MHz : constant := (if Cfg.CPU_MHz = 0 then 240 else Cfg.CPU_MHz);

   Main_Clock_Frequency : constant := CPU_MHz * 1_000_000;
   --  A chip that is not rated for 240 MHz runs with 160 MHz instead; see
   --  System.Clock_Status

   APB_Hz : constant := 80_000_000;
   --  With each of these clocks of the processor

   Timer_Hz : constant := 2_000_000;
   --  LACT of timer group 0 counts the APB clock, divided

   RTC_CNTL_OPTIONS0 : constant := 16#3FF4_8000#;

   Clock_Survives_Reset : constant Boolean := True;
   RTC_CNTL_CLK_CONF    : constant := 16#3FF4_8070#;
   --  Selects the source of the processor's clock, bits 27 and 28

   Interrupt_Sources : constant := 69;
   Interrupt_Map     : constant := 16#3FF0_0104#;
   --  DPORT_PRO_MAC_INTR_MAP_REG
   Interrupt_Status  : constant := 16#3FF0_00EC#;
   --  DPORT_PRO_INTR_STATUS_0_REG

   Timer_Source : constant := 17;
   --  ETS_TG0_LACT_LEVEL_INTR_SOURCE

   pragma Compile_Time_Error
     (CPU_MHz not in 80 | 160 | 240, "CPU_MHz must be 0, 80, 160 or 240");
   pragma Compile_Time_Error
     (Cfg.XTAL_MHz not in 24 | 26 | 40, "XTAL_MHz must be 24, 26 or 40");
   pragma Compile_Time_Error
     (Cfg.Flash_MB not in 1 | 2 | 4 | 8 | 16,
      "Flash_MB must be 1, 2, 4, 8 or 16");
end System.BB.Board_Parameters;
