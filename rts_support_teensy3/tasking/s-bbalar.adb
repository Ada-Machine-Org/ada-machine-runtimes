--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm on the Periodic Interrupt Timer. Channel 0 counts down
--  without end and is the clock; channel 1 runs once for each alarm. Both
--  count the clock of the buses. No periodic tick. The other channels of the
--  K20, K64 and K66 are free for the application.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;              use Interfaces;
with System.BB.MCU_Parameters;
with System.Machine_Code;     use System.Machine_Code;
with System.Storage_Elements; use System.Storage_Elements;

package body System.BB.Alarm is

   PIT : constant := 16#4003_7000#;

   MCR    : Unsigned_32
     with Volatile, Import, Address => To_Address (PIT + 16#000#);
   LDVAL0 : Unsigned_32
     with Volatile, Import, Address => To_Address (PIT + 16#100#);
   CVAL0  : Unsigned_32
     with Volatile, Import, Address => To_Address (PIT + 16#104#);
   TCTRL0 : Unsigned_32
     with Volatile, Import, Address => To_Address (PIT + 16#108#);
   LDVAL1 : Unsigned_32
     with Volatile, Import, Address => To_Address (PIT + 16#110#);
   TCTRL1 : Unsigned_32
     with Volatile, Import, Address => To_Address (PIT + 16#118#);
   TFLG1  : Unsigned_32
     with Volatile, Import, Address => To_Address (PIT + 16#11C#);

   FRZ : constant := 2 ** 0;    --  MCR: stops while a debugger has stopped
   TEN : constant := 2 ** 0;    --  TCTRL: runs
   TIE : constant := 2 ** 1;    --  TCTRL: interrupt
   TIF : constant := 2 ** 0;    --  TFLG: cleared by writing 1

   SIM_SCGC6 : Unsigned_32
     with Volatile, Import, Address => To_Address (16#4004_803C#);
   PIT_Gate  : constant := 2 ** 23;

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
      SIM_SCGC6 := SIM_SCGC6 or PIT_Gate;
      Asm ("dsb", Volatile => True);

      Unused := MCR;
      --  A write to MCR is lost in the first two cycles of the bus clock after
      --  the gate was opened (erratum e7914). A read takes that long.

      MCR    := FRZ;       --  MDIS = 0: the timers have a clock
      TCTRL0 := 0;
      TCTRL1 := 0;
      TFLG1  := TIF;
      LDVAL0 := Unsigned_32'Last;
      TCTRL0 := TEN;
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
     (Timer_Interval (not CVAL0));

   ---------
   -- Set --
   ---------

   procedure Set (Ticks : Timer_Interval) is
   begin
      TCTRL1 := 0;
      TFLG1  := TIF;
      LDVAL1 := Unsigned_32'Max (1, Unsigned_32 (Ticks));
      TCTRL1 := TIE or TEN;     --  starts from LDVAL1
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      --  Once only: stop it before it comes again

      TCTRL1 := 0;
      TFLG1  := TIF;

      --  The flag has to be gone before the handler returns, or the interrupt
      --  comes a second time

      Asm ("dsb", Volatile => True);
   end Clear;

end System.BB.Alarm;
