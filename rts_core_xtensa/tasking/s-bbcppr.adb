--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.CPU_Primitives for Xtensa. The context switch is in
--  context_switch.S, the interrupt entry in trap.S; both exist for the
--  windowed and the call0 ABI.

pragma Restrictions (No_Elaboration_Code);

with System.BB.CPU_Specific;
with System.BB.Threads;
with System.BB.Threads.Queues;
with System.Machine_Code;  use System.Machine_Code;
with System.Multiprocessors;
with System.Xtensa_Levels;

package body System.BB.CPU_Primitives is

   use System.BB.Threads.Queues;

   procedure Switch (Running, First : Address)
     with Import, Convention => C, External_Name => "__gnat_context_switch";
   --  See context_switch.S. Both are the address of a Thread_Id.

   procedure Interrupt_Epilogue
     with Export, Convention => C, External_Name => "__gnat_irq_epilogue";
   --  Called by trap.S after the outermost interrupt, with interrupts masked,
   --  on the stack of the interrupted task

   procedure Unmask_New_Thread
     with Export, Convention => C, External_Name => "__gnat_thread_unmask";
   --  The first thing a new thread does

   procedure Set_Level (Level : Word) with Inline;
   --  Masks the interrupts up to this level

   --------------------
   -- Context_Switch --
   --------------------

   procedure Context_Switch is
   begin
      Switch (Running_Thread_Table (Multiprocessors.CPU'First)'Address,
              First_Thread_Table (Multiprocessors.CPU'First)'Address);
   end Context_Switch;

   ------------------------
   -- Disable_Interrupts --
   ------------------------

   procedure Disable_Interrupts is
   begin
      Asm ("rsil a8, %0",
           Inputs   => Integer'Asm_Input
                         ("i", System.Xtensa_Levels.Highest_Level),
           Clobber  => "a8,memory",
           Volatile => True);
   end Disable_Interrupts;

   -----------------------
   -- Enable_Interrupts --
   -----------------------

   procedure Enable_Interrupts (Level : Integer) is
   begin
      --  The interrupt priorities are the levels of the processor in order

      Set_Level (if Level < Interrupt_Priority'First then 0
                 else Word (Level - Interrupt_Priority'First + 1));
   end Enable_Interrupts;

   -----------------
   -- Get_Context --
   -----------------

   function Get_Context
     (Context : Context_Buffer;
      Index   : Context_Id) return Word
   is
      (Word (Storage_Elements.To_Integer (Context (Index))));

   ------------------------
   -- Initialize_Context --
   ------------------------

   procedure Initialize_Context
     (Buffer          : not null access Context_Buffer;
      Program_Counter : System.Address;
      Argument        : System.Address;
      Stack_Pointer   : System.Address) is separate;
   --  For each ABI

   --------------------
   -- Initialize_CPU --
   --------------------

   procedure Initialize_CPU is null;
   --  start.S has done it

   ----------------------
   -- Initialize_Stack --
   ----------------------

   procedure Initialize_Stack
     (Base          : Address;
      Size          : Storage_Elements.Storage_Offset;
      Stack_Pointer : out Address)
   is
      use System.Storage_Elements;

      Top : constant Integer_Address := To_Integer (Base + Size);
   begin
      Stack_Pointer := To_Address (Top - Top mod CPU_Specific.Stack_Alignment);
   end Initialize_Stack;

   ----------------------------
   -- Install_Error_Handlers --
   ----------------------------

   procedure Install_Error_Handlers is null;
   --  A fault of the processor ends the program (System.Faults)

   --------------------------
   -- Install_Trap_Handler --
   --------------------------

   procedure Install_Trap_Handler
     (Service_Routine : System.Address;
      Vector          : Vector_Id;
      Synchronous     : Boolean := False) is null;
   --  trap.S calls System.BB.Board_Support directly

   ------------------------
   -- Interrupt_Epilogue --
   ------------------------

   procedure Interrupt_Epilogue is
   begin
      --  The execution time is up to date: Interrupt_Wrapper has done it

      if Context_Switch_Needed then
         Context_Switch;
      end if;
   end Interrupt_Epilogue;

   -----------------
   -- Set_Context --
   -----------------

   procedure Set_Context
     (Context : in out Context_Buffer;
      Index   : Context_Id;
      Value   : Word)
   is
   begin
      Context (Index) :=
        Storage_Elements.To_Address (Storage_Elements.Integer_Address (Value));
   end Set_Context;

   ---------------
   -- Set_Level --
   ---------------

   procedure Set_Level (Level : Word) is
      PS : Word;
   begin
      Asm ("rsr %0, ps",
           Outputs  => Word'Asm_Output ("=r", PS),
           Clobber  => "memory",
           Volatile => True);
      Asm ("wsr %0, ps" & ASCII.LF & ASCII.HT & "rsync",
           Inputs   => Word'Asm_Input ("r", (PS and not 15) or Level),
           Clobber  => "memory",
           Volatile => True);
   end Set_Level;

   -----------------------
   -- Unmask_New_Thread --
   -----------------------

   procedure Unmask_New_Thread is
   begin
      Enable_Interrupts (Running_Thread.Active_Priority);
   end Unmask_New_Thread;

end System.BB.CPU_Primitives;
