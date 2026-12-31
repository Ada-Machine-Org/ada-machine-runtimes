--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm on one of the two General Purpose Timers. It counts the
--  crystal, 24 MHz, so the clock wraps around after 179 s, and Alarm_Timer
--  leaves the other one to the application. No periodic tick.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;              use Interfaces;
with Rts_Config;
with System.BB.Board_Parameters;
with System.Faults;
with System.IMXRT_Temperature;
with System.Machine_Code;     use System.Machine_Code;
with System.Storage_Elements; use System.Storage_Elements;

package body System.BB.Alarm is
   use type System.BB.Board_Support.Time.Timer_Interval;
   use type System.BB.Interrupts.Interrupt_ID;

   package Cfg renames Rts_Config.Cfg;
   use type Cfg.Alarm_Timer_Kind;

   On_GPT1 : constant Boolean := Cfg.Alarm_Timer = Cfg.Gpt1;

   GPT  : constant := (if On_GPT1 then 16#401E_C000# else 16#401F_0000#);
   IRQ  : constant := (if On_GPT1 then 100 else 101);

   CR   : Unsigned_32
     with Volatile, Import, Address => To_Address (GPT + 16#00#);
   PR   : Unsigned_32
     with Volatile, Import, Address => To_Address (GPT + 16#04#);
   SR   : Unsigned_32
     with Volatile, Import, Address => To_Address (GPT + 16#08#);
   IR   : Unsigned_32
     with Volatile, Import, Address => To_Address (GPT + 16#0C#);
   OCR1 : Unsigned_32
     with Volatile, Import, Address => To_Address (GPT + 16#10#);
   CNT  : Unsigned_32
     with Volatile, Import, Address => To_Address (GPT + 16#24#);

   CR_EN          : constant := 2 ** 0;
   CR_ENMOD       : constant := 2 ** 1;    --  starts at zero
   CR_WAITEN      : constant := 2 ** 3;    --  runs while the processor waits
   CR_CLK_Crystal : constant := 5 * 2 ** 6;
   CR_FRR         : constant := 2 ** 9;    --  no restart after a compare
   CR_EN_24M      : constant := 2 ** 10;
   OF1            : constant := 2 ** 0;
   All_Flags      : constant := 16#3F#;

   --  Clock gates: GPT1 has CG10 and CG11 of CCGR1, GPT2 has CG12 and CG13 of
   --  CCGR0

   CCGR : Unsigned_32
     with Volatile, Import,
          Address => To_Address (if On_GPT1 then 16#400F_C06C#
                                 else 16#400F_C068#);
   Gates : constant Unsigned_32 := (if On_GPT1 then 2 ** 20 else 2 ** 24) * 15;

   NVIC_ISPR : Unsigned_32
     with Volatile, Import,
          Address => To_Address (16#E000_E200# + 4 * (IRQ / 32));

   procedure Overheated (Id : System.BB.Interrupts.Interrupt_ID)
     with No_Return;
   --  Handler of the temperature sensor

   ---------------
   -- Interrupt --
   ---------------

   function Interrupt return System.BB.Interrupts.Interrupt_ID is (IRQ);

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Control : constant Unsigned_32 :=
        CR_ENMOD or CR_WAITEN or CR_CLK_Crystal or CR_FRR or CR_EN_24M;
   begin
      CCGR := CCGR or Gates;
      Asm ("dsb", Volatile => True);

      CR := 0;
      IR := 0;
      SR := All_Flags;
      PR := 0;
      CR := Control;               --  the source first, then the start
      CR := Control or CR_EN;
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable is
   begin
      IR := OF1;

      if Board_Parameters.Temperature_Limit /= 0 then
         System.BB.Interrupts.Attach_Handler
           (Overheated'Access, System.IMXRT_Temperature.Panic_Interrupt,
            Interrupt_Priority'Last);
      end if;
   end Enable;

   ----------------
   -- Read_Clock --
   ----------------

   function Read_Clock return Timer_Interval is (Timer_Interval (CNT));

   ---------
   -- Set --
   ---------

   procedure Set (Ticks : Timer_Interval) is
      Start : constant Timer_Interval := Read_Clock;
   begin
      OCR1 := Unsigned_32 (Start + Ticks);
      Asm ("dsb", Volatile => True);

      --  The timer compares for equality only. If the moment has passed
      --  before the write arrived, it would come after a turn of the clock.

      if Read_Clock - Start >= Ticks then
         NVIC_ISPR := 2 ** (IRQ mod 32);
      end if;
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      SR := OF1;

      --  The flag has to be gone before the handler returns, or the interrupt
      --  comes a second time

      Asm ("dsb", Volatile => True);
   end Clear;

   ----------------
   -- Overheated --
   ----------------

   procedure Overheated (Id : System.BB.Interrupts.Interrupt_ID) is
   begin
      System.Faults.Handle
        (System.Faults.Word (Id + 16), PC => 0, LR => 0);
   end Overheated;

end System.BB.Alarm;
