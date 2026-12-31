--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.CPU_Primitives for AVR. The switch between two threads and the
--  entry of all interrupts are in interrupts.inc.

pragma Restrictions (No_Elaboration_Code);

with System.BB.Interrupts;
with System.BB.Threads.Queues;
with System.Machine_Code; use System.Machine_Code;

package body System.BB.CPU_Primitives is

   use System.Storage_Elements;

   procedure Switch_Threads
     with Import, Convention => C, External_Name => "__gnat_context_switch";

   procedure Prepare_Stack
     (Top      : Address;
      Code     : Address;
      Argument : Address;
      Buffer   : Address)
     with Import, Convention => C, External_Name => "__gnat_initial_frame";
   --  Writes what Switch_Threads reads when the thread runs first

   procedure Interrupt_Request (Id : Integer)
     with Export, Convention => C, External_Name => "__gnat_irq_handler";

   procedure Thread_Begins
     with Export, Convention => C, External_Name => "__gnat_thread_begins";

   -----------------------
   -- Interrupt_Request --
   -----------------------

   procedure Interrupt_Request (Id : Integer) is
   begin
      System.BB.Interrupts.Interrupt_Wrapper (Id);
   end Interrupt_Request;

   -------------------
   -- Thread_Begins --
   -------------------

   procedure Thread_Begins is
   begin
      Enable_Interrupts (Threads.Queues.Running_Thread.Active_Priority);
   end Thread_Begins;

   --------------------
   -- Context_Switch --
   --------------------

   procedure Context_Switch is
   begin
      Switch_Threads;
   end Context_Switch;

   -----------------
   -- Get_Context --
   -----------------

   function Get_Context
     (Context : Context_Buffer;
      Index   : Context_Id) return Word
   is (Word (To_Integer (Context (Index))));

   -----------------
   -- Set_Context --
   -----------------

   procedure Set_Context
     (Context : in out Context_Buffer;
      Index   : Context_Id;
      Value   : Word) is
   begin
      Context (Index) := To_Address (Integer_Address (Value));
   end Set_Context;

   ------------------------
   -- Initialize_Context --
   ------------------------

   procedure Initialize_Context
     (Buffer          : not null access Context_Buffer;
      Program_Counter : System.Address;
      Argument        : System.Address;
      Stack_Pointer   : System.Address) is
   begin
      --  The main program and the idle loop of another processor are already
      --  running

      if Program_Counter /= Null_Address then
         Prepare_Stack
           (Stack_Pointer, Program_Counter, Argument, Buffer.all'Address);
      end if;
   end Initialize_Context;

   ----------------------
   -- Initialize_Stack --
   ----------------------

   procedure Initialize_Stack
     (Base          : Address;
      Size          : Storage_Elements.Storage_Offset;
      Stack_Pointer : out Address) is
   begin
      --  The stack pointer of an AVR is the address of the next free byte

      Stack_Pointer := Base + (Size - 1);
   end Initialize_Stack;

   ----------------------------
   -- Install_Error_Handlers --
   ----------------------------

   procedure Install_Error_Handlers is null;
   --  An AVR has no traps

   --------------------------
   -- Install_Trap_Handler --
   --------------------------

   procedure Install_Trap_Handler
     (Service_Routine : System.Address;
      Vector          : Vector_Id;
      Synchronous     : Boolean := False) is null;
   --  The vectors are in the flash

   ------------------------
   -- Disable_Interrupts --
   ------------------------

   procedure Disable_Interrupts is
   begin
      Asm ("cli", Clobber => "memory", Volatile => True);
   end Disable_Interrupts;

   -----------------------
   -- Enable_Interrupts --
   -----------------------

   procedure Enable_Interrupts (Level : Integer) is
   begin
      --  All interrupts have one priority, so none of them can interrupt a
      --  handler

      if Level < Interrupt_Priority'First then
         Asm ("sei", Clobber => "memory", Volatile => True);
      end if;
   end Enable_Interrupts;

   --------------------
   -- Initialize_CPU --
   --------------------

   procedure Initialize_CPU is null;

end System.BB.CPU_Primitives;
