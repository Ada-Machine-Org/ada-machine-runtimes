--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  This is the version for the RP2350

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.BB.MCU_Parameters;   use System.BB.MCU_Parameters;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.RP2_Chip
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Peri_Ctrl, Peri_Div, HSTX_Ctrl, HSTX_Div,
            USB_Ctrl, USB_Div, ADC_Ctrl, ADC_Div,
            Proc0_Tick, Proc0_Cycles, Proc1_Tick,
            Proc1_Cycles, Timer0_Tick, Timer0_Cycles,
            Timer1_Tick, Timer1_Cycles, Watchdog_Tick,
            Watchdog_Cycles))
is
   Ticks_Base : constant := 16#4010_8000#;

   Peri_Ctrl       : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#48#);
   Peri_Div        : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#4C#);
   HSTX_Ctrl       : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#54#);
   HSTX_Div        : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#58#);
   USB_Ctrl        : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#60#);
   USB_Div         : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#64#);
   ADC_Ctrl        : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#6C#);
   ADC_Div         : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Clocks_Base + 16#70#);
   Proc0_Tick      : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Ticks_Base + 16#00#);
   Proc0_Cycles    : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Ticks_Base + 16#04#);
   Proc1_Tick      : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Ticks_Base + 16#0C#);
   Proc1_Cycles    : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Ticks_Base + 16#10#);
   Timer0_Tick     : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Ticks_Base + 16#18#);
   Timer0_Cycles   : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Ticks_Base + 16#1C#);
   Timer1_Tick     : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Ticks_Base + 16#24#);
   Timer1_Cycles   : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Ticks_Base + 16#28#);
   Watchdog_Tick   : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Ticks_Base + 16#30#);
   Watchdog_Cycles : Unsigned_32 with Volatile_Full_Access, Import,
       Address => To_Address (Ticks_Base + 16#34#);

   Enable : constant := 2 ** 11;
   --  Every clock below has it here; the source is the first of its list

   -------------------
   -- Raise_Voltage --
   -------------------

   procedure Raise_Voltage is null;

   -----------------
   -- Start_Ticks --
   -----------------

   procedure Start_Ticks is
   begin
      --  The number of cycles may only change while the generator is off

      Proc0_Tick      := 0;
      Proc0_Cycles    := XOSC_MHz;
      Proc0_Tick      := 1;
      Proc1_Tick      := 0;
      Proc1_Cycles    := XOSC_MHz;
      Proc1_Tick      := 1;
      Timer0_Tick     := 0;
      Timer0_Cycles   := XOSC_MHz;
      Timer0_Tick     := 1;
      Timer1_Tick     := 0;
      Timer1_Cycles   := XOSC_MHz;
      Timer1_Tick     := 1;
      Watchdog_Tick   := 0;
      Watchdog_Cycles := XOSC_MHz;
      Watchdog_Tick   := 1;
   end Start_Ticks;

   -----------------------------
   -- Start_Peripheral_Clocks --
   -----------------------------

   procedure Start_Peripheral_Clocks is
   begin
      Peri_Ctrl := 0;
      Peri_Div  := Undivided;
      Peri_Ctrl := Enable;
      HSTX_Ctrl := 0;
      HSTX_Div  := Undivided;
      HSTX_Ctrl := Enable;
      USB_Ctrl  := 0;
      USB_Div   := Undivided;
      USB_Ctrl  := Enable;
      ADC_Ctrl  := 0;
      ADC_Div   := Undivided;
      ADC_Ctrl  := Enable;
   end Start_Peripheral_Clocks;

end System.RP2_Chip;
