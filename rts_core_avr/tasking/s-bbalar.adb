--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

pragma Restrictions (No_Elaboration_Code);

with Interfaces;                use Interfaces;
with Rts_Config;
with System.AVR_Timers;         use System.AVR_Timers;
with System.BB.Parameters;
with System.Counter_Arithmetic;
with System.Machine_Code;       use System.Machine_Code;
with System.Storage_Elements;   use System.Storage_Elements;

package body System.BB.Alarm is

   Prescaler : constant := Rts_Config.Tick_Prescaler;

   Control_A : Unsigned_8
     with Volatile, Import, Address => To_Address (Control_A_Address);
   Control_B : Unsigned_8
     with Volatile, Import, Address => To_Address (Control_B_Address);
   Count     : Unsigned_16
     with Volatile, Import, Address => To_Address (Count_Address);
   Compare   : Unsigned_16
     with Volatile, Import, Address => To_Address (Compare_Address);
   Mask      : Unsigned_8
     with Volatile, Import, Address => To_Address (Mask_Address);
   Flags     : Unsigned_8
     with Volatile, Import, Address => To_Address (Flags_Address);
   --  The compiler writes and reads the two bytes of a 16-bit register in the
   --  order that the processor asks for

   Start : constant Unsigned_8 :=
     (case Prescaler is when 8      => Start_8,
                        when 64     => Start_64,
                        when others => Start_256);

   Margin : constant := 256 / Prescaler + 2;
   --  Steps in which Set surely gets from reading the counter to its last
   --  look at it

   --  A chip with TCA0 starts with its oscillator divided by 6. The fuse OSCCFG
   --  tells whether that is one of 20 or of 16 MHz.

   Clock_Hz   : constant := Parameters.Clock_Frequency;
   Divider_20 : constant := 20_000_000 / Clock_Hz;
   Divider_16 : constant := 16_000_000 / Clock_Hz;

   subtype Divider is Integer range 1 .. 64
     with Static_Predicate =>
       Divider in 1 | 2 | 4 | 6 | 8 | 10 | 12 | 16 | 24 | 32 | 48 | 64;

   Has_20 : constant Boolean :=
     Divider_20 in Divider and then 20_000_000 / Divider_20 = Clock_Hz;
   Has_16 : constant Boolean :=
     Divider_16 in Divider and then 16_000_000 / Divider_16 = Clock_Hz;
   pragma Compile_Time_Error
     (Is_TCA and then not Has_20 and then not Has_16,
      "CPU_Hz has to be 20 or 16 MHz, divided by 1, 2, 4, 6, 8, 10, 12, 16, "
      & "24, 32, 48 or 64");

   procedure Set_Clock_Of_Processor;

   ----------------------------
   -- Set_Clock_Of_Processor --
   ----------------------------

   procedure Set_Clock_Of_Processor is
      Fuse : Unsigned_8
        with Volatile, Import, Address => To_Address (Fuse_Address);

      Is_16 : constant Boolean := (Fuse and Fuse_Mask) = Fuse_16_MHz;

      Division : constant Natural := (if Is_16 then Divider_16 else Divider_20);
   begin
      if not (if Is_16 then Has_16 else Has_20) then
         raise Program_Error with "CPU_Hz does not agree with the fuse OSCCFG";
      end if;

      --  The clock can be written for 4 instructions after the protection is
      --  off

      Asm ("out %0, %2" & ASCII.LF & ASCII.HT & "sts %1, %3",
           Inputs   => [Integer'Asm_Input ("i", Protection_Address),
                        Integer'Asm_Input ("i", Clock_Address),
                        Unsigned_8'Asm_Input ("r", Protection_Key),
                        Unsigned_8'Asm_Input ("r", Clock_Control (Division))],
           Volatile => True);
   end Set_Clock_Of_Processor;

   ---------------
   -- Interrupt --
   ---------------

   function Interrupt return System.BB.Interrupts.Interrupt_ID is (Vector);

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
   begin
      if Is_TCA then
         Set_Clock_Of_Processor;

         Control_B := 0;
         Control_A := Start;
      else
         --  Normal mode, no pins

         Control_A := 0;
         Control_B := Start;
      end if;
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable is
   begin
      Clear;
      Mask := Mask or Match_Bit;
   end Enable;

   ----------------
   -- Read_Clock --
   ----------------

   function Read_Clock return Timer_Interval is (Timer_Interval (Count));

   ---------
   -- Set --
   ---------

   procedure Set (Ticks : Timer_Interval) is
      Start : constant Unsigned_16 := Count;
      Steps : Unsigned_16 := Unsigned_16 (Ticks);
   begin
      Compare := Start + Steps;
      Clear;

      --  The counter may have passed the new value before Clear, or even
      --  before the assignment to Compare. Then nothing would happen until it
      --  comes around again.

      if not Counter_Arithmetic.Is_Ahead (Start, Steps, Now => Count) then
         Steps := Count - Start + Margin;
         Compare := Start + Steps;
      end if;
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      --  Writing 1 clears

      Flags := Match_Bit;
   end Clear;

end System.BB.Alarm;
