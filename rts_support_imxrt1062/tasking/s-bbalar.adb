--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Alarm on one of the two General Purpose Timers. It counts the
--  crystal, 24 MHz, so the clock wraps around after 179 s, and Alarm_Timer
--  leaves the other one to the application. No periodic tick.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;              use Interfaces;
with Rts_Config;
with System.BB.Alarm.Core_Registers;
with System.BB.Alarm.Registers;
with System.BB.Board_Parameters;
with System.Faults;
with System.IMXRT_Temperature;
with System.Machine_Code;     use System.Machine_Code;
with System.Storage_Elements; use System.Storage_Elements;

package body System.BB.Alarm is
   use Core_Registers, Registers;
   use type System.BB.Board_Support.Time.Timer_Interval;
   use type System.BB.Interrupts.Interrupt_ID;

   package Cfg renames Rts_Config.Cfg;
   use type Cfg.Alarm_Timer_Kind;

   On_GPT1 : constant Boolean := Cfg.Alarm_Timer = Cfg.Gpt1;

   IRQ : constant := (if On_GPT1 then 100 else 101);

   --  The fields of both timers are those of GPT1

   CR   : Unsigned_32
     with Volatile_Full_Access, Import,
          Address => To_Address (if On_GPT1 then GPT1_CR else GPT2_CR);
   PR   : Unsigned_32
     with Volatile_Full_Access, Import,
          Address => To_Address (if On_GPT1 then GPT1_PR else GPT2_PR);
   SR   : Unsigned_32
     with Volatile_Full_Access, Import,
          Address => To_Address (if On_GPT1 then GPT1_SR else GPT2_SR);
   IR   : Unsigned_32
     with Volatile_Full_Access, Import,
          Address => To_Address (if On_GPT1 then GPT1_IR else GPT2_IR);
   OCR1 : Unsigned_32
     with Volatile_Full_Access, Import,
          Address => To_Address (if On_GPT1 then GPT1_OCR1 else GPT2_OCR1);
   CNT  : Unsigned_32
     with Volatile_Full_Access, Import,
          Address => To_Address (if On_GPT1 then GPT1_CNT else GPT2_CNT);

   --  Clock gates

   CCGR : Unsigned_32
     with Volatile_Full_Access, Import,
          Address => To_Address (if On_GPT1 then CCM_CCGR1 else CCM_CCGR0);
   Gates : constant Unsigned_32 :=
     (if On_GPT1 then CCM_CCGR1_CG10 + CCM_CCGR1_CG11
      else CCM_CCGR0_CG12 + CCM_CCGR0_CG13);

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
        GPT1_CR_ENMOD                   --  starts at zero
        or GPT1_CR_WAITEN               --  runs while the processor waits
        or GPT1_CR_CLKSRC_Crystal
        or GPT1_CR_FRR                  --  no restart after a compare
        or GPT1_CR_EN_24M;
   begin
      CCGR := CCGR or Gates;
      Asm ("dsb", Volatile => True);

      CR := 0;
      IR := 0;
      SR := GPT1_SR_All;
      PR := 0;
      CR := Control;               --  the source first, then the start
      CR := Control or GPT1_CR_EN;
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable is
   begin
      IR := GPT1_IR_OF1IE;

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
         NVIC_ISPR (IRQ / 32) := 2 ** (IRQ mod 32);
      end if;
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
   begin
      SR := GPT1_SR_OF1;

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
