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
      OSCCFG : Unsigned_8
        with Volatile, Import, Address => To_Address (16#1282#);
      --  FUSE; bits 1 .. 0 are 1 for 16 MHz, 2 for 20 MHz

      Is_16 : constant Boolean := (OSCCFG and 3) = 1;

      Division : constant Natural := (if Is_16 then Divider_16 else Divider_20);

      MCLKCTRLB : constant Unsigned_8 :=
        (case Division is
            when 1      => 0,
            when 2      => 16#0# * 2 + 1,
            when 4      => 16#1# * 2 + 1,
            when 8      => 16#2# * 2 + 1,
            when 16     => 16#3# * 2 + 1,
            when 32     => 16#4# * 2 + 1,
            when 64     => 16#5# * 2 + 1,
            when 6      => 16#8# * 2 + 1,
            when 10     => 16#9# * 2 + 1,
            when 12     => 16#A# * 2 + 1,
            when 24     => 16#B# * 2 + 1,
            when others => 16#C# * 2 + 1);
      --  PDIV and PEN
   begin
      if not (if Is_16 then Has_16 else Has_20) then
         raise Program_Error with "CPU_Hz does not agree with the fuse OSCCFG";
      end if;

      --  CLKCTRL.MCLKCTRLB can be written for 4 instructions after CCP

      Asm ("out 0x34, %0" & ASCII.LF & ASCII.HT & "sts 0x0061, %1",
           Inputs   => [Unsigned_8'Asm_Input ("r", 16#D8#),
                        Unsigned_8'Asm_Input ("r", MCLKCTRLB)],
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

         --  CLKSEL and ENABLE

         Control_B := 0;
         Control_A :=
           (case Prescaler is when 8      => 3 * 2 + 1,
                              when 64     => 5 * 2 + 1,
                              when others => 6 * 2 + 1);
      else
         --  Normal mode, no pins; CS

         Control_A := 0;
         Control_B :=
           (case Prescaler is when 8      => 2,
                              when 64     => 3,
                              when others => 4);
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
