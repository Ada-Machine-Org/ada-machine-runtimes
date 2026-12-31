------------------------------------------------------------------------------
--                                                                          --
--                  GNAT RUN-TIME LIBRARY (GNARL) COMPONENTS                --
--                                                                          --
--              SYSTEM.BB.CPU_PRIMITIVES.CONTEXT_SWITCH_TRIGGER             --
--                                                                          --
--                                  B o d y                                 --
--                                                                          --
--        Copyright (C) 1999-2002 Universidad Politecnica de Madrid         --
--             Copyright (C) 2003-2004 The European Space Agency            --
--            Copyright (C) 2005-2019, Free Software Foundation, Inc.       --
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

--  This is the version for Armv8-M with the Main Extension, such as the
--  Cortex-M33. It differs from the common one in the use of the stack limit
--  registers: a task that leaves its stack gets a fault at once and cannot
--  change the memory below.

with Interfaces;

with System.BB.Board_Support;
with System.BB.CPU_Primitives.Registers;
with System.BB.Parameters;
with System.BB.Threads;
with System.Machine_Code; use System.Machine_Code;
with System.Multiprocessors;
with System.Storage_Elements;

package body System.BB.CPU_Primitives.Context_Switch_Trigger is
   use System.BB.CPU_Primitives.Registers;
   use type Interfaces.Unsigned_32;
   use System.Storage_Elements;

   NL : constant String := ASCII.LF & ASCII.HT;
   --  New line separator in Asm templates

   No_Floating_Point : constant Boolean := not System.BB.Parameters.Has_FPU;
   --  Set True iff the FPU should not be used

   Reserve : constant := (if No_Floating_Point then 0 else 72);
   --  The switch stores S16 .. S31 below the stack pointer of the task without
   --  moving it, so the processor does not check these 64 bytes. Eight more,
   --  because the limit registers ignore the three lowest bits.

   Bottom_Offset : constant := 60;
   --  Position of Bottom_Of_Stack in Thread_Descriptor, checked below

   Bottom_Of_Environment_Stack : constant Address;
   pragma Import (Asm, Bottom_Of_Environment_Stack, "__stack_start");

   Interrupt_Stack_Table : array (System.Multiprocessors.CPU) of Address;
   pragma Import (Asm, Interrupt_Stack_Table, "interrupt_stack_table");
   --  The top of the interrupt stack of each processor

   procedure Pend_SV_Handler;
   pragma Machine_Attribute (Pend_SV_Handler, "naked");
   pragma Export (Asm, Pend_SV_Handler, "__gnat_pend_sv_trap");
   --  This assembly routine needs to save and restore registers without
   --  interference. The "naked" machine attribute communicates this to the
   --  compiler.

   -------------------------------
   -- Initialize_Context_Switch --
   -------------------------------

   procedure Initialize_Context_Switch is
      Shape : Threads.Thread_Descriptor with Import;
      pragma Compile_Time_Error
        (Shape.Bottom_Of_Stack'Position /= Bottom_Offset,
         "the position of Bottom_Of_Stack has changed");

      Interrupt_Stack_Bottom : constant Address :=
        Interrupt_Stack_Table (Board_Support.Multiprocessors.Current_CPU)
        - Storage_Offset (Parameters.Interrupt_Stack_Size / 8 * 8);
   begin
      --  The environment task has just moved to its own stack pointer

      Asm ("msr MSPLIM, %0" & NL &
           "msr PSPLIM, %1",
           Inputs   =>
             (Address'Asm_Input ("r", Interrupt_Stack_Bottom),
              Address'Asm_Input
                ("r", Bottom_Of_Environment_Stack'Address
                        + Storage_Offset'(Reserve))),
           Volatile => True);
   end Initialize_Context_Switch;

   ----------------------------
   -- Trigger_Context_Switch --
   ----------------------------

   procedure Trigger_Context_Switch is
   begin
      --  Make pending supervisor call. The context switch will occur when
      --  interrupts are enabled. The call is followed by a data barrier to
      --  ensure the call is set before interrupts are re-enabled.

      SCB_ICSR := SCB_ICSR_PENDSVSET;
      Asm ("dsb", Volatile => True);

      --  The context switch better be pending, as otherwise it means
      --  interrupts were not disabled.

      pragma Assert ((SCB_ICSR and SCB_ICSR_PENDSVSET) /= 0);
   end Trigger_Context_Switch;

   ---------------------
   -- Pend_SV_Handler --
   ---------------------

   procedure Pend_SV_Handler is
   begin
      --  At most one instance of this handler can run at a time, and
      --  interrupts will preserve all state, so interrupts can be left
      --  enabled. Note the invariant that at all times the active context is
      --  in the ("__gnat_running_thread_table"). Only this handler may update
      --  that variable.
      --
      --  The exception is the moment between reading First_Thread and writing
      --  Running_Thread. An interrupt there may wake up the thread that is
      --  being left. It is still the running one then, so no context switch is
      --  requested, and the other thread runs until something else asks for
      --  one: with the idle thread, until the next alarm.

      Asm
        (Template =>
         "ldr  r2, =__gnat_running_thread_table" & NL &
         "mrs  r12, PSP"      & NL & -- Retrieve current PSP
         "ldr  r3, [r2]"      & NL & -- Load address of running context buffer

         --  If floating point is enabled, we may have to save the non-volatile
         --  floating point registers, and save bit 4 of the LR register, as
         --  this will indicate whether the floating point context was saved
         --  or not. The store also completes a lazy save of S0 .. S15.

         (if No_Floating_Point then "" -- No FP context to save
          else
            "tst  lr, #16"            & NL &  -- if FPCA flag was set,
            "itte  eq"                & NL &  -- then
            "vstmdbeq r12!,{s16-s31}" & NL &  --   save FP context below PSP
            "addeq  r12, #1"          & NL &  --   save flag in bit 0 of PSP
            "subne  lr, #16"          & NL) & -- else set FPCA flag in LR

         --  Store R4-R11 and PSP (stored in R12) in the context buffer. The
         --  context buffer is not on the stack.

         "stm  r3, {r4-r12}"  & NL &

         "ldr  r3, =first_thread_table" & NL &
         "cpsid i"            & NL & -- See above
         "ldr  r3, [r3]"      & NL & -- Load address of new context
         "str  r3, [r2]"      & NL & -- Update __gnat_running_thread_table
         "cpsie i"            & NL &

         --  The limit of the new stack; the handler itself uses MSP

         "ldr  r0, [r3, %0]"  & NL & -- Bottom_Of_Stack
         "adds r0, %1"        & NL &
         "msr  PSPLIM, r0"    & NL &

         --  Load R4-R11 and PSP (stored in R12) from the new context buffer

         "ldm  r3, {r4-r12}"  & NL &

         --  If floating point is enabled, check bit 0 of PSP to see if we
         --  need to restore the floating point context.

         (if No_Floating_Point then ""     -- No FP context to restore
          else
            "tst  r12, #1"            & NL &  -- if FPCA was set,
            "itte  ne"                & NL &  -- then
            "subne r12, #1"           & NL &  --   remove flag from PSP
            "vldmiane r12!,{s16-s31}" & NL &  --   Restore FP context
            "addeq lr, #16"           & NL) & -- else clear FPCA flag in LR

         --  Finally, update PSP and perform the exception return

         "msr  PSP, r12" & NL &        -- Update PSP
         "bx   lr",                    -- return to caller
         Inputs   => (Integer'Asm_Input ("i", Bottom_Offset),
                      Integer'Asm_Input ("i", Reserve)),
         Volatile => True);
   end Pend_SV_Handler;

end System.BB.CPU_Primitives.Context_Switch_Trigger;
