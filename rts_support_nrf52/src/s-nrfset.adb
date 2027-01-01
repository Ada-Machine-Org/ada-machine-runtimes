--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Interfaces;              use Interfaces;
with Rts_Config;
with System.BB.MCU_Parameters;
with System.NRF52_Setup.Core_Registers;
with System.NRF52_Setup.Registers;

package body System.NRF52_Setup
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.FICR_ERRATA_PART, Registers.FICR_ERRATA_VARIANT,
            Registers.ROM_PART, Registers.ROM_VARIANT,
            Registers.FICR_ERRATA_CTAT, Registers.FICR_ERRATA_RAM,
            Registers.FICR_ERRATA_COMP, Registers.FICR_TEMP_A,
            Registers.FICR_TEMP_B, Registers.FICR_TEMP_T,
            Registers.POWER_ERRATA_RAM, Registers.CLOCK_ERRATA_CTAT,
            Registers.RADIO_ERRATA_182, Registers.NFCT_ERRATA_98,
            Registers.CCM_MAXPACKETSIZE, Registers.COMP_ERRATA_REFTRIM,
            Registers.QSPI_IFTIMING, Registers.CLOCK_EVENTS_DONE,
            Registers.CLOCK_EVENTS_CTTO, Registers.CLOCK_CTIV,
            Registers.TEMP_A, Registers.TEMP_B, Registers.TEMP_T,
            Registers.POWER_RESETREAS, Registers.CLOCK_TASKS_HFCLKSTART,
            Registers.APPROTECT_DISABLE, Registers.UICR_PSELRESET,
            Registers.UICR_APPROTECT, Registers.UICR_NFCPINS,
            Registers.NVMC_READY, Registers.NVMC_CONFIG,
            Core_Registers.SCB_AIRCR))
is
   use Core_Registers;
   use Registers;

   package MCU renames System.BB.MCU_Parameters;

   subtype Reg is Unsigned_32;

   Unknown_Part : constant := 16#FFFF_FFFF#;

   procedure Identify (Part, Variant : out Reg)
     with Always_Terminates,
          Global => (In_Out => (FICR_ERRATA_PART, FICR_ERRATA_VARIANT,
                                ROM_PART, ROM_VARIANT));
   --  6 is an nRF52832, 8 an nRF52840, 13 an nRF52833. The variant is a
   --  number that grows with the revision.

   procedure Apply_Errata (Part, Variant : Reg)
     with Always_Terminates,
          Global => (In_Out => (FICR_ERRATA_CTAT, FICR_ERRATA_RAM,
                                FICR_ERRATA_COMP, FICR_TEMP_A, FICR_TEMP_B,
                                FICR_TEMP_T, TEMP_A, TEMP_B, TEMP_T,
                                POWER_ERRATA_RAM, CLOCK_ERRATA_CTAT,
                                RADIO_ERRATA_182, NFCT_ERRATA_98,
                                CCM_MAXPACKETSIZE, COMP_ERRATA_REFTRIM,
                                QSPI_IFTIMING, CLOCK_EVENTS_DONE,
                                CLOCK_EVENTS_CTTO, CLOCK_CTIV,
                                POWER_RESETREAS));

   procedure Await_Flash
     with Always_Terminates, Global => (In_Out => NVMC_READY);
   --  Until the flash controller is ready, at most some milliseconds

   procedure Select_Pins (Changed : out Boolean)
     with Always_Terminates,
          Global => (In_Out => (UICR_PSELRESET, UICR_NFCPINS,
                                NVMC_READY, NVMC_CONFIG));
   --  Writes the function of the reset and NFC pins to the UICR, a page of
   --  flash that keeps them until it is erased, alone or with the whole chip.

   procedure Restart
     with No_Return, Global => (In_Out => SCB_AIRCR);

   --------------
   -- Identify --
   --------------

   procedure Identify (Part, Variant : out Reg) is
   begin
      Part    := FICR_ERRATA_PART;
      Variant := FICR_ERRATA_VARIANT;

      --  The first nRF52832 do not have these words

      if MCU.Is_832 and then Part = Unknown_Part then
         Part    := ROM_PART;
         Part    := Part and ROM_PART_PART;
         Variant := ROM_VARIANT;
         Variant := Shift_Right (Variant and ROM_VARIANT_VARIANT,
                                 ROM_VARIANT_VARIANT_Shift);
      end if;
   end Identify;

   ------------------
   -- Apply_Errata --
   ------------------

   procedure Apply_Errata (Part, Variant : Reg) is
      Value : Reg;
   begin
      if MCU.Is_832 and then Part = FICR_ERRATA_PART_PART_NRF52832 then

         --  12: COMP: reference ladder is not calibrated

         Value := FICR_ERRATA_COMP;
         COMP_ERRATA_REFTRIM := Shift_Right
           (Value and FICR_ERRATA_COMP_VALUE, FICR_ERRATA_COMP_VALUE_Shift);

         --  31: CLOCK: calibration values are not loaded at a reset

         Value := FICR_ERRATA_CTAT;
         CLOCK_ERRATA_CTAT := Shift_Right
           (Value and FICR_ERRATA_CTAT_VALUE, FICR_ERRATA_CTAT_VALUE_Shift);

         --  108: RAM: content may be lost in sleep

         Value := FICR_ERRATA_RAM;
         POWER_ERRATA_RAM :=
           Value and (FICR_ERRATA_RAM_LOW or FICR_ERRATA_RAM_BIT6);

         --  182: RADIO: fixes for 102, 106 and 107 do not take effect

         if Variant >= 6 then
            Value := RADIO_ERRATA_182;
            RADIO_ERRATA_182 := Value or RADIO_ERRATA_182_FIX;
         end if;
      end if;

      if MCU.Is_840 and then Part = FICR_ERRATA_PART_PART_NRF52840
        and then Variant = 0
      then

         --  98: NFCT: no communication with the peer

         NFCT_ERRATA_98 := 16#0003_8148#;

         --  103: CCM: wrong reset value of MAXPACKETSIZE

         CCM_MAXPACKETSIZE := 16#FB#;

         --  115: RAM: content may be lost in sleep

         declare
            Factory : Reg;
         begin
            Factory := FICR_ERRATA_RAM;
            Value := POWER_ERRATA_RAM;
            POWER_ERRATA_RAM := (Value and not POWER_ERRATA_RAM_LOW)
              or (Factory and FICR_ERRATA_RAM_LOW);
         end;

         --  120: QSPI: data read or written is corrupted

         QSPI_IFTIMING := 2 * 2 ** QSPI_IFTIMING_RXDELAY_Shift;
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
      if (Value and POWER_RESETREAS_RESETPIN) /= 0 then
         POWER_RESETREAS := not POWER_RESETREAS_RESETPIN;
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
         exit when (Value and NVMC_READY_READY) /= 0;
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

      Pin_0 := UICR_PSELRESET (0);
      Pin_1 := UICR_PSELRESET (1);
      NFC   := UICR_NFCPINS;

      Reset_Pin := Rts_Config.Reset_Pin
        and then ((Pin_0 or Pin_1) and UICR_PSELRESET_CONNECT) /= 0;
      GPIO := Rts_Config.NFC_Pins_As_GPIO
        and then (NFC and UICR_NFCPINS_PROTECT) /= 0;

      if not (Reset_Pin or GPIO) then
         return;
      end if;

      NVMC_CONFIG := NVMC_CONFIG_WEN_Wen;
      Await_Flash;

      if Reset_Pin then
         UICR_PSELRESET (0) := MCU.Reset_Pin;
         Await_Flash;
         UICR_PSELRESET (1) := MCU.Reset_Pin;
         Await_Flash;
      end if;

      if GPIO then
         UICR_NFCPINS := NFC and not UICR_NFCPINS_PROTECT;
         Await_Flash;
      end if;

      NVMC_CONFIG := NVMC_CONFIG_WEN_Ren;
      Await_Flash;

      --  If the flash refused, a restart would only lead here again

      Pin_0 := UICR_PSELRESET (0);
      Pin_1 := UICR_PSELRESET (1);
      NFC   := UICR_NFCPINS;
      Changed :=
        (Reset_Pin
           and then ((Pin_0 or Pin_1) and UICR_PSELRESET_CONNECT) = 0)
        or else (GPIO and then (NFC and UICR_NFCPINS_PROTECT) = 0);
   end Select_Pins;

   -------------
   -- Restart --
   -------------

   procedure Restart is
   begin
      SCB_AIRCR := SCB_AIRCR_VECTKEY_KEY or SCB_AIRCR_SYSRESETREQ;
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
         CLOCK_TASKS_HFCLKSTART := CLOCK_TASKS_HFCLKSTART_Trigger;
      end if;
   end Initialize;

end System.NRF52_Setup;
