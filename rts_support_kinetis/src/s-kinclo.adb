--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  The way through the modes of the Multipurpose Clock Generator is that of
--  the reference manuals: FEI after the reset, FBE (crystal), PBE (crystal,
--  while the PLL locks), PEE (PLL).

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.Kinetis_Clocks.Registers;

package body System.Kinetis_Clocks
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.MCG_C1, Registers.MCG_C2, Registers.MCG_C5,
            Registers.MCG_C6, Registers.MCG_S, Registers.OSC_CR,
            Registers.SIM_CLKDIV1, Registers.SMC_PMPROT,
            Registers.SMC_PMCTRL, Registers.SMC_PMSTAT,
            Registers.LMEM_PCCCR))
is
   use Registers;
   use System.Clock_Status;

   subtype Byte is Unsigned_8;
   subtype Reg is Unsigned_32;

   --  FRDIV must bring the crystal into 31.25 .. 39.0625 kHz for the FLL,
   --  although nothing uses the FLL later.

   RANGE_8_32_MHz : constant := 2;
   --  Of MCG_C2_RANGE. The SVDs describe only the values 0 and 1.
   High_Speed_On  : constant := 16#80#;
   --  SMC_PMSTAT in the high-speed run mode. The SVDs do not describe its
   --  values.

   --  SIM_CLKDIV1. The fields hold the divider less one.
   Bus_Div   : constant := CPU_Div * Bus_Ratio;
   Flash_Div : constant := CPU_Div * Flash_Ratio;
   Dividers  : constant Reg :=
     (if MCU.Is_KL
      then (CPU_Div - 1) * 2**SIM_CLKDIV1_OUTDIV1_Shift
           + (Bus_Ratio - 1) * 2**SIM_CLKDIV1_OUTDIV4_KL_Shift
      else (CPU_Div - 1) * 2**SIM_CLKDIV1_OUTDIV1_Shift
           + (Bus_Div - 1) * 2**SIM_CLKDIV1_OUTDIV2_Shift
           + (if MCU.Has_FlexBus
              then (Flash_Div - 1) * 2**SIM_CLKDIV1_OUTDIV3_Shift else 0)
           + (Flash_Div - 1) * 2**SIM_CLKDIV1_OUTDIV4_Shift);

   Limit : constant := 400_000;
   --  Turns of a loop that waits. One takes at least ten cycles: 0.2 s at 21
   --  MHz. A crystal needs some milliseconds, the PLL less than one.

   procedure Await (Mask, Value : Byte; OK : out Boolean)
     with Global => (Input => MCG_S), Always_Terminates;
   --  Waits until these bits of the status are so

   -----------
   -- Await --
   -----------

   procedure Await (Mask, Value : Byte; OK : out Boolean) is
      T : Byte;
   begin
      for Turn in 1 .. Limit loop
         T := MCG_S;
         if (T and Mask) = Value then
            OK := True;
            return;
         end if;
      end loop;
      OK := False;
   end Await;

   -----------
   -- Setup --
   -----------

   procedure Setup (Result : out Status) is
      T  : Byte;
      OK : Boolean;
   begin
      if MCU.Has_Code_Cache then
         LMEM_PCCCR :=
           LMEM_PCCCR_GO or LMEM_PCCCR_INVW1 or LMEM_PCCCR_INVW0
           or LMEM_PCCCR_ENWRBUF or LMEM_PCCCR_ENCACHE;
      end if;

      --  1. The crystal, and the processor runs from it (FBE)

      --  10 pF for the crystal, and its clock for other units

      OSC_CR := OSC_CR_ERCLKEN or OSC_CR_SC2P or OSC_CR_SC8P;
      T := MCG_C2;
      MCG_C2 := (T and MCG_C2_FCFTRIM)          --  a factory setting
        or RANGE_8_32_MHz * 2**MCG_C2_RANGE_Shift
        or MCG_C2_EREFS;                        --  a crystal, not a signal
      MCG_C1 := MCG_C1_CLKS_Crystal or MCG_C1_FRDIV_512;
      Await (MCG_S_OSCINIT0, MCG_S_OSCINIT0, OK);
      if OK then
         Await (MCG_S_IREFST or MCG_S_CLKST, MCG_S_CLKST_Crystal, OK);
      end if;
      if not OK then
         Result := No_Crystal;
         return;
      end if;

      --  2. The mode for more than 120 MHz, while the clock is slow

      if High_Speed then
         SMC_PMPROT :=                  --  only the first write counts
           SMC_PMPROT_AHSRUN or SMC_PMPROT_AVLP
           or SMC_PMPROT_ALLS or SMC_PMPROT_AVLLS;
         SMC_PMCTRL := SMC_PMCTRL_RUNM_High;
         OK := False;
         for Turn in 1 .. Limit loop
            T := SMC_PMSTAT;
            OK := T = High_Speed_On;
            exit when OK;
         end loop;
         if not OK then
            Result := No_Power_Mode;
            return;
         end if;
      end if;

      --  3. The PLL starts; the crystal still drives all (PBE)

      MCG_C5 := PRDIV - 1;
      MCG_C6 := MCG_C6_PLLS or (VDIV - MCU.First_VDIV);
      Await (MCG_S_PLLST or MCG_S_LOCK0, MCG_S_PLLST or MCG_S_LOCK0, OK);
      if not OK then
         Result := No_PLL;
         return;
      end if;

      --  4. The dividers first, then the PLL (PEE)

      SIM_CLKDIV1 := Dividers;
      MCG_C1 := MCG_C1_CLKS_PLL or MCG_C1_FRDIV_512;
      Await (MCG_S_CLKST, MCG_S_CLKST_PLL, OK);
      Result := (if OK then As_Configured else No_Switch);
   end Setup;

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Result : Status;
   begin
      Setup (Result);
      Clock_Status.Current := Result;
   end Initialize;

end System.Kinetis_Clocks;
