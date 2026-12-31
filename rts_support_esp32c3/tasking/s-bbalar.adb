--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm on SYSTIMER of the ESP32-C3: counter 0, which counts 16 MHz
--  in 52 bits (8.9 years), and comparator 0.
--  Registers: ESP-IDF, commit 30aaf64, soc/systimer_reg.h.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;              use Interfaces;
with System.Faults;
with System.Interrupt_Lock;
with System.Storage_Elements; use System.Storage_Elements;

package body System.BB.Alarm is

   Base : constant := 16#6002_3000#;

   CONF         : Unsigned_32
     with Volatile, Import, Address => To_Address (Base);
   UNIT0_OP     : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 16#04#);
   TARGET0_HI   : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 16#1C#);
   TARGET0_LO   : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 16#20#);
   TARGET0_CONF : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 16#34#);
   UNIT0_HI     : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 16#40#);
   UNIT0_LO     : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 16#44#);
   COMP0_LOAD   : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 16#50#);
   INT_ENA      : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 16#64#);
   INT_CLR      : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 16#6C#);

   Update       : constant := 2 ** 30;    --  UNIT0_OP
   Valid        : constant := 2 ** 29;
   Unit0_Work   : constant := 2 ** 30;    --  CONF
   Target0_Work : constant := 2 ** 24;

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
      CONF := (CONF and not Target0_Work) or Unit0_Work;
      TARGET0_CONF := 0;                  --  once, compared with counter 0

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
      INT_ENA := INT_ENA or 1;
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
      UNIT0_OP := Update;
      for J in 1 .. 1_000 loop
         exit when (UNIT0_OP and Valid) /= 0;
      end loop;
      High := UNIT0_HI;
      Low  := UNIT0_LO;
      System.Interrupt_Lock.Release (Before);

      return System.BB.Time.Time
        (Shift_Left (Unsigned_64 (High and 16#F_FFFF#), 32)
         or Unsigned_64 (Low));
   end Read_Clock;

   ---------
   -- Set --
   ---------

   procedure Set (Ticks : System.BB.Time.Time) is
      Value : constant Unsigned_64 :=
        Unsigned_64'Min (Unsigned_64 (Ticks), Last);
   begin
      CONF := CONF and not Target0_Work;
      TARGET0_HI := Unsigned_32 (Shift_Right (Value, 32));
      TARGET0_LO := Unsigned_32 (Value and 16#FFFF_FFFF#);
      COMP0_LOAD := 1;
      CONF := CONF or Target0_Work;
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      CONF    := CONF and not Target0_Work;
      INT_CLR := 1;
   end Clear;

end System.BB.Alarm;
