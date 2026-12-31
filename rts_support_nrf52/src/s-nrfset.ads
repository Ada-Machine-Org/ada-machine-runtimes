--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.NRF52_Setup: what an nRF52 needs before the main program. These are
--  the steps of SystemInit in Nordic's MDK 8 (BSD-3-Clause, only the addresses
--  and values are from there), and the settings of the crate.

pragma Restrictions (No_Elaboration_Code);

package System.NRF52_Setup
  with SPARK_Mode,
       Abstract_State => (Hardware with External),
       Initializes    => Hardware
is
   pragma Preelaborate;

   procedure Initialize
     with Export, Convention => C, External_Name => "__gnat_clock_init",
          Global => (In_Out => Hardware);
   --  Restarts the chip once if a pin has to get another function, because
   --  the chip reads that setting only at a reset.

end System.NRF52_Setup;
