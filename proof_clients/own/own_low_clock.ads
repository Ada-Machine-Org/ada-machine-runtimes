--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Own_Low_Clock: an application of the light runtime of the nRF52 starts the
--  clock of 32.768 kHz itself.
--  Runtime: light_nrf52, or another of this chip.

package Own_Low_Clock
  with SPARK_Mode
is
   procedure Start (Exact : out Boolean)
     with Always_Terminates;
   --  Exact: from a crystal, whichever

end Own_Low_Clock;
