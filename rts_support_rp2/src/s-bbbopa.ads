--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Parameters: the clock plan. All of it is static, and the
--  compiler refuses a plan that the chip cannot run.
--
--  Both PLLs multiply the crystal and then divide by two factors of 1 .. 7.
--  Of the possible plans the one with the highest VCO frequency is taken,
--  which has the least jitter.

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;
with System.BB.MCU_Parameters;

package System.BB.Board_Parameters is
   pragma Pure;

   package Cfg renames Rts_Config.Cfg;
   package MCU renames System.BB.MCU_Parameters;

   XOSC_MHz : constant := Cfg.XOSC_Hz / 1_000_000;

   MHz : constant :=
     (if Cfg.SYSCLK_MHz /= 0 then Cfg.SYSCLK_MHz else MCU.Default_MHz);
   USB_MHz : constant := 48;

   Main_Clock_Frequency : constant := MHz * 1_000_000;

   --  Limits of the VCO, from the register descriptions of PLL_SYS_CS

   Min_VCO_MHz : constant := 750;
   Max_VCO_MHz : constant := 1600;

   function Possible (Output, Divider : Integer) return Boolean is
     (Output * Divider in Min_VCO_MHz .. Max_VCO_MHz
      and then Output * Divider mod XOSC_MHz = 0
      and then Output * Divider / XOSC_MHz in 16 .. 320)
   with Static;
   --  Whether the crystal gives a VCO frequency of Output * Divider

   function Best_Divider (Output : Integer) return Integer is
     (if    Possible (Output, 49) then 49
      elsif Possible (Output, 42) then 42
      elsif Possible (Output, 36) then 36
      elsif Possible (Output, 35) then 35
      elsif Possible (Output, 30) then 30
      elsif Possible (Output, 28) then 28
      elsif Possible (Output, 25) then 25
      elsif Possible (Output, 24) then 24
      elsif Possible (Output, 21) then 21
      elsif Possible (Output, 20) then 20
      elsif Possible (Output, 18) then 18
      elsif Possible (Output, 16) then 16
      elsif Possible (Output, 15) then 15
      elsif Possible (Output, 14) then 14
      elsif Possible (Output, 12) then 12
      elsif Possible (Output, 10) then 10
      elsif Possible (Output, 9)  then 9
      elsif Possible (Output, 8)  then 8
      elsif Possible (Output, 7)  then 7
      elsif Possible (Output, 6)  then 6
      elsif Possible (Output, 5)  then 5
      elsif Possible (Output, 4)  then 4
      else 0)
   with Static;
   --  A product of two factors of 1 .. 7, or 0 if none works

   function First_Factor (Divider : Integer) return Integer is
     (if    Divider mod 7 = 0 and then Divider <= 49 then 7
      elsif Divider mod 6 = 0 and then Divider <= 42 then 6
      elsif Divider mod 5 = 0 and then Divider <= 35 then 5
      elsif Divider mod 4 = 0 and then Divider <= 28 then 4
      else 3)
   with Static;
   --  The larger factor, which has to come first

   Sys_Divider : constant Integer := Best_Divider (MHz);
   Sys_Feedback : constant Integer := MHz * Sys_Divider / XOSC_MHz;
   Sys_Post_1   : constant Integer := First_Factor (Sys_Divider);
   Sys_Post_2   : constant Integer := Sys_Divider / Sys_Post_1;

   USB_Divider  : constant Integer := Best_Divider (USB_MHz);
   USB_Feedback : constant Integer := USB_MHz * USB_Divider / XOSC_MHz;
   USB_Post_1   : constant Integer := First_Factor (USB_Divider);
   USB_Post_2   : constant Integer := USB_Divider / USB_Post_1;

   XOSC_Startup : constant :=
     (XOSC_MHz * 1000 + 128) / 256 * Cfg.XOSC_Startup_ms;
   --  In units of 256 periods of the crystal

   pragma Compile_Time_Error
     (Cfg.XOSC_Hz mod 1_000_000 /= 0
        or else Cfg.XOSC_Hz not in 5_000_000 .. 15_000_000,
      "XOSC_Hz must be a whole number of MHz, 5 .. 15");
   pragma Compile_Time_Error
     (MHz > MCU.Max_MHz, "SYSCLK_MHz is above the limit of this chip");
   pragma Compile_Time_Error
     (Sys_Divider = 0,
      "the PLL cannot make SYSCLK_MHz from the crystal");
   pragma Compile_Time_Error
     (USB_Divider = 0,
      "the PLL cannot make the 48 MHz of USB from this crystal");
   pragma Compile_Time_Error
     (Sys_Divider /= 0
        and then (Sys_Post_1 * Sys_Post_2 /= Sys_Divider
                  or else Sys_Post_1 not in 1 .. 7
                  or else Sys_Post_2 not in 1 .. Sys_Post_1),
      "wrong factors of the divider");
end System.BB.Board_Parameters;
