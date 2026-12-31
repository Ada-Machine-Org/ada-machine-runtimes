--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  The order of the steps is that of NXP's fsl_clock.c (CLOCK_InitArmPll,
--  CLOCK_SetMux, CLOCK_SetDiv): the processor runs from the crystal while the
--  voltage and the PLL change.

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.IMXRT_Clocks
  with SPARK_Mode,
       Refined_State => (Hardware => (CACRR, CBCDR, CBCMR, CSCMR1, CDHIPR,
                                      CCGR6, PLL_ARM, DCDC_REG0, DCDC_REG3))
is
   use System.Clock_Status;

   subtype Reg is Unsigned_32;

   --  Clock Controller Module
   CACRR  : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#400F_C010#);
   CBCDR  : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#400F_C014#);
   CBCMR  : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#400F_C018#);
   CSCMR1 : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#400F_C01C#);
   CDHIPR : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#400F_C048#);
   CCGR6  : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#400F_C080#);

   PLL_ARM   : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#400D_8000#);

   --  Converter for the voltage of the core
   DCDC_REG0 : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#4008_0000#);
   DCDC_REG3 : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#4008_000C#);

   --  CBCDR
   IPG_PODF         : constant := 2**8;
   IPG_PODF_Mask    : constant := 3 * IPG_PODF;
   AHB_PODF_Mask    : constant := 7 * 2**10;
   SEMC_PODF        : constant := 2**16;
   SEMC_PODF_Mask   : constant := 7 * SEMC_PODF;
   PERIPH_CLK_SEL   : constant := 2**25;    --  0 = PRE_PERIPH, 1 = CLK2
   CLK2_PODF_Mask   : constant := 7 * 2**27;
   --  CBCMR
   CLK2_SEL_Crystal : constant := 1 * 2**12;
   CLK2_SEL_Mask    : constant := 3 * 2**12;
   PRE_SEL_ARM_PLL  : constant := 3 * 2**18;
   --  CSCMR1
   PERCLK_Crystal   : constant := 2**6;
   PERCLK_PODF_Mask : constant := 16#3F#;
   --  CCGR6
   DCDC_Clock_On    : constant := 3 * 2**6;
   --  PLL_ARM
   DIV_SELECT_Mask  : constant := 16#7F#;
   POWERDOWN        : constant := 2**12;
   ENABLE           : constant := 2**13;
   BYPASS_SRC_Mask  : constant := 3 * 2**14;    --  0 = crystal
   BYPASS           : constant := 2**16;
   LOCK             : constant := 2**31;
   --  DCDC
   STS_DC_OK        : constant := 2**31;
   TRG_Mask         : constant := 16#1F#;

   SEMC_Div : constant := 4;
   --  The external memory interface may have 166 MHz

   Limit : constant := 1_000_000;
   --  Turns of a loop that waits. One takes at least ten cycles, because the
   --  register is behind two buses: 16 ms at 600 MHz, and more before. The
   --  PLL needs 60 us.

   procedure Await_Switch (OK : out Boolean)
     with Global => (In_Out => CDHIPR), Always_Terminates;
   --  Waits until the dividers and switches have done what they were told

   ------------------
   -- Await_Switch --
   ------------------

   procedure Await_Switch (OK : out Boolean) is
      Busy : Reg;
   begin
      for Turn in 1 .. Limit loop
         Busy := CDHIPR;
         if Busy = 0 then
            OK := True;
            return;
         end if;
      end loop;
      OK := False;
   end Await_Switch;

   -----------
   -- Setup --
   -----------

   procedure Setup (Result : out Status) is
      T  : Reg;
      OK : Boolean;
   begin
      Result := No_Switch;

      --  1. GPT and PIT count the crystal, from now on

      T := CSCMR1;
      CSCMR1 := (T and not PERCLK_PODF_Mask) or PERCLK_Crystal;

      --  2. The processor and the buses, too

      T := CBCDR;
      CBCDR := T and not CLK2_PODF_Mask;
      T := CBCMR;
      CBCMR := (T and not CLK2_SEL_Mask) or CLK2_SEL_Crystal;
      Await_Switch (OK);
      if not OK then
         return;
      end if;
      T := CBCDR;
      CBCDR := T or PERIPH_CLK_SEL;
      Await_Switch (OK);
      if not OK then
         return;
      end if;

      --  3. The voltage that the clock needs

      T := CCGR6;
      CCGR6 := T or DCDC_Clock_On;
      T := DCDC_REG3;
      DCDC_REG3 := (T and not TRG_Mask) or Core_Voltage_Code;
      OK := False;
      for Turn in 1 .. Limit loop
         T := DCDC_REG0;
         OK := (T and STS_DC_OK) /= 0;
         exit when OK;
      end loop;
      if not OK then
         Result := No_Voltage;
         return;
      end if;

      --  4. The PLL, bypassed until it has locked

      T := PLL_ARM;
      T := (T and not BYPASS_SRC_Mask) or BYPASS;
      PLL_ARM := T;
      T := (T and not (DIV_SELECT_Mask or POWERDOWN)) or ENABLE or PLL_Div;
      PLL_ARM := T;
      OK := False;
      for Turn in 1 .. Limit loop
         T := PLL_ARM;
         OK := (T and LOCK) /= 0;
         exit when OK;
      end loop;
      if not OK then
         Result := No_PLL;
         return;
      end if;
      PLL_ARM := T and not BYPASS;

      --  5. The dividers, then the switch to the PLL

      CACRR := CPU_Div - 1;
      Await_Switch (OK);
      if not OK then
         return;
      end if;
      T := CBCDR;
      T := (T and not (AHB_PODF_Mask or IPG_PODF_Mask or SEMC_PODF_Mask))
        or (IPG_Div - 1) * IPG_PODF or (SEMC_Div - 1) * SEMC_PODF;
      CBCDR := T;
      Await_Switch (OK);
      if not OK then
         return;
      end if;
      T := CBCMR;
      CBCMR := T or PRE_SEL_ARM_PLL;
      Await_Switch (OK);
      if not OK then
         return;
      end if;
      T := CBCDR;
      CBCDR := T and not PERIPH_CLK_SEL;
      Await_Switch (OK);
      if OK then
         Result := As_Configured;
      end if;
   end Setup;

end System.IMXRT_Clocks;
