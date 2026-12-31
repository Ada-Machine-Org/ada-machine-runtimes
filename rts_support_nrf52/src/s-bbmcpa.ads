--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.MCU_Parameters: the nRF52 devices with a floating point unit

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;

package System.BB.MCU_Parameters is
   pragma Pure;

   package Cfg renames Rts_Config.Cfg;
   use type Cfg.Device_Kind;

   Is_832 : constant Boolean := Cfg.Device = Cfg.Nrf52832;
   Is_833 : constant Boolean := Cfg.Device = Cfg.Nrf52833;
   Is_840 : constant Boolean := Cfg.Device = Cfg.Nrf52840;
   pragma Compile_Time_Error
     (not (Is_832 or else Is_833 or else Is_840),
      "no parameters for this device");

   Number_Of_Interrupts : constant := 47;
   --  The highest number, that of the nRF52840, for all devices: so that
   --  Ada.Interrupts.Names can be the same. RTS_IRQ_COUNT in the family file
   --  is one more.

   Reset_Pin : constant := (if Is_832 then 21 else 18);
   --  The pin of port 0 that can be the reset input

end System.BB.MCU_Parameters;
