--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.IMXRT_Clocks: voltage and clocks of the i.MX RT1062, as
--  System.BB.Board_Parameters says. The start-up code calls Initialize before
--  the main program.

pragma Restrictions (No_Elaboration_Code);

with System.Clock_Status;

package System.IMXRT_Clocks
  with SPARK_Mode,
       Abstract_State => (Hardware with External),
       Initializes    => Hardware
is
   pragma Preelaborate;
   use all type System.Clock_Status.Status;

   procedure Setup (Result : out System.Clock_Status.Status)
     with Global => (In_Out => Hardware), Always_Terminates,
          Post => Result /= Not_Run;

end System.IMXRT_Clocks;
