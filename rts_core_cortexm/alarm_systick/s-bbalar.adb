--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm on SysTick, for chips where every other timer belongs to
--  the application. SysTick counts 24 bits at most, so it runs as a tick of
--  1 kHz, and each tick looks whether the alarm has passed.
--
--  Derived from s-bbbosu__armv7m.adb and s-bbcppr__armv7m.adb of AdaCore's
--  bb-runtimes. Copyright (C) 1999-2002 Universidad Politecnica de Madrid,
--  2003-2006 The European Space Agency, 2003-2025 AdaCore.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;          use Interfaces;
with System.BB.Alarm.Registers;
with System.BB.CPU_Primitives;
with System.BB.Parameters;
with System.BB.Threads.Queues;
with System.Interrupt_Lock;
with System.Machine_Code; use System.Machine_Code;

package body System.BB.Alarm is
   use type System.BB.Board_Support.Time.Timer_Interval;

   use Registers;

   Tick_Period : constant := Parameters.Clock_Frequency / 1000;
   pragma Compile_Time_Error
     (Parameters.Clock_Frequency /= Parameters.Ticks_Per_Second,
      "SysTick counts the clock of the processor");
   pragma Compile_Time_Error
     (Tick_Period not in 1 .. SysTick_RVR_RELOAD + 1,
      "SysTick cannot count a millisecond");

   Max_Alarm_Interval : constant := 2 ** 31 - 1;

   Next_Tick_Time : Timer_Interval := Tick_Period with Volatile;
   --  When SysTick reaches zero next; the high digits of the time

   Alarm_Time : Timer_Interval := Max_Alarm_Interval with Volatile;

   function Is_Top_Level return Boolean;
   --  Whether the code that was interrupted runs at Interrupt_Priority'Last.
   --  On Armv6-M it cannot be interrupted then.

   procedure Sys_Tick_Handler
     with Export, Convention => Asm, External_Name => "__gnat_sys_tick_trap";

   ---------------
   -- Interrupt --
   ---------------

   function Interrupt return System.BB.Interrupts.Interrupt_ID is (-1);

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
   begin
      --  Stop it first: a boot loader may have left it running

      SysTick_CSR := SysTick_CSR_CLKSOURCE;
      SysTick_RVR := Tick_Period - 1;
      SysTick_CVR := 0;
      SysTick_CSR := SysTick_CSR_CLKSOURCE or SysTick_CSR_ENABLE;
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable is
   begin
      SysTick_CSR :=
        SysTick_CSR_CLKSOURCE or SysTick_CSR_ENABLE or SysTick_CSR_TICKINT;
   end Enable;

   ----------------
   -- Read_Clock --
   ----------------

   function Read_Clock return Timer_Interval is
      Before : Interrupt_Lock.Previous;
      Count  : Timer_Interval;
      Result : Timer_Interval;
   begin
      Interrupt_Lock.Acquire (Before);

      --  The counter has to be read before the flag. The other way round, a
      --  reload between the two would go unnoticed, and the time would jump
      --  back by a tick.

      Count := Timer_Interval (SysTick_CVR);

      --  Reading the register clears the flag, so Next_Tick_Time moves on once
      --  for each reload, whoever notices it first.

      if (SysTick_CSR and SysTick_CSR_COUNTFLAG) /= 0 then
         Result := Next_Tick_Time;
         Next_Tick_Time := Result + Tick_Period;
      else
         Result := Next_Tick_Time - Count;
      end if;

      Interrupt_Lock.Release (Before);
      return Result;
   end Read_Clock;

   ---------
   -- Set --
   ---------

   procedure Set (Ticks : Timer_Interval) is
   begin
      Alarm_Time := Read_Clock
        + Timer_Interval'Min (Max_Alarm_Interval, Ticks);

      if Ticks = 0 then
         SCB_ICSR := SCB_ICSR_PENDSTSET;
      end if;
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      SCB_ICSR := SCB_ICSR_PENDSTCLR;
   end Clear;

   ------------------
   -- Is_Top_Level --
   ------------------

   function Is_Top_Level return Boolean is
      Level : Unsigned_32;
   begin
      if Parameters.Is_ARMv6m then
         return False;
      end if;

      Asm ("mrs %0, BASEPRI",
           Outputs  => Unsigned_32'Asm_Output ("=r", Level),
           Volatile => True);
      return Level = 2 ** (8 - Parameters.NVIC_Priority_Bits);
   end Is_Top_Level;

   ----------------------
   -- Sys_Tick_Handler --
   ----------------------

   procedure Sys_Tick_Handler is
      use System.BB.CPU_Primitives;
      Now : Timer_Interval;
   begin
      Disable_Interrupts;

      Now := Read_Clock;

      --  SysTick has the priority of the kernel, which BASEPRI does not mask,
      --  so that it never misses a tick. The alarm has Interrupt_Priority'Last:
      --  while that is the current priority, for example in a protected action
      --  of an object with this ceiling, it has to wait for the next tick.

      if Is_Top_Level then
         Enable_Interrupts (Interrupt_Priority'Last);
         return;
      end if;

      if Alarm_Time - Now > Max_Alarm_Interval or else Alarm_Time = Now then
         Alarm_Time := Now + Max_Alarm_Interval;
         System.BB.Interrupts.Interrupt_Wrapper (Interrupt);

         if Threads.Queues.Context_Switch_Needed then
            Context_Switch;
         end if;
      end if;

      Enable_Interrupts (Threads.Queues.Running_Thread.Active_Priority);
   end Sys_Tick_Handler;

end System.BB.Alarm;
