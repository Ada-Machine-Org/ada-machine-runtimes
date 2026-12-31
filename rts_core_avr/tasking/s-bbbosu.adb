--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Support for AVR. All interrupts have the same priority, and
--  each peripheral enables its own.

pragma Restrictions (No_Elaboration_Code);

with System.BB.Alarm;
with System.BB.CPU_Primitives;
with System.Machine_Code; use System.Machine_Code;

package body System.BB.Board_Support is

   ----------------------
   -- Initialize_Board --
   ----------------------

   procedure Initialize_Board is
   begin
      CPU_Primitives.Disable_Interrupts;
      Alarm.Initialize;
   end Initialize_Board;

   ----------
   -- Time --
   ----------

   package body Time is

      function Max_Timer_Interval return Timer_Interval is (2**16 - 1);

      function Read_Clock return BB.Time.Time is
        (BB.Time.Time (Alarm.Read_Clock));

      procedure Set_Alarm (Ticks : Timer_Interval) is
      begin
         Alarm.Set (Ticks);
      end Set_Alarm;

      procedure Install_Alarm_Handler
        (Handler : BB.Interrupts.Interrupt_Handler) is
      begin
         BB.Interrupts.Attach_Handler
           (Handler, Alarm.Interrupt, Interrupt_Priority'Last);
         Alarm.Enable;
      end Install_Alarm_Handler;

      procedure Clear_Alarm_Interrupt is
      begin
         Alarm.Clear;
      end Clear_Alarm_Interrupt;

   end Time;

   ----------------
   -- Interrupts --
   ----------------

   package body Interrupts is

      function Priority_Of_Interrupt
        (Interrupt : System.BB.Interrupts.Interrupt_ID)
         return System.Any_Priority
      is (Interrupt_Priority'Last);

      procedure Install_Interrupt_Handler
        (Interrupt : System.BB.Interrupts.Interrupt_ID;
         Prio      : Interrupt_Priority) is null;

      procedure Set_Current_Priority (Priority : Integer) is null;

      procedure Power_Down is
      begin
         Asm ("sleep", Volatile => True);
      end Power_Down;

   end Interrupts;

   package body Multiprocessors is separate;

end System.BB.Board_Support;
