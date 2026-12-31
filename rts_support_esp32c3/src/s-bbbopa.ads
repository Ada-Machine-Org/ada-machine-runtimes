--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Parameters for the ESP32-C3. Sources: ESP-IDF, commit
--  30aaf64, components/soc/esp32c3 and components/hal/esp32c3.

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;

package System.BB.Board_Parameters is
   pragma Pure;

   package Cfg renames Rts_Config.Cfg;

   Clock_Frequency : constant := 16_000_000;
   --  Of SYSTIMER, which counts the crystal and not the processor clock

   Interrupt_Sources : constant := 62;

   CPU_MHz : constant := Cfg.CPU_MHz;

   Crystal_MHz : constant := 40;
   --  All modules have this one

   pragma Compile_Time_Error
     (CPU_MHz /= 40 and then CPU_MHz /= 80 and then CPU_MHz /= 160,
      "CPU_MHz must be 40, 80 or 160");
end System.BB.Board_Parameters;
