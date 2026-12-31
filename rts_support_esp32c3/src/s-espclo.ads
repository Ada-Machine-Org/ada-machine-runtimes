--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.ESP32C3_Clocks: sets the processor clock to CPU_MHz. The start-up
--  code calls it (flash_map.S). At that time a program in flash is not visible
--  yet, so the linker script puts this unit into RAM, and it may call no other
--  unit of Ada.

pragma Restrictions (No_Elaboration_Code);

with System.Clock_Status;

package System.ESP32C3_Clocks
  with SPARK_Mode,
       Abstract_State => (Hardware with External),
       Initializes    => Hardware
is
   pragma Preelaborate;
   use all type System.Clock_Status.Status;

   procedure Initialize
     with Export, Convention => C, External_Name => "__gnat_set_cpu_clock",
          Global => (In_Out => Hardware,
                     Output => System.Clock_Status.Current),
          Always_Terminates,
          Post => System.Clock_Status.Current /= Not_Run;

end System.ESP32C3_Clocks;
