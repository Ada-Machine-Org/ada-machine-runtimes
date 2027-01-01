--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.BB.MCU_Parameters;
with System.NRF52_Low_Clock.Core_Registers;
with System.NRF52_Low_Clock.Registers;

package body System.NRF52_Low_Clock
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.CLOCK_TASKS_HFCLKSTART,
            Registers.CLOCK_TASKS_LFCLKSTART,
            Registers.CLOCK_TASKS_LFCLKSTOP,
            Registers.CLOCK_EVENTS_HFCLKSTARTED,
            Registers.CLOCK_EVENTS_LFCLKSTARTED,
            Registers.CLOCK_LFCLKSTAT, Registers.CLOCK_LFCLKSRC,
            Core_Registers.SysTick_CSR, Core_Registers.SysTick_RVR,
            Core_Registers.SysTick_CVR))
is
   use Core_Registers;
   use Registers;

   package MCU renames System.BB.MCU_Parameters;

   subtype Reg is Unsigned_32;

   SysTick_Start : constant Reg := SysTick_CSR_ENABLE or SysTick_CSR_CLKSOURCE;
   --  The clock of the processor, no interrupt

   type Awaited is (HF_Started, LF_Started, LF_Stopped);

   procedure Await (What : Awaited; Tenths : Positive; OK : out Boolean)
     with Pre => Tenths <= 100, Always_Terminates,
          Global => (In_Out => (CLOCK_EVENTS_HFCLKSTARTED,
                                CLOCK_EVENTS_LFCLKSTARTED,
                                CLOCK_LFCLKSTAT, SysTick_CSR),
                     Output => (SysTick_RVR, SysTick_CVR));
   --  Waits at most this many tenths of a second

   procedure Try (Wanted : Source; OK : out Boolean)
     with Pre => Wanted /= Stopped, Always_Terminates,
          Global => (In_Out => (CLOCK_EVENTS_HFCLKSTARTED,
                                CLOCK_EVENTS_LFCLKSTARTED,
                                CLOCK_LFCLKSTAT, SysTick_CSR, CLOCK_LFCLKSRC,
                                CLOCK_TASKS_HFCLKSTART,
                                CLOCK_TASKS_LFCLKSTART),
                     Output => (CLOCK_TASKS_LFCLKSTOP,
                                SysTick_RVR, SysTick_CVR));

   procedure Pause
     with Always_Terminates,
          Global => (In_Out => SysTick_CSR,
                     Output => (SysTick_RVR, SysTick_CVR));
   --  1/3 ms

   -----------
   -- Pause --
   -----------

   procedure Pause is
      Value : Reg;
   begin
      SysTick_CSR := 0;
      SysTick_RVR := Main_Clock_Frequency / 3_000 - 1;
      SysTick_CVR := 0;
      SysTick_CSR := SysTick_Start;
      for Turn in 1 .. Main_Clock_Frequency / 3_000 loop
         Value := SysTick_CSR;
         exit when (Value and SysTick_CSR_COUNTFLAG) /= 0;
      end loop;
      SysTick_CSR := 0;
   end Pause;

   -----------
   -- Await --
   -----------

   procedure Await (What : Awaited; Tenths : Positive; OK : out Boolean) is
      Value : Reg;
   begin
      SysTick_CSR := 0;
      SysTick_RVR := Main_Clock_Frequency / 10 - 1;
      SysTick_CVR := 0;             --  also clears COUNTFLAG
      SysTick_CSR := SysTick_Start;
      OK := False;

      for Tenth in 1 .. Tenths loop
         --  COUNTFLAG ends the inner loop after 0.1 s; its bound does if
         --  SysTick does not count

         for Turn in 1 .. Main_Clock_Frequency / 10 loop
            case What is
               when HF_Started =>
                  Value := CLOCK_EVENTS_HFCLKSTARTED;
                  OK := Value /= 0;
               when LF_Started =>
                  Value := CLOCK_EVENTS_LFCLKSTARTED;
                  OK := Value /= 0;
               when LF_Stopped =>
                  Value := CLOCK_LFCLKSTAT;
                  OK := (Value and CLOCK_LFCLKSTAT_STATE) = 0;
            end case;
            exit when OK;
            Value := SysTick_CSR;
            exit when (Value and SysTick_CSR_COUNTFLAG) /= 0;
         end loop;
         exit when OK;
      end loop;

      SysTick_CSR := 0;
   end Await;

   ---------
   -- Try --
   ---------

   procedure Try (Wanted : Source; OK : out Boolean) is
   begin
      --  The source can only be changed while the clock is stopped, and a boot
      --  loader may have left it running

      CLOCK_TASKS_LFCLKSTOP := CLOCK_TASKS_LFCLKSTOP_Trigger;
      Await (LF_Stopped, 1, OK);

      --  Anomaly 132 of the nRF52832: the clock may not start again within
      --  about 0.3 ms after it was stopped, also if a reset stopped it

      if MCU.Is_832 then
         Pause;
      end if;

      if Wanted = Synthesized then
         CLOCK_EVENTS_HFCLKSTARTED := 0;
         CLOCK_TASKS_HFCLKSTART := CLOCK_TASKS_HFCLKSTART_Trigger;
         Await (HF_Started, 1, OK);
         if not OK then
            return;
         end if;
      end if;

      CLOCK_LFCLKSRC := (case Wanted is
                            when Stopped | RC => CLOCK_LFCLKSRC_SRC_RC,
                            when Crystal      => CLOCK_LFCLKSRC_SRC_Xtal,
                            when Synthesized  => CLOCK_LFCLKSRC_SRC_Synth);
      CLOCK_EVENTS_LFCLKSTARTED := 0;
      CLOCK_TASKS_LFCLKSTART := CLOCK_TASKS_LFCLKSTART_Trigger;
      Await (LF_Started, (if Wanted = Crystal then 15 else 1), OK);
      CLOCK_EVENTS_LFCLKSTARTED := 0;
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
