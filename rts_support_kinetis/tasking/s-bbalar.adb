--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm on the Periodic Interrupt Timer. Channel 0 counts down
--  without end and is the clock; channel 1 runs once for each alarm. Both
--  count the clock of the buses. No periodic tick. The other channels of the
--  K20, K64 and K66 are free for the application.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;          use Interfaces;
with System.BB.Alarm.Registers;
with System.BB.MCU_Parameters;
with System.Machine_Code; use System.Machine_Code;

package body System.BB.Alarm is

   use Registers;

   ---------------
   -- Interrupt --
   ---------------

   function Interrupt return System.BB.Interrupts.Interrupt_ID is
     (System.BB.MCU_Parameters.Alarm_Interrupt);

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Unused : Unsigned_32;
   begin
      SIM_SCGC6 := SIM_SCGC6 or SIM_SCGC6_PIT;
      Asm ("dsb", Volatile => True);

      Unused := PIT_MCR;
      --  A write to MCR is lost in the first two cycles of the bus clock after
      --  the gate was opened (erratum e7914). A read takes that long.

      PIT_MCR := PIT_MCR_FRZ;
      --  MDIS = 0: the timers have a clock. They stop while a debugger has
      --  stopped the processor.

      PIT_TCTRL0 := 0;
      PIT_TCTRL1 := 0;
      PIT_TFLG1  := PIT_TFLG1_TIF;       --  cleared by writing 1
      PIT_LDVAL0 := Unsigned_32'Last;
      PIT_TCTRL0 := PIT_TCTRL0_TEN;
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable is null;
   --  Set switches the interrupt on

   ----------------
   -- Read_Clock --
   ----------------

   function Read_Clock return Timer_Interval is
     (Timer_Interval (not PIT_CVAL0));

   ---------
   -- Set --
   ---------

   procedure Set (Ticks : Timer_Interval) is
   begin
      PIT_TCTRL1 := 0;
      PIT_TFLG1  := PIT_TFLG1_TIF;
      PIT_LDVAL1 := Unsigned_32'Max (1, Unsigned_32 (Ticks));
      PIT_TCTRL1 := PIT_TCTRL1_TIE or PIT_TCTRL1_TEN;
      --  Starts from PIT_LDVAL1
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      --  Once only: stop it before it comes again

      PIT_TCTRL1 := 0;
      PIT_TFLG1  := PIT_TFLG1_TIF;

      --  The flag has to be gone before the handler returns, or the interrupt
      --  comes a second time

      Asm ("dsb", Volatile => True);
   end Clear;

end System.BB.Alarm;
