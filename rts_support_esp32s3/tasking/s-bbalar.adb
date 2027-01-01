--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  SYSTIMER of the ESP32-S3: unit 0, a counter of 52 bits with 16 MHz, and its
--  comparator 0. The interrupt is raised while the counter is at or after the
--  alarm, so a moment that has passed already is no special case.

with Interfaces; use Interfaces;
with System.BB.Alarm.Registers;
with System.BB.Board_Parameters;

package body System.BB.Alarm is

   use Registers;

   subtype Register is Unsigned_32;

   Runs : constant Register :=
     SYSTIMER_CONF_CLK_EN or SYSTIMER_CONF_TIMER_UNIT0_WORK_EN;
   --  Clock and unit 0

   Last_Time : constant := 2 ** 52 - 1;
   --  After 8.9 years

   ---------------
   -- Interrupt --
   ---------------

   function Interrupt return System.BB.Interrupts.Interrupt_ID is
     (System.BB.Board_Parameters.Timer_Source + 1);

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
   begin
      --  Unit 0 runs since the reset. The bits that would stop it while a
      --  debugger holds a processor stay 0, so the time is right after that.

      SYSTIMER_CONF         := Runs;
      SYSTIMER_TARGET0_CONF := 0;   --  one shot, from unit 0
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable is
   begin
      SYSTIMER_INT_ENA := SYSTIMER_INT_ENA_TARGET0_INT_ENA;
   end Enable;

   ----------------
   -- Read_Clock --
   ----------------

   function Read_Clock return System.BB.Time.Time is
      High, Low, Again : Register;
   begin
      --  The registers get the value when software asks for it

      SYSTIMER_UNIT0_OP := SYSTIMER_UNIT0_OP_TIMER_UNIT0_UPDATE;

      for Try in 1 .. 1000 loop
         exit when
           (SYSTIMER_UNIT0_OP and SYSTIMER_UNIT0_OP_TIMER_UNIT0_VALUE_VALID)
             /= 0;
      end loop;

      --  An interrupt may have asked again between two of these reads. The
      --  second one that gets the same low part finds a pair that belongs
      --  together.

      Low := SYSTIMER_UNIT0_VALUE_LO;

      loop
         High  := SYSTIMER_UNIT0_VALUE_HI;
         Again := SYSTIMER_UNIT0_VALUE_LO;
         exit when Again = Low;
         Low := Again;
      end loop;

      return System.BB.Time.Time
        (Shift_Left
           (Unsigned_64
              (High and SYSTIMER_UNIT0_VALUE_HI_TIMER_UNIT0_VALUE_HI), 32)
           or Unsigned_64 (Low));
   end Read_Clock;

   ---------
   -- Set --
   ---------

   procedure Set (Time : System.BB.Time.Time) is
      T : constant Unsigned_64 :=
        Unsigned_64'Min (Unsigned_64 (Time), Last_Time);
   begin
      SYSTIMER_CONF       := Runs;
      SYSTIMER_TARGET0_HI := Register (Shift_Right (T, 32));
      SYSTIMER_TARGET0_LO := Register (T and 16#FFFF_FFFF#);
      SYSTIMER_COMP0_LOAD := SYSTIMER_COMP0_LOAD_TIMER_COMP0_LOAD;
      SYSTIMER_CONF       := Runs or SYSTIMER_CONF_TARGET0_WORK_EN;
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      SYSTIMER_CONF    := Runs;
      SYSTIMER_INT_CLR := SYSTIMER_INT_CLR_TARGET0_INT_CLR;
   end Clear;

end System.BB.Alarm;
