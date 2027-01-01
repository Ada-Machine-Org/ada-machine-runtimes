--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  LACT, the fifth timer of timer group 0 of the ESP32: a counter of 64 bits
--  with 2 MHz and one comparator. The interrupt is raised when the counter
--  reaches the alarm, so a moment that has passed already would be missed.
--  Use of the registers as in esp_timer_impl_lac.c of ESP-IDF, commit 30aaf64.

with Interfaces;                 use Interfaces;
with System.BB.Alarm.Registers;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;

package body System.BB.Alarm is

   use Registers;

   subtype Register is Unsigned_32;

   Divider : constant := APB_Hz / Timer_Hz;

   Farthest : constant := 2 ** 50;
   --  How far ahead an alarm may be, in ticks: 17 years. The chip takes one
   --  that is almost 2 ** 64 ahead for one that has passed, and raises the
   --  interrupt at once; the Technical Reference Manual does not say so. QEMU
   --  does the same from about 2 ** 54 on, as it calculates with nanoseconds in 64
   --  bits.

   Config : constant Register :=
     TIMG0_LACTCONFIG_LACT_EN
       or TIMG0_LACTCONFIG_LACT_INCREASE
       or Divider * 2 ** TIMG0_LACTCONFIG_LACT_DIVIDER_Shift
       or TIMG0_LACTCONFIG_LACT_LEVEL_INT_EN;

   ---------------
   -- Interrupt --
   ---------------

   function Interrupt return System.BB.Interrupts.Interrupt_ID is
     (Timer_Source + 1);

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
   begin
      --  The clock of the timer group is on since the reset

      TIMG0_LACTCONFIG := 0;
      TIMG0_LACTLOADLO := 0;
      TIMG0_LACTLOADHI := 0;
      TIMG0_LACTLOAD   := 1;
      TIMG0_LACTCONFIG := Config;
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable is
   begin
      TIMG0_INT_ENA_TIMERS :=
        TIMG0_INT_ENA_TIMERS or TIMG0_INT_ENA_TIMERS_LACT_INT_ENA;
   end Enable;

   ----------------
   -- Read_Clock --
   ----------------

   function Read_Clock return System.BB.Time.Time is
      Before, High, Low, Again : Register;
   begin
      --  The registers get the value a few cycles after software asks for it.
      --  No bit tells when. Either the low part changes, or it is still the
      --  same tick; that is certain after Divider cycles of the APB, and each
      --  read takes more than one.

      Before           := TIMG0_LACTLO;
      TIMG0_LACTUPDATE := 1;

      for Try in 1 .. Divider loop
         Low := TIMG0_LACTLO;
         exit when Low /= Before;
      end loop;

      --  An interrupt may have asked again between two of these reads. The
      --  second one that gets the same low part finds a pair that belongs
      --  together.

      loop
         High  := TIMG0_LACTHI;
         Again := TIMG0_LACTLO;
         exit when Again = Low;
         Low := Again;
      end loop;

      return System.BB.Time.Time
        (Shift_Left (Unsigned_64 (High), 32) or Unsigned_64 (Low));
   end Read_Clock;

   ---------
   -- Set --
   ---------

   procedure Set (Time : System.BB.Time.Time) is
      use type System.BB.Time.Time;

      Now   : System.BB.Time.Time := Read_Clock;
      Later : System.BB.Time.Time := 4;
      Alarm : Unsigned_64         :=
        Unsigned_64'Min (Unsigned_64 (Time), Unsigned_64 (Now + Farthest));
      --  Time'Last stands for "no alarm". One that comes too early does no
      --  harm: the handler finds nothing to wake up and sets the next one.
   begin
      while Later < Timer_Hz loop
         TIMG0_LACTCONFIG  := Config;
         TIMG0_LACTALARMLO := Register (Alarm and 16#FFFF_FFFF#);
         TIMG0_LACTALARMHI := Register (Shift_Right (Alarm, 32));
         TIMG0_LACTCONFIG  := Config or TIMG0_LACTCONFIG_LACT_ALARM_EN;

         Now := Read_Clock;
         exit when Unsigned_64 (Now) < Alarm
           or else
             (TIMG0_INT_RAW_TIMERS and TIMG0_INT_RAW_TIMERS_LACT_INT_RAW) /= 0;

         Alarm := Unsigned_64 (Now + Later);
         Later := Later * 2;
      end loop;
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      TIMG0_LACTCONFIG     := Config;
      TIMG0_INT_CLR_TIMERS := TIMG0_INT_CLR_TIMERS_LACT_INT_CLR;
   end Clear;

end System.BB.Alarm;
