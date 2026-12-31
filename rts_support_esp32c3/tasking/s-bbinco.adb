--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Interrupt_Controller for the interrupt matrix of the ESP32-C3.
--  Each peripheral source can be connected to one of 31 lines of the
--  processor, and each line has a priority. This unit uses line n for level n,
--  1 .. 15, and connects each source to the line of its handler's priority. So
--  the register of a source also tells its priority.
--
--  Interrupt_ID is the number of the source + 1.

pragma Restrictions (No_Elaboration_Code);

with Interfaces; use Interfaces;
with System.BB.Board_Parameters;
with System.BB.Interrupt_Controller.Registers;

package body System.BB.Interrupt_Controller is

   use Registers;

   subtype Source is Natural range 0 .. Board_Parameters.Interrupt_Sources - 1;
   subtype Line is Natural range 1 .. 15;

   All_Lines : constant := 2 ** (Line'Last + 1) - 2 ** Line'First;

   Status_Works : Boolean := False;
   --  Whether INTR_STATUS tells which sources ask. QEMU leaves it 0.

   function To_Line (Prio : Interrupt_Priority) return Line is
     (Prio - Interrupt_Priority'First + 1);

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Probe : constant := 50;    --  CPU_INTR_FROM_CPU_0
   begin
      INTERRUPT_CORE0_CPU_INT_ENABLE := 0;
      for S in Source loop
         INTR_MAP (S) := 0;
      end loop;
      for L in Line loop
         CPU_INT_PRI (L) := Unsigned_32 (L);
      end loop;

      SYSTEM_CPU_INTR_FROM_CPU_0 :=
        SYSTEM_CPU_INTR_FROM_CPU_0_CPU_INTR_FROM_CPU_0;
      for J in 1 .. 100 loop
         Status_Works :=
           (INTR_STATUS (Probe / 32) and Shift_Left (1, Probe mod 32)) /= 0;
         exit when Status_Works;
      end loop;
      SYSTEM_CPU_INTR_FROM_CPU_0 := 0;

      INTERRUPT_CORE0_CPU_INT_TYPE   := 0;
      INTERRUPT_CORE0_CPU_INT_CLEAR  := All_Lines;
      INTERRUPT_CORE0_CPU_INT_CLEAR  := 0;
      INTERRUPT_CORE0_CPU_INT_THRESH := 1;
      INTERRUPT_CORE0_CPU_INT_ENABLE := All_Lines;
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable
     (Interrupt : BBI.Interrupt_ID;
      Prio      : Interrupt_Priority)
   is
   begin
      INTR_MAP (Interrupt - 1) := Unsigned_32 (To_Line (Prio));
   end Enable;

   ---------------------------
   -- Priority_Of_Interrupt --
   ---------------------------

   function Priority_Of_Interrupt
     (Interrupt : BBI.Interrupt_ID) return Any_Priority
   is
     (Interrupt_Priority'First - 1
      + Integer (INTR_MAP (Interrupt - 1) and Unsigned_32 (Line'Last)));

   ----------------------------
   -- Set_Priority_Threshold --
   ----------------------------

   procedure Set_Priority_Threshold (Priority : Integer) is
      Read_Back : Unsigned_32;
      pragma Unreferenced (Read_Back);
   begin
      --  A line is taken if its level is not less than the threshold

      INTERRUPT_CORE0_CPU_INT_THRESH :=
        (if Priority < Interrupt_Priority'First then 1
         else Unsigned_32 (To_Line (Priority)) + 1);

      --  The write has to arrive before the caller opens the interrupts

      Read_Back := INTERRUPT_CORE0_CPU_INT_THRESH;
   end Set_Priority_Threshold;

   ------------
   -- Handle --
   ------------

   procedure Handle (Cause : CPU_Specific.Register_Word) is
      Taken : constant Unsigned_32 := Unsigned_32 (Cause);
      Bits  : Unsigned_32;
      S     : Source;
   begin
      if not Status_Works then
         --  Only in a simulator: all sources of the line, whether they ask or
         --  not

         for S in Source loop
            if INTR_MAP (S) = Taken then
               BBI.Interrupt_Wrapper (S + 1);
            end if;
         end loop;
         return;
      end if;

      --  Several sources may share the line. One of them is served here. If
      --  another one asks too, the line stays active and the next trap comes
      --  as soon as this one ends.

      for W in INTR_STATUS'Range loop
         Bits := INTR_STATUS (W);
         for Bit in 0 .. 31 loop
            exit when Bits = 0;
            if (Bits and 1) = 1 and then 32 * W + Bit in Source then
               S := 32 * W + Bit;
               if INTR_MAP (S) = Taken then
                  BBI.Interrupt_Wrapper (S + 1);
                  return;
               end if;
            end if;
            Bits := Shift_Right (Bits, 1);
         end loop;
      end loop;

      --  The source has withdrawn its request: nothing to do
   end Handle;

end System.BB.Interrupt_Controller;
