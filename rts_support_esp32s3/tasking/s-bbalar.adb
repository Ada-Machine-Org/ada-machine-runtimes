--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  SYSTIMER of the ESP32-S3: unit 0, a counter of 52 bits with 16 MHz, and its
--  comparator 0. The interrupt is raised while the counter is at or after the
--  alarm, so a moment that has passed already is no special case.
--  Registers: components/soc/esp32s3/register/soc/systimer_reg.h of ESP-IDF,
--  commit 30aaf64.

with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.BB.Alarm is

   Base : constant := 16#6002_3000#;

   subtype Register is Unsigned_32;

   CONF : Register with Volatile, Import, Address => To_Address (Base);
   UNIT0_OP : Register
     with Volatile, Import, Address => To_Address (Base + 16#04#);
   TARGET0_HI : Register
     with Volatile, Import, Address => To_Address (Base + 16#1C#);
   TARGET0_LO : Register
     with Volatile, Import, Address => To_Address (Base + 16#20#);
   TARGET0_CONF : Register
     with Volatile, Import, Address => To_Address (Base + 16#34#);
   UNIT0_VALUE_HI : Register
     with Volatile, Import, Address => To_Address (Base + 16#40#);
   UNIT0_VALUE_LO : Register
     with Volatile, Import, Address => To_Address (Base + 16#44#);
   COMP0_LOAD : Register
     with Volatile, Import, Address => To_Address (Base + 16#50#);
   INT_ENA : Register
     with Volatile, Import, Address => To_Address (Base + 16#64#);
   INT_CLR : Register
     with Volatile, Import, Address => To_Address (Base + 16#6C#);

   CONF_CLK_EN          : constant := 2 ** 31;
   CONF_UNIT0_WORK_EN   : constant := 2 ** 30;
   CONF_TARGET0_WORK_EN : constant := 2 ** 24;
   OP_UPDATE            : constant := 2 ** 30;
   OP_VALUE_VALID       : constant := 2 ** 29;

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

      CONF         := CONF_CLK_EN or CONF_UNIT0_WORK_EN;
      TARGET0_CONF := 0;   --  one shot, from unit 0
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable is
   begin
      INT_ENA := 1;
   end Enable;

   ----------------
   -- Read_Clock --
   ----------------

   function Read_Clock return System.BB.Time.Time is
      High, Low, Again : Register;
   begin
      --  The registers get the value when software asks for it

      UNIT0_OP := OP_UPDATE;

      for Try in 1 .. 1000 loop
         exit when (UNIT0_OP and OP_VALUE_VALID) /= 0;
      end loop;

      --  An interrupt may have asked again between two of these reads. The
      --  second one that gets the same low part finds a pair that belongs
      --  together.

      Low := UNIT0_VALUE_LO;

      loop
         High  := UNIT0_VALUE_HI;
         Again := UNIT0_VALUE_LO;
         exit when Again = Low;
         Low := Again;
      end loop;

      return System.BB.Time.Time
        (Shift_Left (Unsigned_64 (High and (2 ** 20 - 1)), 32)
           or Unsigned_64 (Low));
   end Read_Clock;

   ---------
   -- Set --
   ---------

   procedure Set (Time : System.BB.Time.Time) is
      T : constant Unsigned_64 :=
        Unsigned_64'Min (Unsigned_64 (Time), Last_Time);
   begin
      CONF       := CONF_CLK_EN or CONF_UNIT0_WORK_EN;
      TARGET0_HI := Register (Shift_Right (T, 32));
      TARGET0_LO := Register (T and 16#FFFF_FFFF#);
      COMP0_LOAD := 1;
      CONF       := CONF_CLK_EN or CONF_UNIT0_WORK_EN or CONF_TARGET0_WORK_EN;
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      CONF    := CONF_CLK_EN or CONF_UNIT0_WORK_EN;
      INT_CLR := 1;
   end Clear;

end System.BB.Alarm;
