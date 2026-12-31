--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  The way through the modes of the Multipurpose Clock Generator is that of
--  the reference manuals: FEI after the reset, FBE (crystal), PBE (crystal,
--  while the PLL locks), PEE (PLL).

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.Kinetis_Clocks
  with SPARK_Mode,
       Refined_State => (Hardware => (MCG_C1, MCG_C2, MCG_C5, MCG_C6, MCG_S,
                                      OSC_CR, SIM_CLKDIV1, SMC_PMPROT,
                                      SMC_PMCTRL, SMC_PMSTAT, LMEM_PCCCR))
is
   use System.Clock_Status;

   subtype Byte is Unsigned_8;
   subtype Reg is Unsigned_32;

   --  Multipurpose Clock Generator, oscillator, System Mode Controller: all
   --  registers have 8 bits
   MCG_C1     : Byte with Volatile_Full_Access, Import,
     Address => To_Address (16#4006_4000#);
   MCG_C2     : Byte with Volatile_Full_Access, Import,
     Address => To_Address (16#4006_4001#);
   MCG_C5     : Byte with Volatile_Full_Access, Import,
     Address => To_Address (16#4006_4004#);
   MCG_C6     : Byte with Volatile_Full_Access, Import,
     Address => To_Address (16#4006_4005#);
   MCG_S      : Byte with Volatile_Full_Access, Import,
     Address => To_Address (16#4006_4006#);
   OSC_CR     : Byte with Volatile_Full_Access, Import,
     Address => To_Address (16#4006_5000#);
   SMC_PMPROT : Byte with Volatile_Full_Access, Import,
     Address => To_Address (16#4007_E000#);
   SMC_PMCTRL : Byte with Volatile_Full_Access, Import,
     Address => To_Address (16#4007_E001#);
   SMC_PMSTAT : Byte with Volatile_Full_Access, Import,
     Address => To_Address (16#4007_E003#);

   SIM_CLKDIV1 : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#4004_8044#);

   --  Local Memory Controller: the cache for code in the flash (K66)
   LMEM_PCCCR  : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#E008_2000#);

   --  MCG_C1. FRDIV must bring the crystal into 31.25 .. 39.0625 kHz for the
   --  FLL, although nothing uses the FLL later.
   CLKS_PLL       : constant := 0;
   CLKS_Crystal   : constant := 2 * 2**6;
   FRDIV_512      : constant := 4 * 2**3;
   --  MCG_C2
   FCFTRIM        : constant := 2**6;       --  factory setting, to be kept
   RANGE_8_32_MHz : constant := 2 * 2**4;
   EREFS          : constant := 2**2;       --  a crystal, not a signal
   --  MCG_C6
   PLLS           : constant := 2**6;
   --  MCG_S
   LOCK0          : constant := 2**6;
   PLLST          : constant := 2**5;
   IREFST         : constant := 2**4;
   CLKST_Mask     : constant := 3 * 2**2;
   CLKST_Crystal  : constant := 2 * 2**2;
   CLKST_PLL      : constant := 3 * 2**2;
   OSCINIT0       : constant := 2**1;
   --  OSC_CR: 10 pF for the crystal, and its clock for other units
   ERCLKEN        : constant := 2**7;
   SC2P           : constant := 2**3;
   SC8P           : constant := 2**1;
   --  SMC
   Allow_All      : constant := 2**7 + 2**5 + 2**3 + 2**1;
   RUNM_High      : constant := 3 * 2**5;
   High_Speed_On  : constant := 2**7;
   --  LMEM_PCCCR
   Cache_On       : constant := 16#8500_0003#;
   --  GO, invalidate both ways, write buffer, enable

   --  SIM_CLKDIV1. The fields hold the divider less one.
   Bus_Div   : constant := CPU_Div * Bus_Ratio;
   Flash_Div : constant := CPU_Div * Flash_Ratio;
   Dividers  : constant Reg :=
     (if MCU.Is_KL
      then (CPU_Div - 1) * 2**28 + (Bus_Ratio - 1) * 2**16
      else (CPU_Div - 1) * 2**28 + (Bus_Div - 1) * 2**24
           + (if MCU.Has_FlexBus then (Flash_Div - 1) * 2**20 else 0)
           + (Flash_Div - 1) * 2**16);

   Limit : constant := 400_000;
   --  Turns of a loop that waits. One takes at least ten cycles: 0.2 s at 21
   --  MHz. A crystal needs some milliseconds, the PLL less than one.

   procedure Await (Mask, Value : Byte; OK : out Boolean)
     with Global => (In_Out => MCG_S), Always_Terminates;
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
         LMEM_PCCCR := Cache_On;
      end if;

      --  1. The crystal, and the processor runs from it (FBE)

      OSC_CR := ERCLKEN or SC2P or SC8P;
      T := MCG_C2;
      MCG_C2 := (T and FCFTRIM) or RANGE_8_32_MHz or EREFS;
      MCG_C1 := CLKS_Crystal or FRDIV_512;
      Await (OSCINIT0, OSCINIT0, OK);
      if OK then
         Await (IREFST or CLKST_Mask, CLKST_Crystal, OK);
      end if;
      if not OK then
         Result := No_Crystal;
         return;
      end if;

      --  2. The mode for more than 120 MHz, while the clock is slow

      if High_Speed then
         SMC_PMPROT := Allow_All;       --  only the first write counts
         SMC_PMCTRL := RUNM_High;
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
      MCG_C6 := PLLS or (VDIV - MCU.First_VDIV);
      Await (PLLST or LOCK0, PLLST or LOCK0, OK);
      if not OK then
         Result := No_PLL;
         return;
      end if;

      --  4. The dividers first, then the PLL (PEE)

      SIM_CLKDIV1 := Dividers;
      MCG_C1 := CLKS_PLL or FRDIV_512;
      Await (CLKST_Mask, CLKST_PLL, OK);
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
