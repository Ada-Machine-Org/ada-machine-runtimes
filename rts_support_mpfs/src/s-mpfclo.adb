--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
with Interfaces; use Interfaces;
with System.BB.Board_Parameters;
with System.MPFS_Clock.Registers;

package body System.MPFS_Clock
  with SPARK_Mode,
       Refined_State => (Hardware => Registers.SYSREG_RTC_CLOCK_CR)
is
   use Registers;

   package Board renames System.BB.Board_Parameters;

   Divider : constant Unsigned_32 := Board.MHz_Of_Reference;

   pragma Compile_Time_Error
     (Board.MHz_Of_Reference not in 1 .. SYSREG_RTC_CLOCK_CR_PERIOD,
      "Reference_Clock_Hz is out of range");

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Now : Unsigned_32;
   begin
      if Board.Is_PolarFire and then Board.Owns_Chip then
         Now := SYSREG_RTC_CLOCK_CR;

         --  After a reset it is on, with 100 as the divider. The divider may
         --  only change while it is off.

         if (Now and (SYSREG_RTC_CLOCK_CR_ENABLE
                      or SYSREG_RTC_CLOCK_CR_PERIOD))
           /= (Divider or SYSREG_RTC_CLOCK_CR_ENABLE)
         then
            SYSREG_RTC_CLOCK_CR := Now and not SYSREG_RTC_CLOCK_CR_ENABLE;
            SYSREG_RTC_CLOCK_CR := Divider;
            SYSREG_RTC_CLOCK_CR := Divider or SYSREG_RTC_CLOCK_CR_ENABLE;
         end if;
      end if;
   end Initialize;

end System.MPFS_Clock;
