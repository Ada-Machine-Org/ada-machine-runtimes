--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Interfaces;              use Interfaces;
with Rts_Config;
with System.BB.MCU_Parameters;
with System.Storage_Elements; use System.Storage_Elements;

package body System.NRF52_Setup
  with SPARK_Mode,
       Refined_State =>
         (Hardware => (INFO_PART, INFO_VARIANT, ROM_PART, ROM_VARIANT,
                       FICR_CTAT, FICR_RAM, FICR_COMP,
                       FICR_TEMP_A, FICR_TEMP_B, FICR_TEMP_T,
                       TEMP_A, TEMP_B, TEMP_T,
                       POWER_RAM, CLOCK_CTAT, RADIO_FIX, NFCT_FIX,
                       CCM_MAXPACKETSIZE, COMP_REFTRIM, QSPI_FIX,
                       TASKS_HFCLKSTART, CLOCK_EVENTS_DONE, CLOCK_EVENTS_CTTO,
                       CLOCK_CTIV, POWER_RESETREAS, APPROTECT_DISABLE,
                       UICR_PSELRESET_0, UICR_PSELRESET_1, UICR_APPROTECT,
                       UICR_NFCPINS, NVMC_READY, NVMC_CONFIG, SCB_AIRCR))
is
   package MCU renames System.BB.MCU_Parameters;

   subtype Reg is Unsigned_32;

   type Words is array (Natural range <>) of Reg;

   --  What the factory has written

   INFO_PART    : Reg with Volatile, Import,
       Address => To_Address (16#1000_0130#);
   INFO_VARIANT : Reg with Volatile, Import,
       Address => To_Address (16#1000_0134#);
   ROM_PART     : Reg with Volatile, Import,
       Address => To_Address (16#F000_0FE0#);
   ROM_VARIANT  : Reg with Volatile, Import,
       Address => To_Address (16#F000_0FE8#);
   FICR_CTAT    : Reg with Volatile, Import,
       Address => To_Address (16#1000_0244#);
   FICR_RAM     : Reg with Volatile, Import,
       Address => To_Address (16#1000_0258#);
   FICR_COMP    : Reg with Volatile, Import,
       Address => To_Address (16#1000_0324#);
   FICR_TEMP_A  : Words (0 .. 5) with Volatile, Import,
       Address => To_Address (16#1000_0404#);
   FICR_TEMP_B  : Words (0 .. 5) with Volatile, Import,
       Address => To_Address (16#1000_041C#);
   FICR_TEMP_T  : Words (0 .. 4) with Volatile, Import,
       Address => To_Address (16#1000_0434#);

   --  Registers for the errata, most of them without a name in the manual

   POWER_RAM         : Reg with Volatile, Import,
       Address => To_Address (16#4000_0EE4#);
   CLOCK_CTAT        : Reg with Volatile, Import,
       Address => To_Address (16#4000_053C#);
   RADIO_FIX         : Reg with Volatile, Import,
       Address => To_Address (16#4000_173C#);
   NFCT_FIX          : Reg with Volatile, Import,
       Address => To_Address (16#4000_568C#);
   CCM_MAXPACKETSIZE : Reg with Volatile, Import,
       Address => To_Address (16#4000_F518#);
   COMP_REFTRIM      : Reg with Volatile, Import,
       Address => To_Address (16#4001_3540#);
   QSPI_FIX          : Reg with Volatile, Import,
       Address => To_Address (16#4002_9640#);

   --  Registers of the manual

   TASKS_HFCLKSTART  : Reg with Volatile, Import,
       Address => To_Address (16#4000_0000#);
   CLOCK_EVENTS_DONE : Reg with Volatile, Import,
       Address => To_Address (16#4000_010C#);
   CLOCK_EVENTS_CTTO : Reg with Volatile, Import,
       Address => To_Address (16#4000_0110#);
   CLOCK_CTIV        : Reg with Volatile, Import,
       Address => To_Address (16#4000_0538#);
   POWER_RESETREAS   : Reg with Volatile, Import,
       Address => To_Address (16#4000_0400#);
   APPROTECT_DISABLE : Reg with Volatile, Import,
       Address => To_Address (16#4000_0558#);
   TEMP_A            : Words (0 .. 5) with Volatile, Import,
       Address => To_Address (16#4000_C520#);
   TEMP_B            : Words (0 .. 5) with Volatile, Import,
       Address => To_Address (16#4000_C540#);
   TEMP_T            : Words (0 .. 4) with Volatile, Import,
       Address => To_Address (16#4000_C560#);
   UICR_PSELRESET_0  : Reg with Volatile, Import,
       Address => To_Address (16#1000_1200#);
   UICR_PSELRESET_1  : Reg with Volatile, Import,
       Address => To_Address (16#1000_1204#);
   UICR_APPROTECT    : Reg with Volatile, Import,
       Address => To_Address (16#1000_1208#);
   UICR_NFCPINS      : Reg with Volatile, Import,
       Address => To_Address (16#1000_120C#);
   NVMC_READY        : Reg with Volatile, Import,
       Address => To_Address (16#4001_E400#);
   NVMC_CONFIG       : Reg with Volatile, Import,
       Address => To_Address (16#4001_E504#);
   SCB_AIRCR         : Reg with Volatile, Import,
       Address => To_Address (16#E000_ED0C#);

   Disconnected : constant := 2 ** 31;   --  PSELRESET
   NFC_Function : constant := 2 ** 0;    --  NFCPINS
   Reset_By_Pin : constant := 2 ** 0;    --  RESETREAS

   Unknown_Part : constant := 16#FFFF_FFFF#;

   procedure Identify (Part, Variant : out Reg)
     with Always_Terminates,
          Global => (In_Out => (INFO_PART, INFO_VARIANT,
                                ROM_PART, ROM_VARIANT));
   --  6 is an nRF52832, 8 an nRF52840, 13 an nRF52833. The variant is a
   --  number that grows with the revision.

   procedure Apply_Errata (Part, Variant : Reg)
     with Always_Terminates,
          Global => (In_Out => (FICR_CTAT, FICR_RAM, FICR_COMP,
                                FICR_TEMP_A, FICR_TEMP_B, FICR_TEMP_T,
                                TEMP_A, TEMP_B, TEMP_T,
                                POWER_RAM, CLOCK_CTAT, RADIO_FIX, NFCT_FIX,
                                CCM_MAXPACKETSIZE, COMP_REFTRIM, QSPI_FIX,
                                CLOCK_EVENTS_DONE, CLOCK_EVENTS_CTTO,
                                CLOCK_CTIV, POWER_RESETREAS));

   procedure Await_Flash
     with Always_Terminates, Global => (In_Out => NVMC_READY);
   --  Until the flash controller is ready, at most some milliseconds

   procedure Select_Pins (Changed : out Boolean)
     with Always_Terminates,
          Global => (In_Out => (UICR_PSELRESET_0, UICR_PSELRESET_1,
                                UICR_NFCPINS, NVMC_READY, NVMC_CONFIG));
   --  Writes the function of the reset and NFC pins to the UICR, a page of
   --  flash that keeps them until it is erased, alone or with the whole chip.

   procedure Restart
     with No_Return, Global => (In_Out => SCB_AIRCR);

   --------------
   -- Identify --
   --------------

   procedure Identify (Part, Variant : out Reg) is
   begin
      Part    := INFO_PART;
      Variant := INFO_VARIANT;

      --  The first nRF52832 do not have these words

      if MCU.Is_832 and then Part = Unknown_Part then
         Part    := ROM_PART;
         Part    := Part and 16#FF#;
         Variant := ROM_VARIANT;
         Variant := Shift_Right (Variant, 4) and 16#F#;
      end if;
   end Identify;

   ------------------
   -- Apply_Errata --
   ------------------

   procedure Apply_Errata (Part, Variant : Reg) is
      Value : Reg;
   begin
      if MCU.Is_832 and then Part = 6 then

         --  12: COMP: reference ladder is not calibrated

         Value := FICR_COMP;
         COMP_REFTRIM := Shift_Right (Value and 16#1F00#, 8);

         --  31: CLOCK: calibration values are not loaded at a reset

         Value := FICR_CTAT;
         CLOCK_CTAT := Shift_Right (Value and 16#E000#, 13);

         --  108: RAM: content may be lost in sleep

         Value := FICR_RAM;
         POWER_RAM := Value and 16#4F#;

         --  182: RADIO: fixes for 102, 106 and 107 do not take effect

         if Variant >= 6 then
            Value := RADIO_FIX;
            RADIO_FIX := Value or 2 ** 10;
         end if;
      end if;

      if MCU.Is_840 and then Part = 8 and then Variant = 0 then

         --  98: NFCT: no communication with the peer

         NFCT_FIX := 16#0003_8148#;

         --  103: CCM: wrong reset value of MAXPACKETSIZE

         CCM_MAXPACKETSIZE := 16#FB#;

         --  115: RAM: content may be lost in sleep

         declare
            Factory : Reg;
         begin
            Factory := FICR_RAM;
            Value := POWER_RAM;
            POWER_RAM := (Value and not 16#F#) or (Factory and 16#F#);
         end;

         --  120: QSPI: data read or written is corrupted

         QSPI_FIX := 16#200#;
      end if;

      --  36: CLOCK: some registers are not reset when expected

      CLOCK_EVENTS_DONE := 0;
      CLOCK_EVENTS_CTTO := 0;
      CLOCK_CTIV := 0;

      --  66: TEMP: not linear with the default settings

      if not MCU.Is_832 or else Variant >= 5 then
         for J in TEMP_A'Range loop
            Value := FICR_TEMP_A (J);
            TEMP_A (J) := Value;
            Value := FICR_TEMP_B (J);
            TEMP_B (J) := Value;
         end loop;
         for J in TEMP_T'Range loop
            Value := FICR_TEMP_T (J);
            TEMP_T (J) := Value;
         end loop;
      end if;

      --  136: RESETREAS has bits set that should not be. Writing 1 clears.

      Value := POWER_RESETREAS;
      if (Value and Reset_By_Pin) /= 0 then
         POWER_RESETREAS := not Reset_By_Pin;
      end if;
   end Apply_Errata;

   -----------------
   -- Await_Flash --
   -----------------

   procedure Await_Flash is
      Value : Reg;
   begin
      for Turn in 1 .. 100_000 loop
         Value := NVMC_READY;
         exit when (Value and 1) /= 0;
      end loop;
   end Await_Flash;

   -----------------
   -- Select_Pins --
   -----------------

   procedure Select_Pins (Changed : out Boolean) is
      Pin_0, Pin_1, NFC : Reg;
      Reset_Pin, GPIO   : Boolean;
   begin
      Changed := False;

      Pin_0 := UICR_PSELRESET_0;
      Pin_1 := UICR_PSELRESET_1;
      NFC   := UICR_NFCPINS;

      Reset_Pin := Rts_Config.Reset_Pin
        and then ((Pin_0 or Pin_1) and Disconnected) /= 0;
      GPIO := Rts_Config.NFC_Pins_As_GPIO
        and then (NFC and NFC_Function) /= 0;

      if not (Reset_Pin or GPIO) then
         return;
      end if;

      NVMC_CONFIG := 1;
      Await_Flash;

      if Reset_Pin then
         UICR_PSELRESET_0 := MCU.Reset_Pin;
         Await_Flash;
         UICR_PSELRESET_1 := MCU.Reset_Pin;
         Await_Flash;
      end if;

      if GPIO then
         UICR_NFCPINS := NFC and not NFC_Function;
         Await_Flash;
      end if;

      NVMC_CONFIG := 0;
      Await_Flash;

      --  If the flash refused, a restart would only lead here again

      Pin_0 := UICR_PSELRESET_0;
      Pin_1 := UICR_PSELRESET_1;
      NFC   := UICR_NFCPINS;
      Changed := (Reset_Pin and then ((Pin_0 or Pin_1) and Disconnected) = 0)
        or else (GPIO and then (NFC and NFC_Function) = 0);
   end Select_Pins;

   -------------
   -- Restart --
   -------------

   procedure Restart is
   begin
      SCB_AIRCR := 16#05FA_0004#;
      loop
         null;
      end loop;
   end Restart;

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Part, Variant, Value : Reg;
      Changed              : Boolean;
   begin
      Identify (Part, Variant);
      Apply_Errata (Part, Variant);

      --  These revisions close the debug port at every reset. This opens it
      --  again, unless the UICR says that it has to stay closed.

      if Variant >= (if MCU.Is_832 then 7 elsif MCU.Is_833 then 1 else 5) then
         Value := UICR_APPROTECT;
         APPROTECT_DISABLE := Value;
      end if;

      Select_Pins (Changed);
      if Changed then
         Restart;
      end if;

      if Rts_Config.HFXO then
         TASKS_HFCLKSTART := 1;
      end if;
   end Initialize;

end System.NRF52_Setup;
