--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.MCU_Parameters: limits of the i.MX RT1062 and of the Teensy 4
--  boards. Sources: NXP's hal_nxp, commit 988839a (MIMXRT1062 headers), and
--  the i.MX RT1060 data sheet for consumer products.

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;

package System.BB.MCU_Parameters is
   pragma Pure;

   package Cfg renames Rts_Config.Cfg;
   use type Cfg.Device_Kind;

   Is_Teensy_40 : constant Boolean := Cfg.Device = Cfg.Teensy40;
   Is_Teensy_41 : constant Boolean := Cfg.Device = Cfg.Teensy41;
   Is_MicroMod  : constant Boolean := Cfg.Device = Cfg.Teensy_Micromod;
   pragma Compile_Time_Error
     (not (Is_Teensy_40 or else Is_Teensy_41 or else Is_MicroMod),
      "no parameters for this device");

   Number_Of_Interrupts : constant := 157;
   --  The highest number. RTS_IRQ_COUNT in the family file is one more.

   Flash_MB : constant :=
     (if Is_Teensy_40 then 2 elsif Is_Teensy_41 then 8 else 16);

   FlexRAM_KB : constant := 512;
   ITCM_KB    : constant := Cfg.ITCM_KB;
   DTCM_KB    : constant := FlexRAM_KB - ITCM_KB;
   pragma Compile_Time_Error
     (ITCM_KB mod 32 /= 0, "ITCM_KB must be a multiple of 32");

   Crystal_Hz : constant := 24_000_000;

   Max_CPU_Hz         : constant := 600_000_000;
   Max_CPU_Hz_At_1V15 : constant := 528_000_000;
   Max_IPG_Hz         : constant := 150_000_000;

   Max_Temperature : constant := 95;
   --  Of the junction, in degrees Celsius
end System.BB.MCU_Parameters;
