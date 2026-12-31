--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm on the microsecond timer of RP2040 and RP2350 (TIMER0). It
--  uses alarm 3 and its interrupt; alarms 0 .. 2 are free for the application.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;               use Interfaces;
with System.BB.MCU_Parameters; use System.BB.MCU_Parameters;
with System.Storage_Elements;  use System.Storage_Elements;

package body System.BB.Alarm is
   use type System.BB.Board_Support.Time.Timer_Interval;

   Set_Alias   : constant := 16#2000#;
   Clear_Alias : constant := 16#3000#;
   --  Writing there sets or clears single bits of a register. Another
   --  interrupt may use the other alarms at the same time.

   Alarm_3     : Unsigned_32 with Volatile, Import,
       Address => To_Address (Timer_Base + 16#1C#);
   Armed       : Unsigned_32 with Volatile, Import,
       Address => To_Address (Timer_Base + 16#20#);
   Count       : Unsigned_32 with Volatile, Import,
       Address => To_Address (Timer_Base + 16#28#);
   Raised      : Unsigned_32 with Volatile, Import,
       Address => To_Address (Timer_Base + INTR);
   Enable_Set  : Unsigned_32 with Volatile, Import,
       Address => To_Address (Timer_Base + INTE + Set_Alias);
   Force_Set   : Unsigned_32 with Volatile, Import,
       Address => To_Address (Timer_Base + INTF + Set_Alias);
   Force_Clear : Unsigned_32 with Volatile, Import,
       Address => To_Address (Timer_Base + INTF + Clear_Alias);

   Bit : constant := 2 ** 3;
   --  Alarm 3 in Armed, Raised, INTE and INTF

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

      Armed := Bit;
      Clear;
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable is
   begin
      Enable_Set := Bit;
   end Enable;

   ----------------
   -- Read_Clock --
   ----------------

   function Read_Clock return Timer_Interval is (Timer_Interval (Count));

   ---------
   -- Set --
   ---------

   procedure Set (Ticks : Timer_Interval) is
      Now : constant Unsigned_32 := Count;
   begin
      Clear;
      Alarm_3 := Now + Unsigned_32 (Ticks);

      --  The alarm compares for equality. If the counter has passed the value
      --  already, it would wait for more than an hour.

      if Count - Now >= Unsigned_32 (Ticks) then
         Armed     := Bit;
         Force_Set := Bit;
      end if;
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      Force_Clear := Bit;
      Raised      := Bit;
   end Clear;

end System.BB.Alarm;
