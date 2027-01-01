--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.MPFS_Clock: makes mtime count. The start-up code calls it before
--  the main program. The other clocks stay as they are.

pragma Restrictions (No_Elaboration_Code);

package System.MPFS_Clock
  with SPARK_Mode,
       Abstract_State => (Hardware with External),
       Initializes    => Hardware
is
   pragma Preelaborate;

   procedure Initialize
     with Export, Convention => C, External_Name => "__gnat_clock_init",
          Global => (In_Out => Hardware),
          Always_Terminates;
   --  Changes nothing on the FU540 and for a program that a boot loader starts

end System.MPFS_Clock;
