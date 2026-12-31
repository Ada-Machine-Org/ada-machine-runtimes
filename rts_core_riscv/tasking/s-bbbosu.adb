------------------------------------------------------------------------------
--                                                                          --
--                  GNAT RUN-TIME LIBRARY (GNARL) COMPONENTS                --
--                                                                          --
--                S Y S T E M . B B . B O A R D _ S U P P O R T             --
--                                                                          --
--                                  B o d y                                 --
--                                                                          --
--        Copyright (C) 1999-2002 Universidad Politecnica de Madrid         --
--             Copyright (C) 2003-2005 The European Space Agency            --
--                     Copyright (C) 2003-2020, AdaCore                     --
--                                                                          --
-- GNAT is free software;  you can  redistribute it  and/or modify it under --
-- terms of the  GNU General Public License as published  by the Free Soft- --
-- ware  Foundation;  either version 3,  or (at your option) any later ver- --
-- sion.  GNAT is distributed in the hope that it will be useful, but WITH- --
-- OUT ANY WARRANTY;  without even the  implied warranty of MERCHANTABILITY --
-- or FITNESS FOR A PARTICULAR PURPOSE.                                     --
--                                                                          --
-- As a special exception under Section 7 of GPL version 3, you are granted --
-- additional permissions described in the GCC Runtime Library Exception,   --
-- version 3.1, as published by the Free Software Foundation.               --
--                                                                          --
-- You should have received a copy of the GNU General Public License and    --
-- a copy of the GCC Runtime Library Exception along with this program;     --
-- see the files COPYING3 and COPYING.RUNTIME respectively.  If not, see    --
-- <http://www.gnu.org/licenses/>.                                          --
--                                                                          --
-- GNAT was originally developed  by the GNAT team at  New York University. --
-- Extensive contributions were provided by Ada Core Technologies Inc.      --
--                                                                          --
-- The port of GNARL to bare board targets was initially developed by the   --
-- Real-Time Systems Group at the Technical University of Madrid.           --
--                                                                          --
------------------------------------------------------------------------------

with System.BB.Alarm;
with System.BB.CPU_Specific;
with System.BB.Interrupt_Controller;
with System.Machine_Code;

package body System.BB.Board_Support is
   use Machine_Code;

   package Controller renames System.BB.Interrupt_Controller;

   procedure Trap_Handler
     with Export, Convention => Asm, External_Name => "__gnat_trap_handler";
   --  Called by trap_handler.S for every interrupt, on the interrupt stack
   --  and with interrupts masked

   ------------------
   -- Trap_Handler --
   ------------------

   procedure Trap_Handler is
      use type CPU_Specific.Register_Word;
   begin
      Controller.Handle
        (CPU_Specific.Mcause and not CPU_Specific.Mcause_Interrupt);
   end Trap_Handler;

   ----------------------
   -- Initialize_Board --
   ----------------------

   procedure Initialize_Board is
   begin
      Controller.Initialize;
      System.BB.Alarm.Initialize;
   end Initialize_Board;

   package body Interrupts is

      -------------------------------
      -- Install_Interrupt_Handler --
      -------------------------------

      procedure Install_Interrupt_Handler
        (Interrupt : System.BB.Interrupts.Interrupt_ID;
         Prio      : Interrupt_Priority)
      is
      begin
         Controller.Enable (Interrupt, Prio);
      end Install_Interrupt_Handler;

      ---------------------------
      -- Priority_Of_Interrupt --
      ---------------------------

      function Priority_Of_Interrupt
        (Interrupt : System.BB.Interrupts.Interrupt_ID)
        return System.Any_Priority
      is (Controller.Priority_Of_Interrupt (Interrupt));

      ----------------
      -- Power_Down --
      ----------------
      procedure Power_Down is
      begin
         Asm ("wfi", Volatile => True);
      end Power_Down;

      --------------------------
      -- Set_Current_Priority --
      --------------------------

      procedure Set_Current_Priority (Priority : Integer) is
      begin
         Controller.Set_Priority_Threshold (Priority);
      end Set_Current_Priority;
   end Interrupts;

   package body Time is

      ----------------
      -- Read_Clock --
      ----------------

      function Read_Clock return BB.Time.Time is (System.BB.Alarm.Read_Clock);

      ---------------
      -- Set_Alarm --
      ---------------

      procedure Set_Alarm (Ticks : BB.Time.Time) is
      begin
         System.BB.Alarm.Set (Ticks);
      end Set_Alarm;

      ---------------------------
      -- Install_Alarm_Handler --
      ---------------------------

      procedure Install_Alarm_Handler
        (Handler : BB.Interrupts.Interrupt_Handler)
      is
      begin
         BB.Interrupts.Attach_Handler
           (Handler, System.BB.Alarm.Interrupt, Interrupt_Priority'Last);
         System.BB.Alarm.Enable;
      end Install_Alarm_Handler;

      ---------------------------
      -- Clear_Alarm_Interrupt --
      ---------------------------

      procedure Clear_Alarm_Interrupt is
      begin
         System.BB.Alarm.Clear;
      end Clear_Alarm_Interrupt;

   end Time;

   package body Multiprocessors is separate;
end System.BB.Board_Support;
