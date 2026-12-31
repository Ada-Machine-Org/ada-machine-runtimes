--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Interfaces; use Interfaces;
with Rts_Config;
with System.BB.MCU_Parameters;
with System.SAMD21_Clocks.Core_Registers;
with System.SAMD21_Clocks.Registers;

package body System.SAMD21_Clocks
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.GCLK_CTRL, Registers.GCLK_STATUS, Registers.GCLK_CLKCTRL,
            Registers.GCLK_GENCTRL, Registers.GCLK_GENDIV,
            Registers.SYSCTRL_PCLKSR, Registers.SYSCTRL_XOSC32K,
            Registers.SYSCTRL_OSC8M, Registers.SYSCTRL_DFLLCTRL,
            Registers.SYSCTRL_DFLLVAL, Registers.SYSCTRL_DFLLMUL,
            Registers.NVMCTRL_CTRLB, Registers.OTP4_WORD_1,
            Core_Registers.SysTick_CSR, Core_Registers.SysTick_RVR,
            Core_Registers.SysTick_CVR))
is
   use Core_Registers;
   use Registers;
   use System.Clock_Status;

   subtype Reg is Unsigned_32;

   XOSC32KRDY : Reg renames SYSCTRL_PCLKSR_XOSC32KRDY;
   OSC8MRDY   : Reg renames SYSCTRL_PCLKSR_OSC8MRDY;
   DFLLRDY    : Reg renames SYSCTRL_PCLKSR_DFLLRDY;
   Locked     : constant Reg :=
     SYSCTRL_PCLKSR_DFLLLCKC or SYSCTRL_PCLKSR_DFLLLCKF;
   GCLK_Busy  : constant Reg := Reg (GCLK_STATUS_SYNCBUSY);

   DFLL_Generator : constant Reg := 1;

   Crystal_Settings : constant Unsigned_16 :=
     SYSCTRL_XOSC32K_STARTUP_CYCLE65536 or SYSCTRL_XOSC32K_EN32K
     or SYSCTRL_XOSC32K_XTALEN;

   Never_Calibrated : constant Reg :=
     OTP4_WORD_1_DFLL48M_COARSE_CAL / 2**OTP4_WORD_1_DFLL48M_COARSE_CAL_Shift;
   --  The coarse value of the DFLL, if the factory has not written one

   Ms : constant := 8_000;
   --  SysTick counts for a millisecond. Only the first two waits can happen at
   --  the 48 MHz of a boot loader; they take microseconds.

   type Polled is (GCLK_Sync, Status_Register);

   procedure Read (P : Polled; V : out Reg)
     with Inline_Always, Always_Terminates,
          Global => (Input => (GCLK_STATUS, SYSCTRL_PCLKSR));

   procedure Await (P : Polled; Mask, Value, Limit : Reg; OK : in out Boolean)
     with Always_Terminates,
          Global => (Input  => (GCLK_STATUS, SYSCTRL_PCLKSR),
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
         when GCLK_Sync       => Byte := GCLK_STATUS; V := Reg (Byte);
         when Status_Register => V := SYSCTRL_PCLKSR;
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
      OK      : Boolean := True;
      Crystal : Boolean := Rts_Config.Crystal_32K;
   begin
      --  OSC8M has its calibration, which is never zero

      T := SYSCTRL_OSC8M;
      if T = 0 then
         Result := No_Clock_Unit;
         return;
      end if;

      --  1. The flash: one wait state, which 48 MHz need; writes only by
      --  command (MANW), as the errata recommend

      T := NVMCTRL_CTRLB;
      NVMCTRL_CTRLB := (T and not NVMCTRL_CTRLB_RWS)
        or NVMCTRL_CTRLB_RWS_HALF or NVMCTRL_CTRLB_MANW;

      --  2. OSC8M at 8 MHz, always on. A reset of the clock controller puts
      --  the processor on it.

      T := SYSCTRL_OSC8M;
      SYSCTRL_OSC8M :=
        (T and not (SYSCTRL_OSC8M_PRESC or SYSCTRL_OSC8M_ONDEMAND))
        or SYSCTRL_OSC8M_ENABLE;
      Await (Status_Register, OSC8MRDY, OSC8MRDY, 10 * Ms, OK);
      GCLK_CTRL := GCLK_CTRL_SWRST;
      Await (GCLK_Sync, GCLK_Busy, 0, 10 * Ms, OK);

      --  3. The crystal

      if Crystal then
         SYSCTRL_XOSC32K := Crystal_Settings;
         SYSCTRL_XOSC32K := Crystal_Settings or SYSCTRL_XOSC32K_ENABLE;
         for Second in 1 .. 4 loop
            OK := True;
            Await (Status_Register, XOSC32KRDY, XOSC32KRDY, 1_000 * Ms, OK);
            exit when OK;
         end loop;
         Crystal := OK;
         OK := True;
      end if;

      if Crystal then
         GCLK_GENDIV := DFLL_Generator;         --  undivided
         Await (GCLK_Sync, GCLK_Busy, 0, 10 * Ms, OK);
         GCLK_GENCTRL := DFLL_Generator
           or GCLK_GENCTRL_SRC_XOSC32K or GCLK_GENCTRL_GENEN;
         Await (GCLK_Sync, GCLK_Busy, 0, 10 * Ms, OK);
         GCLK_CLKCTRL := GCLK_CLKCTRL_ID_DFLL48
           or GCLK_CLKCTRL_GEN_GCLK1 or GCLK_CLKCTRL_CLKEN;
         Await (GCLK_Sync, GCLK_Busy, 0, 10 * Ms, OK);
      end if;

      --  4. The DFLL. Before any other access, it must not be on demand
      --  (erratum 9905), and each write needs DFLLRDY.

      SYSCTRL_DFLLCTRL := SYSCTRL_DFLLCTRL_ENABLE;
      Await (Status_Register, DFLLRDY, DFLLRDY, 10 * Ms, OK);

      if Crystal then
         SYSCTRL_DFLLMUL := 31 * 2**SYSCTRL_DFLLMUL_CSTEP_Shift
           or 511 * 2**SYSCTRL_DFLLMUL_FSTEP_Shift
           or System.BB.MCU_Parameters.Multiplier;
         Await (Status_Register, DFLLRDY, DFLLRDY, 10 * Ms, OK);
      end if;

      T := OTP4_WORD_1;
      T := Shift_Right (T, OTP4_WORD_1_DFLL48M_COARSE_CAL_Shift);
      if T = Never_Calibrated then
         T := Never_Calibrated / 2;
      end if;
      SYSCTRL_DFLLVAL := T * 2**SYSCTRL_DFLLVAL_COARSE_Shift or 512;
      Await (Status_Register, DFLLRDY, DFLLRDY, 10 * Ms, OK);

      if Crystal then
         SYSCTRL_DFLLCTRL := SYSCTRL_DFLLCTRL_ENABLE
           or SYSCTRL_DFLLCTRL_MODE          --  follow the reference
           or SYSCTRL_DFLLCTRL_QLDIS or SYSCTRL_DFLLCTRL_WAITLOCK;
         Await (Status_Register, Locked, Locked, 500 * Ms, OK);
         Await (Status_Register, DFLLRDY, DFLLRDY, 10 * Ms, OK);
      end if;

      if not OK then
         Result := Failed;
         return;
      end if;

      --  5. The processor

      GCLK_GENCTRL := 0 or GCLK_GENCTRL_SRC_DFLL48M or GCLK_GENCTRL_GENEN;
      Await (GCLK_Sync, GCLK_Busy, 0, 10 * Ms, OK);
      Result := (if not OK then Failed
                 elsif Rts_Config.Crystal_32K and then not Crystal
                 then No_Crystal
                 else As_Configured);
   end Setup;

end System.SAMD21_Clocks;
