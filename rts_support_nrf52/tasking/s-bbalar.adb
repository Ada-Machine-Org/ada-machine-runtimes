--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm on RTC2, the real-time counter that Nordic's radio software
--  leaves alone. It runs while the processor sleeps, which SysTick does not.
--  It counts 24 bits at 32768 Hz, so delays end on a grid of 30.5 us. The
--  kernel gets two ticks for each count, because Ada.Real_Time.Time_Unit may
--  not be longer than 20 us (RM D.8).
--
--  Derived from s-bbbosu__nrf52.adb of AdaCore's bb-runtimes. Copyright (C)
--  1999-2002 Universidad Politecnica de Madrid, 2003-2005 The European Space
--  Agency, 2003-2020 AdaCore.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;              use Interfaces;
with Rts_Config;
with System.BB.Parameters;
with System.Interrupt_Lock;
with System.NRF52_Low_Clock;
with System.NRF52_RTC_Counts; use System.NRF52_RTC_Counts;
with System.Storage_Elements; use System.Storage_Elements;

package body System.BB.Alarm is

   package Cfg renames Rts_Config.Cfg;
   use type Cfg.Low_Clock_Kind;

   pragma Compile_Time_Error
     (Parameters.Ticks_Per_Second /= 2 * 32_768,
      "the kernel has to count half counts of the RTC");

   RTC2 : constant := 16#4002_4000#;

   TASKS_START      : Unsigned_32
     with Volatile, Import, Address => To_Address (RTC2 + 16#000#);
   TASKS_STOP       : Unsigned_32
     with Volatile, Import, Address => To_Address (RTC2 + 16#004#);
   TASKS_CLEAR      : Unsigned_32
     with Volatile, Import, Address => To_Address (RTC2 + 16#008#);
   EVENTS_COMPARE_0 : Unsigned_32
     with Volatile, Import, Address => To_Address (RTC2 + 16#140#);
   INTENSET         : Unsigned_32
     with Volatile, Import, Address => To_Address (RTC2 + 16#304#);
   INTENCLR         : Unsigned_32
     with Volatile, Import, Address => To_Address (RTC2 + 16#308#);
   EVTENCLR         : Unsigned_32
     with Volatile, Import, Address => To_Address (RTC2 + 16#348#);
   COUNTER          : Unsigned_32
     with Volatile, Import, Address => To_Address (RTC2 + 16#504#);
   PRESCALER        : Unsigned_32
     with Volatile, Import, Address => To_Address (RTC2 + 16#508#);
   CC_0             : Unsigned_32
     with Volatile, Import, Address => To_Address (RTC2 + 16#540#);

   IRQ : constant := 36;

   NVIC_ISPR1 : Unsigned_32
     with Volatile, Import, Address => To_Address (16#E000_E204#);

   Compare_0 : constant := 2 ** 16;   --  INTENSET, INTENCLR
   All_Bits  : constant := 16#000F_0003#;

   Base : Unsigned_32 := 0 with Volatile;
   Last : Count := 0 with Volatile;
   --  The time at the previous reading is Base + Last

   function Read return Count is (COUNTER and (Modulus - 1)) with Inline;

   ---------------
   -- Interrupt --
   ---------------

   function Interrupt return System.BB.Interrupts.Interrupt_ID is (IRQ);

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      use System.NRF52_Low_Clock;
   begin
      --  The registers of an RTC are only valid while its clock runs

      Start (if    Cfg.Low_Clock = Cfg.Crystal     then Crystal
             elsif Cfg.Low_Clock = Cfg.Synthesized then Synthesized
             else                                       RC);

      TASKS_STOP  := 1;
      INTENCLR    := All_Bits;
      EVTENCLR    := All_Bits;
      PRESCALER   := 0;
      CC_0        := 0;
      TASKS_CLEAR := 1;
      EVENTS_COMPARE_0 := 0;
      TASKS_START := 1;
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable is
   begin
      INTENSET := Compare_0;
   end Enable;

   ----------------
   -- Read_Clock --
   ----------------

   function Read_Clock return Timer_Interval is
      Before : Interrupt_Lock.Previous;
      Now    : Count;
      Result : Unsigned_32;
   begin
      Interrupt_Lock.Acquire (Before);
      Now    := Read;
      Result := Next_Base (Base, Last, Now);
      Base   := Result;
      Last   := Now;
      Interrupt_Lock.Release (Before);
      return Timer_Interval (2 * (Result + Now));
   end Read_Clock;

   ---------
   -- Set --
   ---------

   procedure Set (Ticks : Timer_Interval) is
      Distance : constant Interval := To_Interval (Unsigned_32 (Ticks));
      From     : constant Count := Read;
   begin
      CC_0 := After (From, Distance);

      if Is_Missed (From, Read, Distance) then
         NVIC_ISPR1 := 2 ** (IRQ - 32);
      end if;
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
      Written : Unsigned_32;
      pragma Unreferenced (Written);
   begin
      EVENTS_COMPARE_0 := 0;
      Written := EVENTS_COMPARE_0;
      --  Reading it back waits for the write: the interrupt would else still
      --  be active at the end of the handler, and come again.
   end Clear;

end System.BB.Alarm;
