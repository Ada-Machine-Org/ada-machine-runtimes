--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Support for the ESP8266. It has no interrupt controller:
--  each source has a line of the processor, all lines have level 1, and an
--  Interrupt_ID is the number of the line + 1.

with System.BB.Alarm;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.BB.CPU_Primitives;
with System.Machine_Code;        use System.Machine_Code;

package body System.BB.Board_Support is
   use System.BB.CPU_Primitives;
   use System.BB.Interrupts;

   subtype Line_Number is Natural range 0 .. Interrupt_Lines - 1;

   Alarm_Line : constant Word := 2 ** Timer_Line;

   Latched_Lines : constant Word :=
     2 ** Interrupt_Lines - 2 ** First_Edge_Line + 2 ** Software_Line;
   --  These stay raised until INTCLEAR is written

   function Lowest_Bit (Bits : Word) return Natural with Inline;
   --  Its number; Bits is not 0

   procedure Interrupt_Request
     with Export, Convention => C, External_Name => "__gnat_irq_handler";
   --  Called by trap.S with interrupts masked

   ----------------------
   -- Initialize_Board --
   ----------------------

   procedure Initialize_Board is
   begin
      Disable_Interrupts;
      System.BB.Alarm.Clear;
      Enable_Interrupts (Priority'Last);
   end Initialize_Board;

   ----------
   -- Time --
   ----------

   package body Time is

      ------------------------
      -- Max_Timer_Interval --
      ------------------------

      function Max_Timer_Interval return Timer_Interval is (2 ** 32 - 1);

      ----------------
      -- Read_Clock --
      ----------------

      function Read_Clock return BB.Time.Time is
        (BB.Time.Time (System.BB.Alarm.Read_Clock));

      ---------------------------
      -- Clear_Alarm_Interrupt --
      ---------------------------

      procedure Clear_Alarm_Interrupt is
      begin
         System.BB.Alarm.Clear;
      end Clear_Alarm_Interrupt;

      ---------------
      -- Set_Alarm --
      ---------------

      procedure Set_Alarm (Ticks : Timer_Interval) is
      begin
         System.BB.Alarm.Set (Ticks);
      end Set_Alarm;

      ---------------------------
      -- Install_Alarm_Handler --
      ---------------------------

      procedure Install_Alarm_Handler
        (Handler : BB.Interrupts.Interrupt_Handler) is
      begin
         BB.Interrupts.Attach_Handler
           (Handler, System.BB.Alarm.Interrupt, Interrupt_Priority'Last);
      end Install_Alarm_Handler;

   end Time;

   ---------------------
   -- Multiprocessors --
   ---------------------

   package body Multiprocessors is separate;

   ----------------
   -- Lowest_Bit --
   ----------------

   function Lowest_Bit (Bits : Word) return Natural is
      Leading_Zeros : Natural;
   begin
      Asm ("nsau %0, %1",
           Outputs => Natural'Asm_Output ("=r", Leading_Zeros),
           Inputs  => Word'Asm_Input ("r", Bits and -Bits));
      return 31 - Leading_Zeros;
   end Lowest_Bit;

   -----------------------
   -- Interrupt_Request --
   -----------------------

   procedure Interrupt_Request is
      Raised, Enabled, Pending : Word;
      Line                     : Line_Number;
   begin
      Asm ("rsr %0, interrupt",
           Outputs  => Word'Asm_Output ("=r", Raised),
           Volatile => True);
      Asm ("rsr %0, intenable",
           Outputs  => Word'Asm_Output ("=r", Enabled),
           Volatile => True);
      Pending := Raised and Enabled;

      --  One line for each call: if there are more, the processor calls again,
      --  after a context switch if one is due. The alarm comes first.

      if (Pending and Alarm_Line) /= 0 then
         Interrupt_Wrapper (System.BB.Alarm.Interrupt);

      elsif Pending /= 0 then
         Line := Lowest_Bit (Pending);

         if (2 ** Line and Latched_Lines) /= 0 then
            Asm ("wsr %0, intclear" & ASCII.LF & ASCII.HT & "rsync",
                 Inputs   => Word'Asm_Input ("r", 2 ** Line),
                 Volatile => True);
         end if;

         Interrupt_Wrapper (Line + 1);
      end if;
   end Interrupt_Request;

   ----------------
   -- Interrupts --
   ----------------

   package body Interrupts is

      -------------------------------
      -- Install_Interrupt_Handler --
      -------------------------------

      procedure Install_Interrupt_Handler
        (Interrupt : Interrupt_ID;
         Prio      : Interrupt_Priority)
      is
         pragma Unreferenced (Prio);
         Enabled : Word;
      begin
         Asm ("rsr %0, intenable",
              Outputs  => Word'Asm_Output ("=r", Enabled),
              Volatile => True);
         Enabled := Enabled or 2 ** (Interrupt - 1);
         Asm ("wsr %0, intenable" & ASCII.LF & ASCII.HT & "rsync",
              Inputs   => Word'Asm_Input ("r", Enabled),
              Volatile => True);
      end Install_Interrupt_Handler;

      ---------------------------
      -- Priority_Of_Interrupt --
      ---------------------------

      function Priority_Of_Interrupt
        (Interrupt : Interrupt_ID)
         return Any_Priority
      is
         (Interrupt_Priority'Last);

      ----------------
      -- Power_Down --
      ----------------

      procedure Power_Down is
      begin
         Asm ("waiti 0", Clobber => "memory", Volatile => True);
      end Power_Down;

      --------------------------
      -- Set_Current_Priority --
      --------------------------

      procedure Set_Current_Priority (Priority : Integer) is null;
      --  CPU_Primitives.Enable_Interrupts does it

   end Interrupts;

end System.BB.Board_Support;
