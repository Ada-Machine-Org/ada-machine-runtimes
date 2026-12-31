--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.SAMD21_Clocks: brings the processor to 48 MHz. Afterwards
--
--    generator 0    processor, from the DFLL
--    generator 1    32.768 kHz for the DFLL, if there is a crystal
--    OSC8M          8 MHz, on, for the application
--
--  and everything else of the clock controller is as after a reset, also if a
--  boot loader has used it. Without a crystal the DFLL runs free; an
--  application with USB can let it follow the host (DFLLCTRL.USBCRM).

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;
with System.Clock_Status;

package System.SAMD21_Clocks
  with SPARK_Mode,
       Abstract_State => (Hardware with External),
       Initializes    => Hardware
is
   pragma Preelaborate;
   use all type System.Clock_Status.Status;

   procedure Setup (Result : out System.Clock_Status.Status)
     with Global => (In_Out => Hardware), Always_Terminates,
          Post => Result /= Not_Run
            and then (if Result = No_Crystal
                      then Rts_Config.Crystal_32K);

   procedure Initialize
     with Export, Convention => C, External_Name => "__gnat_clock_init",
          Global => (In_Out => Hardware,
                     Output => System.Clock_Status.Current),
          Always_Terminates,
          Post => System.Clock_Status.Current /= Not_Run
            and then (if System.Clock_Status.Current = No_Crystal
                      then Rts_Config.Crystal_32K);

end System.SAMD21_Clocks;
