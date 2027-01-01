--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Clock set-up of the ESP32: PLL with 480 MHz for a processor clock of
--  240 MHz, with 320 MHz for 80 and 160 MHz. The bus gets 80 MHz in each case.
--
--  Values and order: components/hal/esp32/include/hal/clk_tree_ll.h and
--  components/esp_hw_support/port/esp32/rtc_clk.c of ESP-IDF, commit 30aaf64.
--  The chip has no bit that tells when the PLL is ready; ESP-IDF waits, too.

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.Esp_Clocks.Registers;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.Esp_Clocks
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.RTC_CNTL_OPTIONS0, Registers.RTC_CNTL_CLK_CONF,
            Registers.RTC_CNTL_REG, Registers.DPORT_CPU_PER_CONF,
            Registers.APB_CTRL_SYSCLK_CONF, Registers.EFUSE_BLK0_RDATA3,
            Registers.I2C_ANA_MST_ANA_CONFIG, ROM_Ticks_Per_Us))
is
   use Registers;
   use System.Clock_Status;

   subtype Reg is Unsigned_32;

   ROM_Ticks_Per_Us : Reg with Volatile_Full_Access, Import,
       Address => To_Address (16#3FFE_01E0#);
   --  g_ticks_per_us_pro in esp32.rom.ld, for ets_delay_us

   PLL_Power_Down : constant Reg :=
     RTC_CNTL_OPTIONS0_BB_I2C_FORCE_PD or RTC_CNTL_OPTIONS0_BBPLL_I2C_FORCE_PD
       or RTC_CNTL_OPTIONS0_BBPLL_FORCE_PD
       or RTC_CNTL_OPTIONS0_BIAS_I2C_FORCE_PD;

   CPU_160_MHz : constant Reg :=
     EFUSE_BLK0_RDATA3_RD_CHIP_CPU_FREQ_RATED
       or EFUSE_BLK0_RDATA3_RD_CHIP_CPU_FREQ_LOW;
   --  The chip is rated, and for no more than that

   --  Voltage of the digital part: RTC_CNTL_DBIAS_1V10 and _1V25 of
   --  components/soc/esp32/register/soc/rtc_cntl_reg.h
   Voltage_1V10 : constant := 4 * 2 ** RTC_CNTL_REG_DIG_DBIAS_WAK_Shift;
   Voltage_1V25 : constant := 7 * 2 ** RTC_CNTL_REG_DIG_DBIAS_WAK_Shift;

   BBPLL      : constant := 16#66#;
   BBPLL_Host : constant := 4;

   procedure ROM_Write (Block, Host, Register, Value : Unsigned_32)
     with Import, Convention => C, External_Name => "rom_i2c_writeReg",
          Global => (In_Out => I2C_ANA_MST_ANA_CONFIG), Always_Terminates;

   procedure Delay_Us (Microseconds : Unsigned_32)
     with Import, Convention => C, External_Name => "ets_delay_us",
          Global => (In_Out => ROM_Ticks_Per_Us), Always_Terminates;

   procedure Write_PLL (Register, Value : Unsigned_32)
     with Global => (In_Out => I2C_ANA_MST_ANA_CONFIG), Always_Terminates;

   procedure Start_PLL (MHz_480 : Boolean)
     with Global => (In_Out => I2C_ANA_MST_ANA_CONFIG), Always_Terminates;

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Result : Status;
   begin
      Setup (Result);
      System.Clock_Status.Current := Result;
   end Initialize;

   ---------------
   -- Start_PLL --
   ---------------

   procedure Start_PLL (MHz_480 : Boolean) is
      Crystal_40 : constant Boolean := Cfg.XTAL_MHz = 40;
   begin
      Write_PLL (0,  16#18#);   --  IR_CAL_DELAY
      Write_PLL (1,  16#20#);   --  IR_CAL_EXT_CAP
      Write_PLL (4,  16#9A#);   --  OC_ENB_FCAL
      Write_PLL (10, 16#00#);   --  OC_ENB_VCON
      Write_PLL (12, 16#00#);   --  BBADC_CAL_7_0

      if MHz_480 then
         Write_PLL (11, 16#C3#);   --  ENDIV5
         Write_PLL (9,  16#74#);   --  BBADC_DSMP
      else
         Write_PLL (11, 16#43#);
         Write_PLL (9,  16#84#);
      end if;

      if Crystal_40 then
         Write_PLL (2, 0);         --  OC_LREF, OC_DIV_10_8, OC_REF_DIV
         Write_PLL (3, (if MHz_480 then 28 else 32));     --  OC_DIV_7_0
         Write_PLL (5, 3 * 2 ** 6 or 6);                  --  OC_BW, OC_DCUR
      else
         Write_PLL (2, 2 ** 7 or 4 * 2 ** 4 or (Cfg.XTAL_MHz / 2 - 1));
         Write_PLL (3, (if MHz_480 then 144 else 224));
         Write_PLL (5, 2 ** 6);
      end if;
   end Start_PLL;

   -----------
   -- Setup --
   -----------

   procedure Setup (Result : out Status) is
      T       : Reg;
      MHz     : Unsigned_32 := CPU_MHz;
      Rating  : Reg;
   begin
      Result := PLL;
      Rating := EFUSE_BLK0_RDATA3;

      if MHz = 240
        and then (Rating and CPU_160_MHz) = CPU_160_MHz
      then
         MHz    := 160;
         Result := Reduced;
      end if;

      --  A reset by software or by a watchdog leaves the clock selection as it
      --  was: the processor may run from the PLL that is set up below. Back to
      --  the crystal first, as rtc_clk_cpu_freq_to_xtal of ESP-IDF.

      T := RTC_CNTL_CLK_CONF;
      if (T and RTC_CNTL_CLK_CONF_SOC_CLK_SEL) /= 0 then
         ROM_Ticks_Per_Us := Cfg.XTAL_MHz;
         T := APB_CTRL_SYSCLK_CONF;
         APB_CTRL_SYSCLK_CONF := T and not APB_CTRL_SYSCLK_CONF_PRE_DIV_CNT;
         T := RTC_CNTL_CLK_CONF;
         RTC_CNTL_CLK_CONF := T and not RTC_CNTL_CLK_CONF_SOC_CLK_SEL;
         Delay_Us (20);
         T := RTC_CNTL_OPTIONS0;
         RTC_CNTL_OPTIONS0 := T or PLL_Power_Down;
         Delay_Us (20);
      end if;

      --  Power and the bus to the PLL

      T := I2C_ANA_MST_ANA_CONFIG;
      I2C_ANA_MST_ANA_CONFIG := (T or I2C_ANA_MST_ANA_CONFIG_ANA_CONFIG)
        and not I2C_ANA_MST_ANA_CONFIG_BBPLL_PD;
      T := RTC_CNTL_OPTIONS0;
      RTC_CNTL_OPTIONS0 := T and not PLL_Power_Down;
      Delay_Us (20);   --  two cycles of the 150 kHz clock of the RTC

      --  240 MHz need more voltage

      T := RTC_CNTL_REG;
      RTC_CNTL_REG := (T and not RTC_CNTL_REG_DIG_DBIAS_WAK)
        or (if MHz = 240 then Voltage_1V25 else Voltage_1V10);
      Delay_Us (3);

      Start_PLL (MHz_480 => MHz = 240);
      Delay_Us (80);

      DPORT_CPU_PER_CONF := MHz / 80 - 1;
      T := RTC_CNTL_CLK_CONF;
      RTC_CNTL_CLK_CONF := (T and not RTC_CNTL_CLK_CONF_SOC_CLK_SEL)
        or RTC_CNTL_CLK_CONF_SOC_CLK_SEL_PLL;

      ROM_Ticks_Per_Us := MHz;
      Delay_Us (50);
   end Setup;

   ---------------
   -- Write_PLL --
   ---------------

   procedure Write_PLL (Register, Value : Unsigned_32) is
   begin
      ROM_Write (BBPLL, BBPLL_Host, Register, Value);
   end Write_PLL;

end System.Esp_Clocks;
