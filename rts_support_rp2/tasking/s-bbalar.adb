--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm on the microsecond timer of RP2040 and RP2350 (TIMER0). It
--  uses alarm 3 and its interrupt; alarms 0 .. 2 are free for the application.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;               use Interfaces;
with System.BB.MCU_Parameters; use System.BB.MCU_Parameters;
with System.BB.Alarm.Registers;

package body System.BB.Alarm is
   use type System.BB.Board_Support.Time.Timer_Interval;

   use Registers;

   Bit : constant Unsigned_32 := TIMER_INTR_ALARM_3;
   --  Alarm 3 in TIMER_ARMED, TIMER_INTR, INTE and INTF

   ---------------
   -- Interrupt --
   ---------------

   function Interrupt return System.BB.Interrupts.Interrupt_ID is
     (Alarm_Interrupt);

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
   begin
      --  The clock set-up has started the counter

      TIMER_ARMED := Bit;
      Clear;
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable is
   begin
      INTE_Set := Bit;
   end Enable;

   ----------------
   -- Read_Clock --
   ----------------

   function Read_Clock return Timer_Interval is
     (Timer_Interval (TIMER_TIMERAWL));

   ---------
   -- Set --
   ---------

   procedure Set (Ticks : Timer_Interval) is
      Now : constant Unsigned_32 := TIMER_TIMERAWL;
   begin
      Clear;
      TIMER_ALARM3 := Now + Unsigned_32 (Ticks);

      --  The alarm compares for equality. If the counter has passed the value
      --  already, it would wait for more than an hour.

      if TIMER_TIMERAWL - Now >= Unsigned_32 (Ticks) then
         TIMER_ARMED := Bit;
         INTF_Set    := Bit;
      end if;
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      INTF_Clear := Bit;
      TIMER_INTR := Bit;
   end Clear;

end System.BB.Alarm;
