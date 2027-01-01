--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  The order of the steps and the values for the PLL are those of ESP-IDF,
--  commit 30aaf64 (Apache-2.0): esp_hw_support/port/esp32c3/rtc_clk.c,
--  hal/esp32c3/include/hal/clk_tree_ll.h, soc/esp32c3/include/soc/regi2c_*.h.

with Interfaces; use Interfaces;
with System.BB.Board_Parameters;
with System.ESP32C3_Clocks.Registers;

package body System.ESP32C3_Clocks
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.RTC_CNTL_OPTIONS0, Registers.SYSTEM_CPU_PER_CONF,
            Registers.SYSTEM_SYSCLK_CONF, Registers.I2C_ANA_MST_ANA_CONF0,
            Registers.I2C_ANA_MST_ANA_CONFIG,
            Registers.EFUSE_RD_MAC_SPI_SYS_3,
            Registers.EFUSE_RD_MAC_SPI_SYS_5))
is
   use Registers;

   CPU_MHz : constant := System.BB.Board_Parameters.CPU_MHz;

   PLL_Power_Down : constant Unsigned_32 :=
     RTC_CNTL_OPTIONS0_BB_I2C_FORCE_PD or RTC_CNTL_OPTIONS0_BBPLL_I2C_FORCE_PD
     or RTC_CNTL_OPTIONS0_BBPLL_FORCE_PD;

   --  The SVD has no names for the values of these two fields

   Period   : constant Unsigned_32 := (if CPU_MHz = 160 then 1 else 0);
   --  CPUPERIOD_SEL: 160 or 80 MHz

   From_PLL : constant Unsigned_32 :=
     1 * 2 ** SYSTEM_SYSCLK_CONF_SOC_CLK_SEL_Shift;

   --  The registers of the analogue blocks are on a serial bus inside of the
   --  chip. The boot ROM has the routines for it; the linker script knows
   --  their addresses. In the contracts I2C_ANA_MST_ANA_CONF0 stands for the
   --  controller of the bus and for what is behind it.

   subtype Byte is Unsigned_8;
   subtype Bit_Number is Unsigned_8 range 0 .. 7;

   PLL    : constant Byte := 16#66#;                --  blocks
   ULP    : constant Byte := 16#61#;
   Supply : constant Byte := 16#6A#;

   procedure Write (Block, Host, Register, Data : Byte)
     with Import, Convention => C, External_Name => "rom_i2c_writeReg",
          Global => (In_Out => I2C_ANA_MST_ANA_CONF0), Always_Terminates;

   procedure Write_Field
     (Block, Host, Register : Byte;
      High, Low             : Bit_Number;
      Data                  : Byte)
     with Import, Convention => C, External_Name => "rom_i2c_writeReg_Mask",
          Global => (In_Out => I2C_ANA_MST_ANA_CONF0), Always_Terminates,
          Pre    => Low <= High;

   procedure Tell_ROM (MHz : Unsigned_32)
     with Import, Convention => C, External_Name => "ets_update_cpu_frequency",
          Global => (In_Out => I2C_ANA_MST_ANA_CONF0), Always_Terminates;
   --  The delay loops of the ROM count with this number

   procedure Correct_Old_Revisions
     with Global => (Input  => (EFUSE_RD_MAC_SPI_SYS_3,
                                EFUSE_RD_MAC_SPI_SYS_5),
                     In_Out => I2C_ANA_MST_ANA_CONF0),
          Always_Terminates;
   --  Supply voltages of chips before revision 0.3

   procedure Start_PLL
     with Global => (In_Out => (RTC_CNTL_OPTIONS0, SYSTEM_CPU_PER_CONF,
                                I2C_ANA_MST_ANA_CONF0,
                                I2C_ANA_MST_ANA_CONFIG)),
          Always_Terminates;
   --  480 MHz from the crystal of 40 MHz

   ---------------------------
   -- Correct_Old_Revisions --
   ---------------------------

   procedure Correct_Old_Revisions is
      Word_3 : constant Unsigned_32 := EFUSE_RD_MAC_SPI_SYS_3;
      Word_5 : constant Unsigned_32 := EFUSE_RD_MAC_SPI_SYS_5;
      Minor  : constant Unsigned_32 :=
        Shift_Right (Word_3 and EFUSE_RD_MAC_SPI_SYS_3_WAFER_VERSION_MINOR_LO,
                     EFUSE_RD_MAC_SPI_SYS_3_WAFER_VERSION_MINOR_LO_Shift)
        or (if (Word_5 and EFUSE_RD_MAC_SPI_SYS_5_WAFER_VERSION_MINOR_HI) = 0
            then 0 else 8);
      Major  : constant Unsigned_32 :=
        Shift_Right (Word_5 and EFUSE_RD_MAC_SPI_SYS_5_WAFER_VERSION_MAJOR,
                     EFUSE_RD_MAC_SPI_SYS_5_WAFER_VERSION_MAJOR_Shift);
   begin
      if Major = 0 and then Minor < 3 then
         Write_Field (ULP,    0, Register => 0, High => 4, Low => 4,
                      Data => 1);
         Write_Field (Supply, 0, Register => 1, High => 3, Low => 0,
                      Data => 12);
      end if;
   end Correct_Old_Revisions;

   ---------------
   -- Start_PLL --
   ---------------

   procedure Start_PLL is
      Value : Unsigned_32;
   begin
      Value := I2C_ANA_MST_ANA_CONFIG;
      I2C_ANA_MST_ANA_CONFIG := Value and not I2C_ANA_MST_ANA_CONFIG_BBPLL_PD;
      Value := RTC_CNTL_OPTIONS0;
      RTC_CNTL_OPTIONS0 := Value and not PLL_Power_Down;
      Value := SYSTEM_CPU_PER_CONF;
      SYSTEM_CPU_PER_CONF := Value or SYSTEM_CPU_PER_CONF_PLL_FREQ_SEL;

      --  Start of the calibration

      Value := I2C_ANA_MST_ANA_CONF0;
      I2C_ANA_MST_ANA_CONF0 :=
        Value and not I2C_ANA_MST_ANA_CONF0_BBPLL_STOP_FORCE_HIGH;
      Value := I2C_ANA_MST_ANA_CONF0;
      I2C_ANA_MST_ANA_CONF0 :=
        Value or I2C_ANA_MST_ANA_CONF0_BBPLL_STOP_FORCE_LOW;

      Write (PLL, 0, Register => 4, Data => 16#6B#);
      Write (PLL, 0, Register => 2, Data => 16#50#);
      Write (PLL, 0, Register => 3, Data => 8);
      Write_Field (PLL, 0, Register => 5, High => 2, Low => 0, Data => 0);
      Write_Field (PLL, 0, Register => 5, High => 6, Low => 4, Data => 0);
      Write (PLL, 0, Register => 6, Data => 16#93#);
      Write_Field (PLL, 0, Register => 9, High => 1, Low => 0, Data => 2);
      Write_Field (PLL, 0, Register => 6, High => 5, Low => 4, Data => 2);
      Write_Field (PLL, 0, Register => 6, High => 7, Low => 6, Data => 1);

      --  No register of this chip tells that the calibration is done, and
      --  ESP-IDF does not wait. This loop takes at least 100 us.

      for J in 1 .. 4_000 loop
         Value := I2C_ANA_MST_ANA_CONF0;
      end loop;
      pragma Unreferenced (Value);
   end Start_PLL;

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Wanted_Source : constant Unsigned_32 :=
        (if CPU_MHz = 40 then 0 else From_PLL);
      Clock  : Unsigned_32;
      Speed  : Unsigned_32;
   begin
      Correct_Old_Revisions;

      Clock := SYSTEM_SYSCLK_CONF;

      if CPU_MHz /= 40 then
         --  If the processor runs from the PLL already, it is set up

         if (Clock and SYSTEM_SYSCLK_CONF_SOC_CLK_SEL) /= From_PLL then
            Start_PLL;
         end if;

         Speed := SYSTEM_CPU_PER_CONF;
         SYSTEM_CPU_PER_CONF :=
           (Speed and not SYSTEM_CPU_PER_CONF_CPUPERIOD_SEL) or Period;
      end if;

      Clock := Clock and not SYSTEM_SYSCLK_CONF_PRE_DIV_CNT;
      SYSTEM_SYSCLK_CONF := Clock;
      Clock := (Clock and not SYSTEM_SYSCLK_CONF_SOC_CLK_SEL) or Wanted_Source;
      SYSTEM_SYSCLK_CONF := Clock;

      Tell_ROM (CPU_MHz);

      Clock := SYSTEM_SYSCLK_CONF;
      Speed := SYSTEM_CPU_PER_CONF;
      if (Clock and (SYSTEM_SYSCLK_CONF_SOC_CLK_SEL
                     or SYSTEM_SYSCLK_CONF_PRE_DIV_CNT)) = Wanted_Source
        and then (CPU_MHz = 40
                  or else (Speed and SYSTEM_CPU_PER_CONF_CPUPERIOD_SEL)
                          = Period)
      then
         System.Clock_Status.Current := System.Clock_Status.As_Configured;
      else
         System.Clock_Status.Current := System.Clock_Status.Failed;
      end if;
   end Initialize;

end System.ESP32C3_Clocks;
