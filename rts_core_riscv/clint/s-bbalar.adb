--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm on the CLINT: the clock mtime, which all harts share, and
--  the comparator mtimecmp of this hart
--
--  Derived from s-bbsuti__riscv_clint.adb of AdaCore's bb-runtimes.
--  Copyright (C) 2019-2025 AdaCore.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;              use Interfaces;
with System.BB.Alarm.Registers;
with System.BB.Board_Parameters;
with System.BB.CPU_Specific;
with System.Faults;
with System.Storage_Elements; use System.Storage_Elements;

package body System.BB.Alarm is

   use Registers;

   package Board renames System.BB.Board_Parameters;

   --  Both registers have 64 bits. They are accessed in halves, the low one
   --  first in memory.

   Half : constant := 4;

   Mtime_Low   : Unsigned_32
     with Volatile, Import, Address => To_Address (CLINT_MTIME);
   Mtime_High  : Unsigned_32
     with Volatile, Import, Address => To_Address (CLINT_MTIME + Half);

   Compare : constant :=
     CLINT_MTIMECMP0
     + Board.PLIC_Hart_Id * (CLINT_MTIMECMP1 - CLINT_MTIMECMP0);
   --  The one of this hart

   Compare_Low  : Unsigned_32
     with Volatile, Import, Address => To_Address (Compare);
   Compare_High : Unsigned_32
     with Volatile, Import, Address => To_Address (Compare + Half);

   ---------------
   -- Interrupt --
   ---------------

   function Interrupt return System.BB.Interrupts.Interrupt_ID is
     (Board.PLIC_Nbr_Of_Sources + 1);
   --  As in System.BB.Interrupt_Controller for the PLIC

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Start : Unsigned_32;
   begin
      Clear;

      --  A clock that stands still would let the first delay wait for ever.
      --  The limit is more than one tick even at 1 instruction for each
      --  cycle of a 1.5 GHz clock.

      Start := Mtime_Low;
      for J in 1 .. 100_000 loop
         if Mtime_Low /= Start then
            return;
         end if;
      end loop;

      System.Faults.Stop_With ("fault: mtime does not count");
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable is
   begin
      CPU_Specific.Set_Mie_Bits (CPU_Specific.Mie_MTIE);
   end Enable;

   ----------------
   -- Read_Clock --
   ----------------

   function Read_Clock return System.BB.Time.Time is
      High : constant Unsigned_32 := Mtime_High;
      Low  : Unsigned_32 := Mtime_Low;
      Then_High : constant Unsigned_32 := Mtime_High;
   begin
      --  If the low half has wrapped in between, it is small now and will not
      --  wrap again for more than an hour

      if Then_High /= High then
         Low := Mtime_Low;
      end if;

      return System.BB.Time.Time
        (Shift_Left (Unsigned_64 (Then_High), 32) or Unsigned_64 (Low));
   end Read_Clock;

   ---------
   -- Set --
   ---------

   procedure Set (Ticks : System.BB.Time.Time) is
      Value : constant Unsigned_64 := Unsigned_64 (Ticks);
   begin
      --  No value in between may be earlier than the new alarm

      Compare_Low  := Unsigned_32'Last;
      Compare_High := Unsigned_32 (Shift_Right (Value, 32));
      Compare_Low  := Unsigned_32 (Value and 16#FFFF_FFFF#);
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      Compare_Low  := Unsigned_32'Last;
      Compare_High := Unsigned_32'Last;
   end Clear;

end System.BB.Alarm;
