--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
with Interfaces;              use Interfaces;
with System.BB.Board_Parameters;
with System.Storage_Elements; use System.Storage_Elements;

package body System.MPFS_Clock
  with SPARK_Mode,
       Refined_State => (Hardware => RTC_CLOCK_CR)
is
   package Board renames System.BB.Board_Parameters;

   RTC_CLOCK_CR : Unsigned_32
     with Volatile, Import, Async_Readers, Async_Writers, Effective_Writes,
          Address => To_Address (16#2000_200C#);
   --  Bits 11 .. 0 divide the reference clock, bit 16 lets it count

   Enabled : constant := 2 ** 16;
   Divider : constant Unsigned_32 := Board.MHz_Of_Reference;

   pragma Compile_Time_Error
     (Board.MHz_Of_Reference not in 1 .. 4095,
      "Reference_Clock_Hz is out of range");

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Now : Unsigned_32;
   begin
      if Board.Is_PolarFire and then Board.Owns_Chip then
         Now := RTC_CLOCK_CR;

         --  After a reset it is on, with 100 as the divider. The divider may
         --  only change while it is off.

         if (Now and (Enabled + 16#FFF#)) /= (Divider or Enabled) then
            RTC_CLOCK_CR := Now and not Enabled;
            RTC_CLOCK_CR := Divider;
            RTC_CLOCK_CR := Divider or Enabled;
         end if;
      end if;
   end Initialize;

end System.MPFS_Clock;
