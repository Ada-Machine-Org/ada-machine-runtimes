--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.MCU_Parameters: limits of each STM32F4. Source: ST's
--  cmsis-device-f4, commit 8c79dcf (RCC_MAX_FREQUENCY*, RCC_PLLVCO_*,
--  FLASH_SCALE*_LATENCY*_FREQ, PWR_CR_*).

pragma Restrictions (No_Elaboration_Code);

with Rts_Config;

package System.BB.MCU_Parameters is
   pragma Pure;

   package Cfg renames Rts_Config.Cfg;
   use type Cfg.Device_Kind;

   Is_F401 : constant Boolean := Cfg.Device = Cfg.Stm32f401;
   Is_F411 : constant Boolean := Cfg.Device = Cfg.Stm32f411;
   Is_F446 : constant Boolean := Cfg.Device = Cfg.Stm32f446;
   Is_F40x : constant Boolean := Cfg.Device in Cfg.Stm32f405 | Cfg.Stm32f407;
   pragma Compile_Time_Error
     (not (Is_F401 or else Is_F411 or else Is_F446 or else Is_F40x),
      "no parameters for this device");

   Number_Of_Interrupts : constant := 96;
   --  The highest number, that of the F446, for all devices: so that
   --  Ada.Interrupts.Names can be the same. RTS_IRQ_COUNT in the family file
   --  is one more.

   Has_Overdrive : constant Boolean := Is_F446;

   Max_SYSCLK : constant :=
     (if Is_F401 then 84_000_000
      elsif Is_F411 then 100_000_000
      elsif Is_F446 then 180_000_000
      else 168_000_000);
   Max_APB1 : constant :=
     (if Is_F411 then 50_000_000
      elsif Is_F446 then 45_000_000
      else 42_000_000);
   Max_APB2 : constant := 2 * Max_APB1;

   Min_VCO : constant := (if Is_F401 then 192_000_000 else 100_000_000);
   Max_VCO : constant := 432_000_000;
end System.BB.MCU_Parameters;
