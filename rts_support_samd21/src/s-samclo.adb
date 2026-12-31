--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Interfaces;               use Interfaces;
with Rts_Config;
with System.BB.MCU_Parameters;
with System.Storage_Elements;  use System.Storage_Elements;

package body System.SAMD21_Clocks
  with SPARK_Mode,
       Refined_State => (Hardware => (GCLK_CTRL, GCLK_STATUS, GCLK_CLKCTRL,
                           GCLK_GENCTRL, GCLK_GENDIV, PCLKSR, XOSC32K, OSC8M,
                           DFLLCTRL, DFLLVAL, DFLLMUL, NVM_CTRLB, OTP4_1,
                           SYST_CSR, SYST_RVR, SYST_CVR))
is
   use System.Clock_Status;

   subtype Reg is Unsigned_32;

   GCLK_CTRL    : Unsigned_8 with Volatile, Import,
       Address => To_Address (16#4000_0C00#);
   GCLK_STATUS  : Unsigned_8 with Volatile, Import,
       Address => To_Address (16#4000_0C01#);
   GCLK_CLKCTRL : Unsigned_16 with Volatile, Import,
       Address => To_Address (16#4000_0C02#);
   GCLK_GENCTRL : Reg with Volatile, Import,
       Address => To_Address (16#4000_0C04#);
   GCLK_GENDIV  : Reg with Volatile, Import,
       Address => To_Address (16#4000_0C08#);
   PCLKSR       : Reg with Volatile, Import,
       Address => To_Address (16#4000_080C#);
   XOSC32K      : Unsigned_16 with Volatile, Import,
       Address => To_Address (16#4000_0814#);
   OSC8M        : Reg with Volatile, Import,
       Address => To_Address (16#4000_0820#);
   DFLLCTRL     : Unsigned_16 with Volatile, Import,
       Address => To_Address (16#4000_0824#);
   DFLLVAL      : Reg with Volatile, Import,
       Address => To_Address (16#4000_0828#);
   DFLLMUL      : Reg with Volatile, Import,
       Address => To_Address (16#4000_082C#);
   NVM_CTRLB    : Reg with Volatile, Import,
       Address => To_Address (16#4100_4004#);
   OTP4_1       : Reg with Volatile, Import,
       Address => To_Address (16#0080_6024#);
   --  Values of the factory; bits 31 .. 26 are for the DFLL

   SYST_CSR     : Reg with Volatile, Import,
       Address => To_Address (16#E000_E010#);
   SYST_RVR     : Reg with Volatile, Import,
       Address => To_Address (16#E000_E014#);
   SYST_CVR     : Reg with Volatile, Import,
       Address => To_Address (16#E000_E018#);

   --  PCLKSR
   XOSC32KRDY : constant := 2 ** 1;
   OSC8MRDY   : constant := 2 ** 3;
   DFLLRDY    : constant := 2 ** 4;
   DFLLLCKF   : constant := 2 ** 6;
   DFLLLCKC   : constant := 2 ** 7;

   --  Sources of a generator, GENCTRL [12:8]
   From_XOSC32K : constant := 5 * 2 ** 8;
   From_DFLL    : constant := 7 * 2 ** 8;
   GENEN        : constant := 2 ** 16;

   --  DFLLCTRL
   ENABLE   : constant := 2 ** 1;
   MODE     : constant := 2 ** 2;     --  follow the reference
   QLDIS    : constant := 2 ** 9;
   WAITLOCK : constant := 2 ** 11;

   Ms : constant := 8_000;
   --  SysTick counts for a millisecond. Only the first two waits can happen at
   --  the 48 MHz of a boot loader; they take microseconds.

   type Polled is (GCLK_Sync, Status_Register);

   procedure Read (P : Polled; V : out Reg)
     with Inline_Always, Always_Terminates,
          Global => (In_Out => (GCLK_STATUS, PCLKSR));

   procedure Await (P : Polled; Mask, Value, Limit : Reg; OK : in out Boolean)
     with Always_Terminates,
          Global => (In_Out => (GCLK_STATUS, PCLKSR, SYST_CSR),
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
         when GCLK_Sync       => Byte := GCLK_STATUS; V := Reg (Byte);
         when Status_Register => V := PCLKSR;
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
      OK      : Boolean := True;
      Crystal : Boolean := Rts_Config.Crystal_32K;
   begin
      --  OSC8M has its calibration, which is never zero

      T := OSC8M;
      if T = 0 then
         Result := No_Clock_Unit;
         return;
      end if;

      --  1. The flash: one wait state, which 48 MHz need; writes only by
      --  command (MANW), as the errata recommend

      T := NVM_CTRLB;
      NVM_CTRLB := (T and not 16#1E#) or 2**1 or 2**7;

      --  2. OSC8M at 8 MHz, always on. A reset of the clock controller puts
      --  the processor on it.

      T := OSC8M;
      OSC8M := (T and not (3 * 2**8 or 2**7)) or 2**1;
      Await (Status_Register, OSC8MRDY, OSC8MRDY, 10 * Ms, OK);
      GCLK_CTRL := 1;
      Await (GCLK_Sync, 2**7, 0, 10 * Ms, OK);

      --  3. The crystal

      if Crystal then
         XOSC32K := 6 * 2**8 or 2**3 or 2**2;
         XOSC32K := 6 * 2**8 or 2**3 or 2**2 or 2**1;
         for Second in 1 .. 4 loop
            OK := True;
            Await (Status_Register, XOSC32KRDY, XOSC32KRDY, 1_000 * Ms, OK);
            exit when OK;
         end loop;
         Crystal := OK;
         OK := True;
      end if;

      if Crystal then
         GCLK_GENDIV := 1;                      --  generator 1, undivided
         Await (GCLK_Sync, 2**7, 0, 10 * Ms, OK);
         GCLK_GENCTRL := 1 or From_XOSC32K or GENEN;
         Await (GCLK_Sync, 2**7, 0, 10 * Ms, OK);
         GCLK_CLKCTRL := 2**14 or 1 * 2**8;     --  generator 1 to the DFLL
         Await (GCLK_Sync, 2**7, 0, 10 * Ms, OK);
      end if;

      --  4. The DFLL. Before any other access, it must not be on demand
      --  (erratum 9905), and each write needs DFLLRDY.

      DFLLCTRL := ENABLE;
      Await (Status_Register, DFLLRDY, DFLLRDY, 10 * Ms, OK);

      if Crystal then
         DFLLMUL := 31 * 2**26 or 511 * 2**16
           or System.BB.MCU_Parameters.Multiplier;
         Await (Status_Register, DFLLRDY, DFLLRDY, 10 * Ms, OK);
      end if;

      T := OTP4_1;
      T := Shift_Right (T, 26);
      if T = 16#3F# then
         T := 16#1F#;                           --  never calibrated
      end if;
      DFLLVAL := T * 2**10 or 512;
      Await (Status_Register, DFLLRDY, DFLLRDY, 10 * Ms, OK);

      if Crystal then
         DFLLCTRL := ENABLE or MODE or QLDIS or WAITLOCK;
         Await (Status_Register, DFLLLCKC or DFLLLCKF, DFLLLCKC or DFLLLCKF,
                500 * Ms, OK);
         Await (Status_Register, DFLLRDY, DFLLRDY, 10 * Ms, OK);
      end if;

      if not OK then
         Result := Failed;
         return;
      end if;

      --  5. The processor

      GCLK_GENCTRL := 0 or From_DFLL or GENEN;
      Await (GCLK_Sync, 2**7, 0, 10 * Ms, OK);
      Result := (if not OK then Failed
                 elsif Rts_Config.Crystal_32K and then not Crystal
                 then No_Crystal
                 else As_Configured);
   end Setup;

end System.SAMD21_Clocks;
