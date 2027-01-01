--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Own_Reset: an application restarts the chip.
--  Runtime: light_fu540 or light_esp32c3.

package Own_Reset
  with SPARK_Mode
is
   procedure Restart
     with Global => null, No_Return, Always_Terminates => False;

end Own_Reset;
