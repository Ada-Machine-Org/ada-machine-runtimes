--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  The order of the steps and the values for the PLL are those of ESP-IDF,
--  commit 30aaf64 (Apache-2.0): esp_hw_support/port/esp32c3/rtc_clk.c,
--  hal/esp32c3/include/hal/clk_tree_ll.h, soc/esp32c3/include/soc/regi2c_*.h.

with Interfaces;              use Interfaces;
with System.BB.Board_Parameters;
with System.Storage_Elements; use System.Storage_Elements;

package body System.ESP32C3_Clocks
  with SPARK_Mode,
       Refined_State => (Hardware => (RTC_OPTIONS0, CPU_PER_CONF, SYSCLK_CONF,
                                      ANA_CONF0, ANA_CONFIG,
                                      EFUSE_SYS_3, EFUSE_SYS_5))
is
   CPU_MHz : constant := System.BB.Board_Parameters.CPU_MHz;

   RTC_OPTIONS0 : Unsigned_32
     with Volatile, Import, Address => To_Address (16#6000_8000#);
   CPU_PER_CONF : Unsigned_32
     with Volatile, Import, Address => To_Address (16#600C_0008#);
   SYSCLK_CONF  : Unsigned_32
     with Volatile, Import, Address => To_Address (16#600C_0058#);
   ANA_CONF0    : Unsigned_32
     with Volatile, Import, Address => To_Address (16#6000_E040#);
   ANA_CONFIG   : Unsigned_32
     with Volatile, Import, Address => To_Address (16#6000_E044#);
   EFUSE_SYS_3  : Unsigned_32
     with Volatile, Import, Address => To_Address (16#6000_8850#);
   EFUSE_SYS_5  : Unsigned_32
     with Volatile, Import, Address => To_Address (16#6000_8858#);

   --  Fields

   PLL_Power_Down : constant Unsigned_32 := 2 ** 6 or 2 ** 8 or 2 ** 10;
   --  RTC_OPTIONS0: PLL, its bus, its supply

   Period_Mask : constant Unsigned_32 := 2#11#;     --  CPU_PER_CONF
   Period      : constant Unsigned_32 := (if CPU_MHz = 160 then 1 else 0);
   PLL_Is_480  : constant Unsigned_32 := 2 ** 2;

   Source_Mask : constant Unsigned_32 := 2#11# * 2 ** 10;     --  SYSCLK_CONF
   From_PLL    : constant Unsigned_32 := 1 * 2 ** 10;
   Divider     : constant Unsigned_32 := 16#3FF#;

   Stop_High   : constant Unsigned_32 := 2 ** 2;    --  ANA_CONF0
   Stop_Low    : constant Unsigned_32 := 2 ** 3;

   PLL_Bus_Off : constant Unsigned_32 := 2 ** 17;   --  ANA_CONFIG

   --  The registers of the analogue blocks are on a serial bus inside of the
   --  chip. The boot ROM has the routines for it; the linker script knows
   --  their addresses. In the contracts ANA_CONF0 stands for the controller of
   --  the bus and for what is behind it.

   subtype Byte is Unsigned_8;
   subtype Bit_Number is Unsigned_8 range 0 .. 7;

   PLL    : constant Byte := 16#66#;                --  blocks
   ULP    : constant Byte := 16#61#;
   Supply : constant Byte := 16#6A#;

   procedure Write (Block, Host, Register, Data : Byte)
     with Import, Convention => C, External_Name => "rom_i2c_writeReg",
          Global => (In_Out => ANA_CONF0), Always_Terminates;

   procedure Write_Field
     (Block, Host, Register : Byte;
      High, Low             : Bit_Number;
      Data                  : Byte)
     with Import, Convention => C, External_Name => "rom_i2c_writeReg_Mask",
          Global => (In_Out => ANA_CONF0), Always_Terminates,
          Pre    => Low <= High;

   procedure Tell_ROM (MHz : Unsigned_32)
     with Import, Convention => C, External_Name => "ets_update_cpu_frequency",
          Global => (In_Out => ANA_CONF0), Always_Terminates;
   --  The delay loops of the ROM count with this number

   procedure Correct_Old_Revisions
     with Global => (Input  => (EFUSE_SYS_3, EFUSE_SYS_5),
                     In_Out => ANA_CONF0),
          Always_Terminates;
   --  Supply voltages of chips before revision 0.3

   procedure Start_PLL
     with Global => (In_Out => (RTC_OPTIONS0, CPU_PER_CONF, ANA_CONF0,
                                ANA_CONFIG)),
          Always_Terminates;
   --  480 MHz from the crystal of 40 MHz

   ---------------------------
   -- Correct_Old_Revisions --
   ---------------------------

   procedure Correct_Old_Revisions is
      Word_3 : constant Unsigned_32 := EFUSE_SYS_3;
      Word_5 : constant Unsigned_32 := EFUSE_SYS_5;
      Minor  : constant Unsigned_32 :=
        (Shift_Right (Word_3, 18) and 7)
        or Shift_Left (Shift_Right (Word_5, 23) and 1, 3);
      Major  : constant Unsigned_32 := Shift_Right (Word_5, 24) and 3;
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
      Value := ANA_CONFIG;
      ANA_CONFIG := Value and not PLL_Bus_Off;
      Value := RTC_OPTIONS0;
      RTC_OPTIONS0 := Value and not PLL_Power_Down;
      Value := CPU_PER_CONF;
      CPU_PER_CONF := Value or PLL_Is_480;

      --  Start of the calibration

      Value := ANA_CONF0;
      ANA_CONF0 := Value and not Stop_High;
      Value := ANA_CONF0;
      ANA_CONF0 := Value or Stop_Low;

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
         Value := ANA_CONF0;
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

      Clock := SYSCLK_CONF;

      if CPU_MHz /= 40 then
         --  If the processor runs from the PLL already, it is set up

         if (Clock and Source_Mask) /= From_PLL then
            Start_PLL;
         end if;

         Speed := CPU_PER_CONF;
         CPU_PER_CONF := (Speed and not Period_Mask) or Period;
      end if;

      Clock := Clock and not Divider;
      SYSCLK_CONF := Clock;
      Clock := (Clock and not Source_Mask) or Wanted_Source;
      SYSCLK_CONF := Clock;

      Tell_ROM (CPU_MHz);

      Clock := SYSCLK_CONF;
      Speed := CPU_PER_CONF;
      if (Clock and (Source_Mask or Divider)) = Wanted_Source
        and then (CPU_MHz = 40 or else (Speed and Period_Mask) = Period)
      then
         System.Clock_Status.Current := System.Clock_Status.As_Configured;
      else
         System.Clock_Status.Current := System.Clock_Status.Failed;
      end if;
   end Initialize;

end System.ESP32C3_Clocks;
