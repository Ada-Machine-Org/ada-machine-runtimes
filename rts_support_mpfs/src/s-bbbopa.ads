--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Parameters for the U54 harts of PolarFire SoC and FU540.
--  Sources: Hart Software Services, commit 5e3f869 (mss_plic.h, mss_sysreg.h,
--  mss_clint.h); SiFive FU540-C000 manual, chapters 8 to 10.

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;

package System.BB.Board_Parameters is
   pragma Pure;

   package Cfg renames Rts_Config.Cfg;
   use type Cfg.Device_Kind;
   use type Cfg.Boot_Role_Kind;
   use type Cfg.Memory_Kind;

   Is_PolarFire : constant Boolean := Cfg.Device = Cfg.Polarfire_Soc;

   Owns_Chip : constant Boolean := Cfg.Boot_Role = Cfg.Primary;
   --  This program is the first to run and nobody else needs the chip

   CLINT_Base_Address : constant := 16#0200_0000#;
   PLIC_Base_Address  : constant := 16#0C00_0000#;

   PLIC_Nbr_Of_Harts   : constant := 5;
   PLIC_Hart_Id        : constant := Cfg.Hart;
   PLIC_Nbr_Of_Sources : constant := (if Is_PolarFire then 186 else 53);

   Clock_Frequency : constant := 1_000_000;
   --  Of mtime

   MHz_Of_Reference : constant := Cfg.Reference_Clock_Hz / Clock_Frequency;
   --  Divider that makes mtime count microseconds

   pragma Compile_Time_Error
     (Cfg.Reference_Clock_Hz mod Clock_Frequency /= 0,
      "Reference_Clock_Hz must be a whole number of MHz");
   pragma Compile_Time_Error
     (Is_PolarFire and then Owns_Chip
      and then Cfg.Memory in Cfg.Ddr | Cfg.Lim_Scratchpad
                           | Cfg.Envm_Scratchpad,
      "Memory: DDR and scratchpad exist only after a boot loader has set them "
      & "up; use Boot_Role = secondary");
   pragma Compile_Time_Error
     (not Is_PolarFire and then Cfg.Memory in Cfg.Envm | Cfg.Envm_Scratchpad,
      "Memory: the FU540 has no eNVM");
   pragma Compile_Time_Error
     (Rts_Config.Restart_On_Fault and then not Owns_Chip,
      "Restart_On_Fault: a program that a boot loader has started must not "
      & "reset the whole chip");
   pragma Compile_Time_Error
     (Rts_Config.Restart_On_Fault and then not Is_PolarFire,
      "Restart_On_Fault: the FU540 has no reset register");
end System.BB.Board_Parameters;
