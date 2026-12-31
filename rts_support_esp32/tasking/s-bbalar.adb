--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  LACT, the fifth timer of timer group 0 of the ESP32: a counter of 64 bits
--  with 2 MHz and one comparator. The interrupt is raised when the counter
--  reaches the alarm, so a moment that has passed already would be missed.
--  Registers: components/soc/esp32/register/soc/timer_group_reg.h of ESP-IDF,
--  commit 30aaf64; use of them as in esp_timer_impl_lac.c there.

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.BB.Alarm is

   Base : constant := 16#3FF5_F000#;

   subtype Register is Unsigned_32;

   LACT_CONFIG : Register
     with Volatile, Import, Address => To_Address (Base + 16#70#);
   LACT_LO : Register
     with Volatile, Import, Address => To_Address (Base + 16#78#);
   LACT_HI : Register
     with Volatile, Import, Address => To_Address (Base + 16#7C#);
   LACT_UPDATE : Register
     with Volatile, Import, Address => To_Address (Base + 16#80#);
   LACT_ALARM_LO : Register
     with Volatile, Import, Address => To_Address (Base + 16#84#);
   LACT_ALARM_HI : Register
     with Volatile, Import, Address => To_Address (Base + 16#88#);
   LACT_LOAD_LO : Register
     with Volatile, Import, Address => To_Address (Base + 16#8C#);
   LACT_LOAD_HI : Register
     with Volatile, Import, Address => To_Address (Base + 16#90#);
   LACT_LOAD : Register
     with Volatile, Import, Address => To_Address (Base + 16#94#);
   INT_ENA : Register
     with Volatile, Import, Address => To_Address (Base + 16#98#);
   INT_RAW : Register
     with Volatile, Import, Address => To_Address (Base + 16#9C#);
   INT_CLR : Register
     with Volatile, Import, Address => To_Address (Base + 16#A4#);

   Divider : constant := APB_Hz / Timer_Hz;

   Farthest : constant := 2 ** 50;
   --  How far ahead an alarm may be, in ticks: 17 years. The chip takes one
   --  that is almost 2 ** 64 ahead for one that has passed, and raises the
   --  interrupt at once; the Technical Reference Manual does not say so. QEMU
   --  does the same from about 2 ** 54 on, as it calculates with nanoseconds in 64
   --  bits.

   Config_Alarm : constant := 2 ** 10;
   Config       : constant Register :=
     2 ** 31                       --  runs
       or 2 ** 30                  --  upwards
       or Divider * 2 ** 13
       or 2 ** 11;                 --  interrupt by level
   LACT_Interrupt : constant := 2 ** 3;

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

      LACT_CONFIG  := 0;
      LACT_LOAD_LO := 0;
      LACT_LOAD_HI := 0;
      LACT_LOAD    := 1;
      LACT_CONFIG  := Config;
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable is
   begin
      INT_ENA := INT_ENA or LACT_Interrupt;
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

      Before      := LACT_LO;
      LACT_UPDATE := 1;

      for Try in 1 .. Divider loop
         Low := LACT_LO;
         exit when Low /= Before;
      end loop;

      --  An interrupt may have asked again between two of these reads. The
      --  second one that gets the same low part finds a pair that belongs
      --  together.

      loop
         High  := LACT_HI;
         Again := LACT_LO;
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
         LACT_CONFIG   := Config;
         LACT_ALARM_LO := Register (Alarm and 16#FFFF_FFFF#);
         LACT_ALARM_HI := Register (Shift_Right (Alarm, 32));
         LACT_CONFIG   := Config or Config_Alarm;

         Now := Read_Clock;
         exit when Unsigned_64 (Now) < Alarm
           or else (INT_RAW and LACT_Interrupt) /= 0;

         Alarm := Unsigned_64 (Now + Later);
         Later := Later * 2;
      end loop;
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      LACT_CONFIG := Config;
      INT_CLR     := LACT_Interrupt;
   end Clear;

end System.BB.Alarm;
