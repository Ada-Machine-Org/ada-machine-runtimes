--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Interfaces;                 use Interfaces;
with Rts_Config;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.SAMD51_Clocks.Core_Registers;
with System.SAMD51_Clocks.Registers;

package body System.SAMD51_Clocks
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.GCLK_CTRLA, Registers.GCLK_SYNCBUSY,
            Registers.GCLK_GENCTRL_0, Registers.GCLK_GENCTRL_11,
            Registers.GCLK_PCHCTRL_1, Registers.OSCCTRL_STATUS,
            Registers.OSCCTRL_DFLLCTRLA, Registers.OSCCTRL_DFLLCTRLB,
            Registers.OSCCTRL_DFLLSYNC, Registers.OSCCTRL_DPLL0_DPLLCTRLA,
            Registers.OSCCTRL_DPLL0_DPLLRATIO,
            Registers.OSCCTRL_DPLL0_DPLLCTRLB,
            Registers.OSCCTRL_DPLL0_DPLLSYNCBUSY,
            Registers.OSCCTRL_DPLL0_DPLLSTATUS, Registers.OSC32KCTRL_STATUS,
            Registers.OSC32KCTRL_XOSC32K, Registers.MCLK_CPUDIV,
            Registers.NVMCTRL_CTRLA, Registers.CMCC_CTRL, Registers.CMCC_SR,
            Registers.CMCC_MAINT0, Core_Registers.SysTick_CSR,
            Core_Registers.SysTick_RVR, Core_Registers.SysTick_CVR))
is
   use Core_Registers;
   use Registers;
   use System.Clock_Status;

   subtype Reg is Unsigned_32;

   PLL_Ready : constant Reg :=
     OSCCTRL_DPLL0_DPLLSTATUS_LOCK or OSCCTRL_DPLL0_DPLLSTATUS_CLKRDY;

   Ms : constant := 120_000;
   --  SysTick counts for a millisecond at the highest clock that a boot loader
   --  can leave; the waits are longer at a lower one

   type Polled is
     (GCLK_Sync, DFLL_Status, DFLL_Sync, DPLL_Sync, DPLL_Status, XOSC_Status,
      Cache_Status);

   procedure Read (P : Polled; V : out Reg)
     with Inline_Always, Always_Terminates,
          Global => (Input => (GCLK_SYNCBUSY, OSCCTRL_STATUS,
                               OSCCTRL_DFLLSYNC, OSCCTRL_DPLL0_DPLLSYNCBUSY,
                               OSCCTRL_DPLL0_DPLLSTATUS, OSC32KCTRL_STATUS,
                               CMCC_SR));

   procedure Await (P : Polled; Mask, Value, Limit : Reg; OK : in out Boolean)
     with Always_Terminates,
          Global => (Input  => (GCLK_SYNCBUSY, OSCCTRL_STATUS,
                                OSCCTRL_DFLLSYNC, OSCCTRL_DPLL0_DPLLSYNCBUSY,
                                OSCCTRL_DPLL0_DPLLSTATUS, OSC32KCTRL_STATUS,
                                CMCC_SR),
                     In_Out => SysTick_CSR,
                     Output => (SysTick_RVR, SysTick_CVR)),
          Pre => Limit in 1 .. 2**24 - 1;
   --  Waits until Read (P) and Mask = Value, at most Limit SysTick counts. OK
   --  gets False if that takes longer; if it is False already, nothing waits.

   ----------
   -- Read --
   ----------

   procedure Read (P : Polled; V : out Reg) is
      Byte : Unsigned_8;
   begin
      case P is
         when GCLK_Sync   => V := GCLK_SYNCBUSY;
         when DFLL_Status => V := OSCCTRL_STATUS;
         when DFLL_Sync   => Byte := OSCCTRL_DFLLSYNC; V := Reg (Byte);
         when DPLL_Sync   => V := OSCCTRL_DPLL0_DPLLSYNCBUSY;
         when DPLL_Status => V := OSCCTRL_DPLL0_DPLLSTATUS;
         when XOSC_Status => V := OSC32KCTRL_STATUS;
         when Cache_Status => V := CMCC_SR;
      end case;
   end Read;

   -----------
   -- Await --
   -----------

   procedure Await (P : Polled; Mask, Value, Limit : Reg; OK : in out Boolean)
   is
      Now, Control : Reg;
   begin
      SysTick_CSR := 0;
      SysTick_RVR := Limit;
      SysTick_CVR := 0;          --  also clears COUNTFLAG
      SysTick_CSR := SysTick_CSR_ENABLE or SysTick_CSR_CLKSOURCE;
      --  The processor clock, no interrupt

      if OK then
         OK := False;
         --  The bound of the loop is what ends it if SysTick does not count
         for Turn in Reg range 1 .. 2**24 loop
            Read (P, Now);
            if (Now and Mask) = Value then
               OK := True;
               exit;
            end if;
            Control := SysTick_CSR;
            exit when (Control and SysTick_CSR_COUNTFLAG) /= 0;
         end loop;
      end if;

      SysTick_CSR := 0;
   end Await;

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Result : Status;
   begin
      Setup (Result);
      System.Clock_Status.Current := Result;
   end Initialize;

   -----------
   -- Setup --
   -----------

   procedure Setup (Result : out Status) is
      T       : Reg;
      Half    : Unsigned_16;
      Byte    : Unsigned_8;
      OK      : Boolean := True;
      Crystal : Boolean := Rts_Config.Crystal_32K;
      Ratio   : Reg := Ratio_32;
   begin
      --  Generator 0 is on while the processor runs

      T := GCLK_GENCTRL_0;
      if T = 0 then
         Result := No_Clock_Unit;
         return;
      end if;

      --  1. The DFLL, free running with the values of the factory or with those
      --  that a boot loader has found by means of USB

      Byte := OSCCTRL_DFLLCTRLA;
      OSCCTRL_DFLLCTRLA := (Byte or OSCCTRL_DFLLCTRLA_ENABLE)
        and not OSCCTRL_DFLLCTRLA_ONDEMAND;
      Await (DFLL_Sync, Reg (OSCCTRL_DFLLSYNC_ENABLE), 0, 10 * Ms, OK);
      OSCCTRL_DFLLCTRLB := 0;
      Await (DFLL_Sync, Reg (OSCCTRL_DFLLSYNC_DFLLCTRLB), 0, 10 * Ms, OK);
      Await (DFLL_Status, OSCCTRL_STATUS_DFLLRDY, OSCCTRL_STATUS_DFLLRDY,
             10 * Ms, OK);
      if not OK then
         Result := Failed;
         return;
      end if;

      --  2. A reset of the clock controller puts the processor on the DFLL

      GCLK_CTRLA := GCLK_CTRLA_SWRST;
      Await (GCLK_Sync, GCLK_SYNCBUSY_SWRST, 0, 10 * Ms, OK);

      --  3. The reference of the PLL

      if Crystal then
         OSC32KCTRL_XOSC32K :=
           OSC32KCTRL_XOSC32K_CGM_XT or OSC32KCTRL_XOSC32K_EN1K
           or OSC32KCTRL_XOSC32K_EN32K or OSC32KCTRL_XOSC32K_XTALEN
           or OSC32KCTRL_XOSC32K_ENABLE;
         for Tenth in 1 .. 20 loop
            OK := True;
            Await (XOSC_Status, OSC32KCTRL_STATUS_XOSC32KRDY,
                   OSC32KCTRL_STATUS_XOSC32KRDY, 100 * Ms, OK);
            exit when OK;
         end loop;
         Crystal := OK;
         OK := True;
      end if;

      if Crystal then
         Result := As_Configured;
      else
         Result := (if Rts_Config.Crystal_32K then No_Crystal
                    else As_Configured);
         Ratio := 32 * DPLL_MHz;
         GCLK_GENCTRL_11 := GCLK_GENCTRL_11_SRC_DFLL or GCLK_GENCTRL_11_GENEN
           or 48 * 2**GCLK_GENCTRL_11_DIV_Shift;
         Await (GCLK_Sync, GCLK_SYNCBUSY_GENCTRL11, 0, 10 * Ms, OK);
         GCLK_PCHCTRL_1 := GCLK_PCHCTRL_1_GEN_GCLK11 or GCLK_PCHCTRL_1_CHEN;
      end if;

      --  4. The PLL. LBYPASS because of the erratum "FDPLL Low-Frequency
      --  Input Clock on DPLLn": the lock signal comes and goes.

      OSCCTRL_DPLL0_DPLLCTRLA := 0;
      Await (DPLL_Sync, OSCCTRL_DPLL0_DPLLSYNCBUSY_ENABLE, 0, 10 * Ms, OK);
      OSCCTRL_DPLL0_DPLLRATIO := (Ratio / 32 - 1)
        or (Ratio mod 32) * 2**OSCCTRL_DPLL0_DPLLRATIO_LDRFRAC_Shift;
      Await (DPLL_Sync, OSCCTRL_DPLL0_DPLLSYNCBUSY_DPLLRATIO, 0, 10 * Ms, OK);
      OSCCTRL_DPLL0_DPLLCTRLB := OSCCTRL_DPLL0_DPLLCTRLB_LBYPASS
        or (if Crystal then OSCCTRL_DPLL0_DPLLCTRLB_REFCLK_XOSC32
            else OSCCTRL_DPLL0_DPLLCTRLB_REFCLK_GCLK);
      OSCCTRL_DPLL0_DPLLCTRLA := OSCCTRL_DPLL0_DPLLCTRLA_ENABLE;
      Await (DPLL_Sync, OSCCTRL_DPLL0_DPLLSYNCBUSY_ENABLE, 0, 10 * Ms, OK);
      Await (DPLL_Status, PLL_Ready, PLL_Ready, 100 * Ms, OK);

      if not OK then
         Result := Failed;
         return;
      end if;

      --  5. The flash chooses its wait states itself. The cache starts empty.
      --  It has nothing but flash in it, so DMA needs no care.

      Half := NVMCTRL_CTRLA;
      NVMCTRL_CTRLA := Half or NVMCTRL_CTRLA_AUTOWS;
      CMCC_CTRL := 0;
      Await (Cache_Status, CMCC_SR_CSTS, 0, 10 * Ms, OK);
      CMCC_MAINT0 := CMCC_MAINT0_INVALL;
      CMCC_CTRL := CMCC_CTRL_CEN;

      --  6. The processor

      MCLK_CPUDIV := MCLK_CPUDIV_DIV_DIV1;
      GCLK_GENCTRL_0 := GCLK_GENCTRL_0_SRC_DPLL0 or GCLK_GENCTRL_0_GENEN
        or GCLK_GENCTRL_0_IDC          --  even duty cycle for odd dividers
        or CPU_Div * 2**GCLK_GENCTRL_0_DIV_Shift;
      Await (GCLK_Sync, GCLK_SYNCBUSY_GENCTRL0, 0, 10 * Ms, OK);
      if not OK then
         Result := Failed;
      end if;
   end Setup;

end System.SAMD51_Clocks;
