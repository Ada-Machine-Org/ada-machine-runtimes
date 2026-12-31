--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Clock set-up of the ESP32-S3: the PLL makes 480 MHz from the crystal, which
--  always has 40 MHz; the processor gets 80, 160 or 240 MHz and the bus
--  80 MHz.
--
--  Values and order: rtc_init.c and rtc_clk.c in
--  components/esp_hw_support/port/esp32s3, clk_tree_ll.h and regi2c_ctrl_ll.h
--  in components/hal/esp32s3/include/hal of ESP-IDF, commit 30aaf64.

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.Esp_Clocks.Registers;
with System.Esp_Voltage;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.Esp_Clocks
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.RTC_CNTL_OPTIONS0, Registers.RTC_CNTL_DATE,
            Registers.SYSTEM_CPU_PER_CONF, Registers.SYSTEM_SYSCLK_CONF,
            Registers.I2C_ANA_MST_ANA_CONF0, Registers.I2C_ANA_MST_ANA_CONFIG,
            Registers.EFUSE_RD_MAC_SPI_SYS_3, Registers.EFUSE_RD_MAC_SPI_SYS_4,
            Registers.EFUSE_RD_MAC_SPI_SYS_5,
            Registers.EFUSE_RD_SYS_PART1_DATA4, ROM_Memory))
is
   use Registers;
   use System.Clock_Status;

   subtype Reg is Unsigned_32;

   ROM_Memory : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#3FCE_FFFC#);
   --  The variables of the ROM, one for all

   PLL_Power_Down : constant Reg :=
     RTC_CNTL_OPTIONS0_BB_I2C_FORCE_PD or RTC_CNTL_OPTIONS0_BBPLL_I2C_FORCE_PD
       or RTC_CNTL_OPTIONS0_BBPLL_FORCE_PD;

   Slaves_Default : constant := 7;
   --  For SLAVE_PD: parts of the regulator that are off

   Clock_Field : constant Reg :=
     SYSTEM_SYSCLK_CONF_SOC_CLK_SEL or SYSTEM_SYSCLK_CONF_PRE_DIV_CNT;
   From_PLL    : constant := 1 * 2 ** SYSTEM_SYSCLK_CONF_SOC_CLK_SEL_Shift;

   Host      : constant := 1;
   BBPLL     : constant := 16#66#;
   Regulator : constant := 16#6D#;

   procedure ROM_Write (Block, Host, Register, Value : Unsigned_32)
     with Import, Convention => C, External_Name => "rom_i2c_writeReg",
          Global => (In_Out => I2C_ANA_MST_ANA_CONFIG), Always_Terminates;

   procedure ROM_Write_Mask
     (Block, Host, Register, Last_Bit, First_Bit, Value : Unsigned_32)
     with Import, Convention => C, External_Name => "rom_i2c_writeReg_Mask",
          Global => (In_Out => I2C_ANA_MST_ANA_CONFIG), Always_Terminates;

   procedure Delay_Us (Microseconds : Unsigned_32)
     with Import, Convention => C, External_Name => "ets_delay_us",
          Global => (In_Out => ROM_Memory), Always_Terminates;

   procedure Set_Ticks_Per_Us (Ticks : Unsigned_32)
     with Import, Convention => C, External_Name => "ets_update_cpu_frequency",
          Global => (In_Out => ROM_Memory), Always_Terminates;
   --  For Delay_Us

   procedure Set_Voltage
     with Global => (Input  => (EFUSE_RD_MAC_SPI_SYS_3, EFUSE_RD_MAC_SPI_SYS_4,
                                EFUSE_RD_MAC_SPI_SYS_5,
                                EFUSE_RD_SYS_PART1_DATA4),
                     In_Out => (I2C_ANA_MST_ANA_CONFIG, ROM_Memory)),
          Always_Terminates;

   procedure Start_PLL (OK : out Boolean)
     with Global => (In_Out => (I2C_ANA_MST_ANA_CONFIG, I2C_ANA_MST_ANA_CONF0,
                                ROM_Memory)),
          Always_Terminates;

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Result : Status;
   begin
      Setup (Result);
      System.Clock_Status.Current := Result;
   end Initialize;

   -----------------
   -- Set_Voltage --
   -----------------

   procedure Set_Voltage is
      use System.Esp_Voltage;
      F : Fuses;
      V : Settings;
   begin
      F.SPI_SYS_3 := EFUSE_RD_MAC_SPI_SYS_3;
      F.SPI_SYS_4 := EFUSE_RD_MAC_SPI_SYS_4;
      F.SPI_SYS_5 := EFUSE_RD_MAC_SPI_SYS_5;
      F.SYS_1_4   := EFUSE_RD_SYS_PART1_DATA4;
      V := For_Clock (F, CPU_MHz);

      ROM_Write_Mask (Regulator, Host, 13, 2, 2, 0);   --  XPD_RTC_REG
      ROM_Write_Mask (Regulator, Host, 13, 3, 3, 0);   --  XPD_DIG_REG
      ROM_Write_Mask                                   --  EXT_RTC_DREG
        (Regulator, Host, 4, 4, 0, Unsigned_32 (V.RTC));
      ROM_Write_Mask                                   --  EXT_DIG_DREG
        (Regulator, Host, 6, 4, 0, Unsigned_32 (V.Digital));
      Delay_Us (40);
   end Set_Voltage;

   ---------------
   -- Start_PLL --
   ---------------

   procedure Start_PLL (OK : out Boolean) is
      T : Reg;
   begin
      T := I2C_ANA_MST_ANA_CONF0;
      T := (T and not I2C_ANA_MST_ANA_CONF0_BBPLL_STOP_FORCE_HIGH)
        or I2C_ANA_MST_ANA_CONF0_BBPLL_STOP_FORCE_LOW;
      I2C_ANA_MST_ANA_CONF0 := T;

      ROM_Write (BBPLL, Host, 4, 16#6B#);              --  MODE_HF
      ROM_Write (BBPLL, Host, 2, 5 * 2 ** 4);          --  OC_REF_DIV
      ROM_Write (BBPLL, Host, 3, 8);                   --  OC_DIV_7_0
      ROM_Write_Mask (BBPLL, Host, 5, 2, 0, 0);        --  OC_DR1
      ROM_Write_Mask (BBPLL, Host, 5, 6, 4, 0);        --  OC_DR3
      ROM_Write
        (BBPLL, Host, 6, 2 ** 6 or 3 * 2 ** 4 or 3);   --  OC_DCUR
      ROM_Write_Mask (BBPLL, Host, 9, 1, 0, 3);        --  OC_VCO_DBIAS

      OK := False;

      for Try in 1 .. 10_000 loop
         Delay_Us (1);
         T := I2C_ANA_MST_ANA_CONF0;

         if (T and I2C_ANA_MST_ANA_CONF0_BBPLL_CAL_DONE) /= 0 then
            OK := True;
            exit;
         end if;
      end loop;

      Delay_Us (10);
      T := I2C_ANA_MST_ANA_CONF0;
      I2C_ANA_MST_ANA_CONF0 :=
        (T and not I2C_ANA_MST_ANA_CONF0_BBPLL_STOP_FORCE_LOW)
          or I2C_ANA_MST_ANA_CONF0_BBPLL_STOP_FORCE_HIGH;
   end Start_PLL;

   -----------
   -- Setup --
   -----------

   procedure Setup (Result : out Status) is
      T  : Reg;
      OK : Boolean;
   begin
      --  Power and the bus to the PLL

      T := I2C_ANA_MST_ANA_CONFIG;
      I2C_ANA_MST_ANA_CONFIG := (T or I2C_ANA_MST_ANA_CONFIG_ANA_CONFIG)
        and not I2C_ANA_MST_ANA_CONFIG_BBPLL_PD;
      T := RTC_CNTL_OPTIONS0;
      RTC_CNTL_OPTIONS0 := T and not PLL_Power_Down;

      --  PLL_FREQ_SEL must not change while the processor uses the PLL. It
      --  does not: the ROM starts the program with the crystal.

      T := SYSTEM_CPU_PER_CONF;
      SYSTEM_CPU_PER_CONF := T or SYSTEM_CPU_PER_CONF_PLL_FREQ_SEL;
      --  480 MHz
      Start_PLL (OK);

      if not OK then
         Result := Failed;
         return;
      end if;

      Set_Voltage;
      T := RTC_CNTL_DATE;
      RTC_CNTL_DATE := (T and not RTC_CNTL_DATE_SLAVE_PD)
        or Shift_Right (Unsigned_32'(Slaves_Default), CPU_MHz / 80)
             * 2 ** RTC_CNTL_DATE_SLAVE_PD_Shift;

      T := SYSTEM_CPU_PER_CONF;
      SYSTEM_CPU_PER_CONF := (T and not SYSTEM_CPU_PER_CONF_CPUPERIOD_SEL)
        or (CPU_MHz / 80 - 1);
      T := SYSTEM_SYSCLK_CONF;
      SYSTEM_SYSCLK_CONF := (T and not Clock_Field) or From_PLL;

      Set_Ticks_Per_Us (CPU_MHz);
      Result := PLL;
   end Setup;

end System.Esp_Clocks;
