--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with System.Chip_Reset;
with System.Machine_Reset;

package body Own_Reset
  with SPARK_Mode
is
   procedure Restart is
   begin
      System.Chip_Reset.Request;
      System.Machine_Reset.Stop;
   end Restart;

end Own_Reset;
