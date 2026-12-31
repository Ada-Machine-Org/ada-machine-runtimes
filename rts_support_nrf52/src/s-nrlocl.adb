--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.BB.MCU_Parameters;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.NRF52_Low_Clock
  with SPARK_Mode,
       Refined_State =>
         (Hardware => (TASKS_HFCLKSTART, TASKS_LFCLKSTART, TASKS_LFCLKSTOP,
                       EVENTS_HFCLKSTARTED, EVENTS_LFCLKSTARTED, LFCLKSTAT,
                       LFCLKSRC, SYST_CSR, SYST_RVR, SYST_CVR))
is
   package MCU renames System.BB.MCU_Parameters;

   subtype Reg is Unsigned_32;

   TASKS_HFCLKSTART    : Reg with Volatile, Import,
       Address => To_Address (16#4000_0000#);
   TASKS_LFCLKSTART    : Reg with Volatile, Import,
       Address => To_Address (16#4000_0008#);
   TASKS_LFCLKSTOP     : Reg with Volatile, Import,
       Address => To_Address (16#4000_000C#);
   EVENTS_HFCLKSTARTED : Reg with Volatile, Import,
       Address => To_Address (16#4000_0100#);
   EVENTS_LFCLKSTARTED : Reg with Volatile, Import,
       Address => To_Address (16#4000_0104#);
   LFCLKSTAT           : Reg with Volatile, Import,
       Address => To_Address (16#4000_0418#);
   LFCLKSRC            : Reg with Volatile, Import,
       Address => To_Address (16#4000_0518#);
   SYST_CSR            : Reg with Volatile, Import,
       Address => To_Address (16#E000_E010#);
   SYST_RVR            : Reg with Volatile, Import,
       Address => To_Address (16#E000_E014#);
   SYST_CVR            : Reg with Volatile, Import,
       Address => To_Address (16#E000_E018#);

   Running : constant := 2 ** 16;   --  LFCLKSTAT

   type Awaited is (HF_Started, LF_Started, LF_Stopped);

   procedure Await (What : Awaited; Tenths : Positive; OK : out Boolean)
     with Pre => Tenths <= 100, Always_Terminates,
          Global => (In_Out => (EVENTS_HFCLKSTARTED, EVENTS_LFCLKSTARTED,
                                LFCLKSTAT, SYST_CSR),
                     Output => (SYST_RVR, SYST_CVR));
   --  Waits at most this many tenths of a second

   procedure Try (Wanted : Source; OK : out Boolean)
     with Pre => Wanted /= Stopped, Always_Terminates,
          Global => (In_Out => (EVENTS_HFCLKSTARTED, EVENTS_LFCLKSTARTED,
                                LFCLKSTAT, SYST_CSR, LFCLKSRC,
                                TASKS_HFCLKSTART, TASKS_LFCLKSTART),
                     Output => (TASKS_LFCLKSTOP, SYST_RVR, SYST_CVR));

   procedure Pause
     with Always_Terminates,
          Global => (In_Out => SYST_CSR, Output => (SYST_RVR, SYST_CVR));
   --  1/3 ms

   -----------
   -- Pause --
   -----------

   procedure Pause is
      Value : Reg;
   begin
      SYST_CSR := 0;
      SYST_RVR := Main_Clock_Frequency / 3_000 - 1;
      SYST_CVR := 0;
      SYST_CSR := 5;
      for Turn in 1 .. Main_Clock_Frequency / 3_000 loop
         Value := SYST_CSR;
         exit when (Value and 2 ** 16) /= 0;
      end loop;
      SYST_CSR := 0;
   end Pause;

   -----------
   -- Await --
   -----------

   procedure Await (What : Awaited; Tenths : Positive; OK : out Boolean) is
      Value : Reg;
   begin
      SYST_CSR := 0;
      SYST_RVR := Main_Clock_Frequency / 10 - 1;
      SYST_CVR := 0;             --  also clears COUNTFLAG
      SYST_CSR := 5;             --  processor clock, no interrupt
      OK := False;

      for Tenth in 1 .. Tenths loop
         --  COUNTFLAG ends the inner loop after 0.1 s; its bound does if
         --  SysTick does not count

         for Turn in 1 .. Main_Clock_Frequency / 10 loop
            case What is
               when HF_Started =>
                  Value := EVENTS_HFCLKSTARTED;
                  OK := Value /= 0;
               when LF_Started =>
                  Value := EVENTS_LFCLKSTARTED;
                  OK := Value /= 0;
               when LF_Stopped =>
                  Value := LFCLKSTAT;
                  OK := (Value and Running) = 0;
            end case;
            exit when OK;
            Value := SYST_CSR;
            exit when (Value and 2 ** 16) /= 0;
         end loop;
         exit when OK;
      end loop;

      SYST_CSR := 0;
   end Await;

   ---------
   -- Try --
   ---------

   procedure Try (Wanted : Source; OK : out Boolean) is
   begin
      --  The source can only be changed while the clock is stopped, and a boot
      --  loader may have left it running

      TASKS_LFCLKSTOP := 1;
      Await (LF_Stopped, 1, OK);

      --  Anomaly 132 of the nRF52832: the clock may not start again within
      --  about 0.3 ms after it was stopped, also if a reset stopped it

      if MCU.Is_832 then
         Pause;
      end if;

      if Wanted = Synthesized then
         EVENTS_HFCLKSTARTED := 0;
         TASKS_HFCLKSTART := 1;
         Await (HF_Started, 1, OK);
         if not OK then
            return;
         end if;
      end if;

      LFCLKSRC := (case Wanted is
                      when Stopped | RC => 0,
                      when Crystal      => 1,
                      when Synthesized  => 2);
      EVENTS_LFCLKSTARTED := 0;
      TASKS_LFCLKSTART := 1;
      Await (LF_Started, (if Wanted = Crystal then 15 else 1), OK);
      EVENTS_LFCLKSTARTED := 0;
   end Try;

   -----------
   -- Start --
   -----------

   procedure Start (Wanted : Source) is
      Choice : Source := Wanted;
      OK     : Boolean;
   begin
      Try (Choice, OK);

      if not OK and then Choice = Crystal then
         Choice := Synthesized;
         Try (Choice, OK);
      end if;

      if not OK then
         Choice := RC;
         Try (Choice, OK);
      end if;

      Current := (if OK then Choice else Stopped);
   end Start;

end System.NRF52_Low_Clock;
