--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Interfaces;                 use Interfaces;
with Rts_Config;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.SAMD51_Clocks
  with SPARK_Mode,
       Refined_State => (Hardware => (GCLK_CTRLA, GCLK_SYNCBUSY, GENCTRL_0,
                           GENCTRL_11, PCHCTRL_DPLL0, OSC_STATUS, DFLLCTRLA,
                           DFLLCTRLB, DFLLSYNC, DPLLCTRLA, DPLLRATIO,
                           DPLLCTRLB, DPLLSYNCBUSY, DPLLSTATUS, OSC32K_STATUS,
                           XOSC32K, MCLK_CPUDIV, NVM_CTRLA, CMCC_CTRL,
                           CMCC_SR, CMCC_MAINT0, SYST_CSR, SYST_RVR,
                           SYST_CVR))
is
   use System.Clock_Status;

   subtype Reg is Unsigned_32;

   GCLK_CTRLA    : Unsigned_8 with Volatile, Import,
       Address => To_Address (16#4000_1C00#);
   GCLK_SYNCBUSY : Reg with Volatile, Import,
       Address => To_Address (16#4000_1C04#);
   GENCTRL_0     : Reg with Volatile, Import,
       Address => To_Address (16#4000_1C20#);
   GENCTRL_11    : Reg with Volatile, Import,
       Address => To_Address (16#4000_1C4C#);
   PCHCTRL_DPLL0 : Reg with Volatile, Import,
       Address => To_Address (16#4000_1C84#);
   OSC_STATUS    : Reg with Volatile, Import,
       Address => To_Address (16#4000_1010#);
   DFLLCTRLA     : Unsigned_8 with Volatile, Import,
       Address => To_Address (16#4000_101C#);
   DFLLCTRLB     : Unsigned_8 with Volatile, Import,
       Address => To_Address (16#4000_1020#);
   DFLLSYNC      : Unsigned_8 with Volatile, Import,
       Address => To_Address (16#4000_102C#);
   DPLLCTRLA     : Unsigned_8 with Volatile, Import,
       Address => To_Address (16#4000_1030#);
   DPLLRATIO     : Reg with Volatile, Import,
       Address => To_Address (16#4000_1034#);
   DPLLCTRLB     : Reg with Volatile, Import,
       Address => To_Address (16#4000_1038#);
   DPLLSYNCBUSY  : Reg with Volatile, Import,
       Address => To_Address (16#4000_103C#);
   DPLLSTATUS    : Reg with Volatile, Import,
       Address => To_Address (16#4000_1040#);
   OSC32K_STATUS : Reg with Volatile, Import,
       Address => To_Address (16#4000_140C#);
   XOSC32K       : Unsigned_16 with Volatile, Import,
       Address => To_Address (16#4000_1414#);
   MCLK_CPUDIV   : Unsigned_8 with Volatile, Import,
       Address => To_Address (16#4000_0805#);
   NVM_CTRLA     : Unsigned_16 with Volatile, Import,
       Address => To_Address (16#4100_4000#);
   CMCC_CTRL     : Reg with Volatile, Import,
       Address => To_Address (16#4100_6008#);
   CMCC_SR       : Reg with Volatile, Import,
       Address => To_Address (16#4100_600C#);
   CMCC_MAINT0   : Reg with Volatile, Import,
       Address => To_Address (16#4100_6020#);
   SYST_CSR      : Reg with Volatile, Import,
       Address => To_Address (16#E000_E010#);
   SYST_RVR      : Reg with Volatile, Import,
       Address => To_Address (16#E000_E014#);
   SYST_CVR      : Reg with Volatile, Import,
       Address => To_Address (16#E000_E018#);

   --  Sources of a generator, GENCTRL [3:0]
   From_DFLL  : constant := 6;
   From_DPLL0 : constant := 7;
   GENEN      : constant := 2 ** 8;
   IDC        : constant := 2 ** 9;    --  even duty cycle for odd dividers

   Ms : constant := 120_000;
   --  SysTick counts for a millisecond at the highest clock that a boot loader
   --  can leave; the waits are longer at a lower one

   type Polled is
     (GCLK_Sync, DFLL_Status, DFLL_Sync, DPLL_Sync, DPLL_Status, XOSC_Status,
      Cache_Status);

   procedure Read (P : Polled; V : out Reg)
     with Inline_Always, Always_Terminates,
          Global => (In_Out => (GCLK_SYNCBUSY, OSC_STATUS, DFLLSYNC,
                                DPLLSYNCBUSY, DPLLSTATUS, OSC32K_STATUS,
                                CMCC_SR));

   procedure Await (P : Polled; Mask, Value, Limit : Reg; OK : in out Boolean)
     with Always_Terminates,
          Global => (In_Out => (GCLK_SYNCBUSY, OSC_STATUS, DFLLSYNC,
                                DPLLSYNCBUSY, DPLLSTATUS, OSC32K_STATUS,
                                CMCC_SR, SYST_CSR),
                     Output => (SYST_RVR, SYST_CVR)),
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
         when DFLL_Status => V := OSC_STATUS;
         when DFLL_Sync   => Byte := DFLLSYNC; V := Reg (Byte);
         when DPLL_Sync   => V := DPLLSYNCBUSY;
         when DPLL_Status => V := DPLLSTATUS;
         when XOSC_Status => V := OSC32K_STATUS;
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
      SYST_CSR := 0;
      SYST_RVR := Limit;
      SYST_CVR := 0;             --  also clears COUNTFLAG
      SYST_CSR := 5;             --  processor clock, no interrupt

      if OK then
         OK := False;
         --  The bound of the loop is what ends it if SysTick does not count
         for Turn in Reg range 1 .. 2**24 loop
            Read (P, Now);
            if (Now and Mask) = Value then
               OK := True;
               exit;
            end if;
            Control := SYST_CSR;
            exit when (Control and 2**16) /= 0;
         end loop;
      end if;

      SYST_CSR := 0;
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

      T := GENCTRL_0;
      if T = 0 then
         Result := No_Clock_Unit;
         return;
      end if;

      --  1. The DFLL, free running with the values of the factory or with those
      --  that a boot loader has found by means of USB

      Byte := DFLLCTRLA;
      DFLLCTRLA := (Byte or 2#10#) and not 2#1000_0000#;   --  not on demand
      Await (DFLL_Sync, 2#10#, 0, 10 * Ms, OK);
      DFLLCTRLB := 0;
      Await (DFLL_Sync, 2#100#, 0, 10 * Ms, OK);
      Await (DFLL_Status, 2**8, 2**8, 10 * Ms, OK);
      if not OK then
         Result := Failed;
         return;
      end if;

      --  2. A reset of the clock controller puts the processor on the DFLL

      GCLK_CTRLA := 1;
      Await (GCLK_Sync, 1, 0, 10 * Ms, OK);

      --  3. The reference of the PLL

      if Crystal then
         XOSC32K := 2**13 or 2**4 or 2**3 or 2**2 or 2**1;
         for Tenth in 1 .. 20 loop
            OK := True;
            Await (XOSC_Status, 1, 1, 100 * Ms, OK);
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
         GENCTRL_11 := From_DFLL or GENEN or 48 * 2**16;
         Await (GCLK_Sync, 2**13, 0, 10 * Ms, OK);
         PCHCTRL_DPLL0 := 11 or 2**6;
      end if;

      --  4. The PLL. LBYPASS because of the erratum "FDPLL Low-Frequency
      --  Input Clock on DPLLn": the lock signal comes and goes.

      DPLLCTRLA := 0;
      Await (DPLL_Sync, 2#10#, 0, 10 * Ms, OK);
      DPLLRATIO := (Ratio / 32 - 1) or (Ratio mod 32) * 2**16;
      Await (DPLL_Sync, 2#100#, 0, 10 * Ms, OK);
      DPLLCTRLB := 2**11 or (if Crystal then 2**5 else 0);
      DPLLCTRLA := 2#10#;
      Await (DPLL_Sync, 2#10#, 0, 10 * Ms, OK);
      Await (DPLL_Status, 3, 3, 100 * Ms, OK);

      if not OK then
         Result := Failed;
         return;
      end if;

      --  5. The flash chooses its wait states itself. The cache starts empty.
      --  It has nothing but flash in it, so DMA needs no care.

      Half := NVM_CTRLA;
      NVM_CTRLA := Half or 2**2;
      CMCC_CTRL := 0;
      Await (Cache_Status, 1, 0, 10 * Ms, OK);
      CMCC_MAINT0 := 1;
      CMCC_CTRL := 1;

      --  6. The processor

      MCLK_CPUDIV := 1;
      GENCTRL_0 := From_DPLL0 or GENEN or IDC or CPU_Div * 2**16;
      Await (GCLK_Sync, 2**2, 0, 10 * Ms, OK);
      if not OK then
         Result := Failed;
      end if;
   end Setup;

end System.SAMD51_Clocks;
