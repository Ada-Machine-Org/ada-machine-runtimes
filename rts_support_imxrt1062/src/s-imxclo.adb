--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  The order of the steps is that of NXP's fsl_clock.c (CLOCK_InitArmPll,
--  CLOCK_SetMux, CLOCK_SetDiv): the processor runs from the crystal while the
--  voltage and the PLL change.

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.IMXRT_Clocks.Registers;

package body System.IMXRT_Clocks
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.CCM_CACRR, Registers.CCM_CBCDR, Registers.CCM_CBCMR,
            Registers.CCM_CSCMR1, Registers.CCM_CDHIPR, Registers.CCM_CCGR6,
            Registers.CCM_ANALOG_PLL_ARM, Registers.DCDC_REG0,
            Registers.DCDC_REG3))
is
   use Registers;
   use System.Clock_Status;

   subtype Reg is Unsigned_32;

   SEMC_Div : constant := 4;
   --  The external memory interface may have 166 MHz

   Limit : constant := 1_000_000;
   --  Turns of a loop that waits. One takes at least ten cycles, because the
   --  register is behind two buses: 16 ms at 600 MHz, and more before. The
   --  PLL needs 60 us.

   procedure Await_Switch (OK : out Boolean)
     with Global => (Input => CCM_CDHIPR), Always_Terminates;
   --  Waits until the dividers and switches have done what they were told

   ------------------
   -- Await_Switch --
   ------------------

   procedure Await_Switch (OK : out Boolean) is
      Busy : Reg;
   begin
      for Turn in 1 .. Limit loop
         Busy := CCM_CDHIPR;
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

      T := CCM_CSCMR1;
      CCM_CSCMR1 :=
        (T and not CCM_CSCMR1_PERCLK_PODF) or CCM_CSCMR1_PERCLK_CLK_SEL;

      --  2. The processor and the buses, too

      T := CCM_CBCDR;
      CCM_CBCDR := T and not CCM_CBCDR_PERIPH_CLK2_PODF;
      T := CCM_CBCMR;
      CCM_CBCMR := (T and not CCM_CBCMR_PERIPH_CLK2_SEL)
        or CCM_CBCMR_PERIPH_CLK2_SEL_Crystal;
      Await_Switch (OK);
      if not OK then
         return;
      end if;
      T := CCM_CBCDR;
      CCM_CBCDR := T or CCM_CBCDR_PERIPH_CLK_SEL;     --  PERIPH_CLK2
      Await_Switch (OK);
      if not OK then
         return;
      end if;

      --  3. The voltage that the clock needs

      T := CCM_CCGR6;
      CCM_CCGR6 := T or CCM_CCGR6_CG3;                --  clock of the DCDC
      T := DCDC_REG3;
      DCDC_REG3 := (T and not DCDC_REG3_TRG) or Core_Voltage_Code;
      OK := False;
      for Turn in 1 .. Limit loop
         T := DCDC_REG0;
         OK := (T and DCDC_REG0_STS_DC_OK) /= 0;
         exit when OK;
      end loop;
      if not OK then
         Result := No_Voltage;
         return;
      end if;

      --  4. The PLL, bypassed until it has locked

      T := CCM_ANALOG_PLL_ARM;
      T := (T and not CCM_ANALOG_PLL_ARM_BYPASS_CLK_SRC)      --  the crystal
        or CCM_ANALOG_PLL_ARM_BYPASS;
      CCM_ANALOG_PLL_ARM := T;
      T := (T and not (CCM_ANALOG_PLL_ARM_DIV_SELECT
                       or CCM_ANALOG_PLL_ARM_POWERDOWN))
        or CCM_ANALOG_PLL_ARM_ENABLE or PLL_Div;
      CCM_ANALOG_PLL_ARM := T;
      OK := False;
      for Turn in 1 .. Limit loop
         T := CCM_ANALOG_PLL_ARM;
         OK := (T and CCM_ANALOG_PLL_ARM_LOCK) /= 0;
         exit when OK;
      end loop;
      if not OK then
         Result := No_PLL;
         return;
      end if;
      CCM_ANALOG_PLL_ARM := T and not CCM_ANALOG_PLL_ARM_BYPASS;

      --  5. The dividers, then the switch to the PLL

      CCM_CACRR := CPU_Div - 1;
      Await_Switch (OK);
      if not OK then
         return;
      end if;
      T := CCM_CBCDR;
      T := (T and not (CCM_CBCDR_AHB_PODF or CCM_CBCDR_IPG_PODF
                       or CCM_CBCDR_SEMC_PODF))
        or (IPG_Div - 1) * 2**CCM_CBCDR_IPG_PODF_Shift
        or (SEMC_Div - 1) * 2**CCM_CBCDR_SEMC_PODF_Shift;
      CCM_CBCDR := T;
      Await_Switch (OK);
      if not OK then
         return;
      end if;
      T := CCM_CBCMR;
      CCM_CBCMR := T or CCM_CBCMR_PRE_PERIPH_CLK_SEL_ARM_PLL;
      Await_Switch (OK);
      if not OK then
         return;
      end if;
      T := CCM_CBCDR;
      CCM_CBCDR := T and not CCM_CBCDR_PERIPH_CLK_SEL;     --  PRE_PERIPH
      Await_Switch (OK);
      if OK then
         Result := As_Configured;
      end if;
   end Setup;

end System.IMXRT_Clocks;
