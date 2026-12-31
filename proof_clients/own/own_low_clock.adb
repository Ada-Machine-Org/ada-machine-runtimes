--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with System.NRF52_Low_Clock; use System.NRF52_Low_Clock;

package body Own_Low_Clock
  with SPARK_Mode
is
   procedure Start (Exact : out Boolean) is
   begin
      System.NRF52_Low_Clock.Start (Synthesized);
      pragma Assert (Current /= Crystal);
      pragma Assert (Current in Synthesized | RC | Stopped);

      System.NRF52_Low_Clock.Start (RC);
      pragma Assert (Current in RC | Stopped);

      System.NRF52_Low_Clock.Start (Crystal);
      Exact := Current in Crystal | Synthesized;
      pragma Assert (if not Exact then Current in RC | Stopped);
   end Start;

end Own_Low_Clock;
