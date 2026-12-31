--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Board_Support for chips with Espressif's interrupt matrix: ESP32
--  and ESP32-S3
--
--  The matrix connects each interrupt source of the chip with one of the 32
--  lines of the processor, whose levels are fixed. A level is an interrupt
--  priority of Ada. A source with a handler gets a line of its own, as long as
--  there is one at its level; all others share the last line, and the status
--  registers of the matrix tell them apart. The numbers of sources, not of
--  lines, are the Interrupt_IDs.

with System.BB.Alarm;
with System.BB.Board_Parameters;
with System.BB.CPU_Primitives;
with System.Machine_Code;        use System.Machine_Code;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.BB.Board_Support is
   use System.BB.CPU_Primitives;
   use System.BB.Interrupts;

   package Chip renames System.BB.Board_Parameters;

   type Level_Or_None is range 0 .. 3 with Size => 8;
   subtype Level is Level_Or_None range 1 .. 3;

   type Line_Sets is array (Level) of Word;

   Lines : constant Line_Sets :=
     (1 => 2#0000_0000_0000_0110_0011_0011_0011_1111#,
      2 => 2#0000_0000_0011_1000_0000_0000_0000_0000#,
      3 => 2#0000_1000_1000_0000_0000_0000_0000_0000#);
   --  Lines of the processor with these levels that are for external signals
   --  and level-triggered: XCHAL_INT<n>_LEVEL and _TYPE in core-isa.h

   No_Line : constant := 6;
   --  Belongs to a timer inside the processor, so a source that is connected
   --  to it has no effect

   subtype Source is Natural range 0 .. Chip.Interrupt_Sources - 1;
   subtype Status_Word is Natural range 0 .. (Chip.Interrupt_Sources - 1) / 32;

   Map : array (Source) of Word
     with Volatile_Components, Import,
          Address => To_Address (Chip.Interrupt_Map);
   --  The line of each source

   Status : array (Status_Word) of Word
     with Volatile_Components, Import,
          Address => To_Address (Chip.Interrupt_Status);
   --  One bit for each source that wants an interrupt

   Free : Line_Sets := Lines;
   --  Lines without a source, and always the last one

   Source_Of : array (0 .. 31) of Source := (others => 0);
   --  The source that got the line first

   Is_Shared : array (Level) of Boolean := (others => False);
   Sharing   : array (Level, Status_Word) of Word :=
     (others => (others => 0));
   --  Whether there are several sources at the last line, and which

   Level_Of : array (Source) of Level_Or_None := (others => 0);

   function To_Level (P : Interrupt_Priority) return Level is
     (Level (P - Interrupt_Priority'First + 1));

   function Lowest_Bit (Bits : Word) return Natural with Inline;
   --  Its number; Bits is not 0

   procedure Interrupt_Request (L : Level)
     with Export, Convention => C, External_Name => "__gnat_irq_handler";
   --  Called by trap.S with interrupts masked

   ----------------------
   -- Initialize_Board --
   ----------------------

   procedure Initialize_Board is
   begin
      Disable_Interrupts;

      for S in Source loop
         Map (S) := No_Line;
      end loop;

      Asm ("wsr %0, intenable" & ASCII.LF & ASCII.HT & "rsync",
           Inputs   => Word'Asm_Input
             ("r", Lines (1) or Lines (2) or Lines (3)),
           Volatile => True);

      System.BB.Alarm.Initialize;
      System.BB.Alarm.Clear;

      Enable_Interrupts (Priority'Last);
   end Initialize_Board;

   ----------
   -- Time --
   ----------

   package body Time is

      ----------------
      -- Read_Clock --
      ----------------

      function Read_Clock return BB.Time.Time
        renames System.BB.Alarm.Read_Clock;

      ---------------------------
      -- Clear_Alarm_Interrupt --
      ---------------------------

      procedure Clear_Alarm_Interrupt renames System.BB.Alarm.Clear;

      ---------------
      -- Set_Alarm --
      ---------------

      procedure Set_Alarm (Ticks : BB.Time.Time) renames System.BB.Alarm.Set;

      ---------------------------
      -- Install_Alarm_Handler --
      ---------------------------

      procedure Install_Alarm_Handler
        (Handler : BB.Interrupts.Interrupt_Handler) is
      begin
         BB.Interrupts.Attach_Handler
           (Handler, System.BB.Alarm.Interrupt, Interrupt_Priority'Last);
         System.BB.Alarm.Enable;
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

   procedure Interrupt_Request (L : Level) is
      Raised, Pending : Word;
      Line            : Natural;
   begin
      Asm ("rsr %0, interrupt",
           Outputs  => Word'Asm_Output ("=r", Raised),
           Volatile => True);
      Raised := Raised and Lines (L);

      --  One source for each call: if there are more, the processor calls
      --  again, after a context switch if one is due

      if Raised = 0 then
         null;   --  The source has withdrawn its request in the meantime

      else
         Line := Lowest_Bit (Raised);

         if 2 ** Line /= Free (L) or else not Is_Shared (L) then
            Interrupt_Wrapper (Source_Of (Line) + 1);

         else
            for W in Status_Word loop
               Pending := Status (W) and Sharing (L, W);

               if Pending /= 0 then
                  Interrupt_Wrapper (32 * W + Lowest_Bit (Pending) + 1);
                  return;
               end if;
            end loop;
         end if;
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
         S    : constant Source  := Interrupt - 1;
         L    : constant Level   := To_Level (Prio);
         Line : constant Natural := Lowest_Bit (Free (L));
      begin
         if Free (L) /= 2 ** Line then
            Free (L)         := Free (L) and not (2 ** Line);
            Source_Of (Line) := S;

         else
            if (for all W in Status_Word => Sharing (L, W) = 0) then
               Source_Of (Line) := S;
            else
               Is_Shared (L) := True;
            end if;

            Sharing (L, S / 32) := Sharing (L, S / 32) or 2 ** (S mod 32);
         end if;

         Level_Of (S) := L;
         Map (S)      := Word (Line);
      end Install_Interrupt_Handler;

      ---------------------------
      -- Priority_Of_Interrupt --
      ---------------------------

      function Priority_Of_Interrupt
        (Interrupt : Interrupt_ID)
         return Any_Priority
      is
         (Interrupt_Priority'First - 1 + Integer (Level_Of (Interrupt - 1)));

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
