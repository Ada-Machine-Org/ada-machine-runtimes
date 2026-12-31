--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Xtensa_Levels for ESP32 and ESP32-S3

package System.Xtensa_Levels
  with SPARK_Mode, Pure, No_Elaboration_Code_All
is
   Highest_Level : constant := 3;
   --  Interrupts of level 1 to this one belong to Ada. Exception mode masks
   --  the same ones (XCHAL_EXCM_LEVEL). The levels above are for debuggers
   --  and the non-maskable interrupt.
end System.Xtensa_Levels;
