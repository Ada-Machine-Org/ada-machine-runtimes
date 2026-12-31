--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm on SYSTIMER of the ESP32-C3: counter 0, which counts 16 MHz
--  in 52 bits (8.9 years), and comparator 0.

pragma Restrictions (No_Elaboration_Code);

with Interfaces; use Interfaces;
with System.BB.Alarm.Registers;
with System.Faults;
with System.Interrupt_Lock;

package body System.BB.Alarm is

   use Registers;

   Last : constant := 2 ** 52 - 1;

   Source : constant := 37;

   ---------------
   -- Interrupt --
   ---------------

   function Interrupt return System.BB.Interrupts.Interrupt_ID is (Source + 1);

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Start : System.BB.Time.Time;
      use type System.BB.Time.Time;
   begin
      Clear;
      SYSTIMER_CONF :=
        (SYSTIMER_CONF and not SYSTIMER_CONF_TARGET0_WORK_EN)
        or SYSTIMER_CONF_TIMER_UNIT0_WORK_EN;
      SYSTIMER_TARGET0_CONF := 0;         --  once, compared with counter 0

      Start := Read_Clock;
      for J in 1 .. 1_000 loop
         if Read_Clock /= Start then
            return;
         end if;
      end loop;

      System.Faults.Stop_With ("fault: SYSTIMER does not count");
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable is
   begin
      SYSTIMER_INT_ENA := SYSTIMER_INT_ENA or SYSTIMER_INT_ENA_TARGET0_INT_ENA;
   end Enable;

   ----------------
   -- Read_Clock --
   ----------------

   function Read_Clock return System.BB.Time.Time is
      Before    : System.Interrupt_Lock.Previous;
      Low, High : Unsigned_32;
   begin
      --  The counter is copied to the registers on request. An interrupt
      --  handler that reads the clock would change the copy.

      System.Interrupt_Lock.Acquire (Before);
      SYSTIMER_UNIT0_OP := SYSTIMER_UNIT0_OP_TIMER_UNIT0_UPDATE;
      for J in 1 .. 1_000 loop
         exit when
           (SYSTIMER_UNIT0_OP and SYSTIMER_UNIT0_OP_TIMER_UNIT0_VALUE_VALID)
           /= 0;
      end loop;
      High := SYSTIMER_UNIT0_VALUE_HI;
      Low  := SYSTIMER_UNIT0_VALUE_LO;
      System.Interrupt_Lock.Release (Before);

      return System.BB.Time.Time
        (Shift_Left
           (Unsigned_64
              (High and SYSTIMER_UNIT0_VALUE_HI_TIMER_UNIT0_VALUE_HI), 32)
         or Unsigned_64 (Low));
   end Read_Clock;

   ---------
   -- Set --
   ---------

   procedure Set (Ticks : System.BB.Time.Time) is
      Value : constant Unsigned_64 :=
        Unsigned_64'Min (Unsigned_64 (Ticks), Last);
   begin
      SYSTIMER_CONF := SYSTIMER_CONF and not SYSTIMER_CONF_TARGET0_WORK_EN;
      SYSTIMER_TARGET0_HI := Unsigned_32 (Shift_Right (Value, 32));
      SYSTIMER_TARGET0_LO := Unsigned_32 (Value and 16#FFFF_FFFF#);
      SYSTIMER_COMP0_LOAD := SYSTIMER_COMP0_LOAD_TIMER_COMP0_LOAD;
      SYSTIMER_CONF := SYSTIMER_CONF or SYSTIMER_CONF_TARGET0_WORK_EN;
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      SYSTIMER_CONF    := SYSTIMER_CONF and not SYSTIMER_CONF_TARGET0_WORK_EN;
      SYSTIMER_INT_CLR := SYSTIMER_INT_CLR_TARGET0_INT_CLR;
   end Clear;

end System.BB.Alarm;
