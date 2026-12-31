--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Interrupt_Controller for the interrupt matrix of the ESP32-C3.
--  Each peripheral source can be connected to one of 31 lines of the
--  processor, and each line has a priority. This unit uses line n for level n,
--  1 .. 15, and connects each source to the line of its handler's priority. So
--  the register of a source also tells its priority.
--
--  Interrupt_ID is the number of the source + 1.
--  Registers: ESP-IDF, commit 30aaf64, soc/interrupt_core0_reg.h.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;              use Interfaces;
with System.BB.Board_Parameters;
with System.Storage_Elements; use System.Storage_Elements;

package body System.BB.Interrupt_Controller is

   Base : constant := 16#600C_2000#;

   subtype Source is Natural range 0 .. Board_Parameters.Interrupt_Sources - 1;
   subtype Line is Natural range 1 .. 15;

   All_Lines : constant := 16#FFFE#;

   type Word_Table is array (Natural range <>) of Unsigned_32
     with Volatile_Components;

   Line_Of   : Word_Table (Source)
     with Import, Address => To_Address (Base);
   Pending   : Word_Table (0 .. 1)
     with Import, Address => To_Address (Base + 16#F8#);
   Enabled   : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 16#104#);
   By_Edge   : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 16#108#);
   Forget    : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 16#10C#);
   Level_Of  : Word_Table (Line)
     with Import, Address => To_Address (Base + 16#114# + 4);
   Threshold : Unsigned_32
     with Volatile, Import, Address => To_Address (Base + 16#194#);

   Software_0 : Unsigned_32
     with Volatile, Import, Address => To_Address (16#600C_0028#);
   --  SYSTEM_CPU_INTR_FROM_CPU_0: writing 1 raises source 50

   Status_Works : Boolean := False;
   --  Whether Pending tells which sources ask. QEMU leaves it 0.

   function To_Line (Prio : Interrupt_Priority) return Line is
     (Prio - Interrupt_Priority'First + 1);

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Probe : constant := 50;
   begin
      Enabled := 0;
      for S in Source loop
         Line_Of (S) := 0;
      end loop;
      for L in Line loop
         Level_Of (L) := Unsigned_32 (L);
      end loop;

      Software_0 := 1;
      for J in 1 .. 100 loop
         Status_Works :=
           (Pending (Probe / 32) and Shift_Left (1, Probe mod 32)) /= 0;
         exit when Status_Works;
      end loop;
      Software_0 := 0;

      By_Edge   := 0;
      Forget    := All_Lines;
      Forget    := 0;
      Threshold := 1;
      Enabled   := All_Lines;
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable
     (Interrupt : BBI.Interrupt_ID;
      Prio      : Interrupt_Priority)
   is
   begin
      Line_Of (Interrupt - 1) := Unsigned_32 (To_Line (Prio));
   end Enable;

   ---------------------------
   -- Priority_Of_Interrupt --
   ---------------------------

   function Priority_Of_Interrupt
     (Interrupt : BBI.Interrupt_ID) return Any_Priority
   is
     (Interrupt_Priority'First - 1
      + Integer (Line_Of (Interrupt - 1) and 16#F#));

   ----------------------------
   -- Set_Priority_Threshold --
   ----------------------------

   procedure Set_Priority_Threshold (Priority : Integer) is
      Read_Back : Unsigned_32;
      pragma Unreferenced (Read_Back);
   begin
      --  A line is taken if its level is not less than the threshold

      Threshold :=
        (if Priority < Interrupt_Priority'First then 1
         else Unsigned_32 (To_Line (Priority)) + 1);

      --  The write has to arrive before the caller opens the interrupts

      Read_Back := Threshold;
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
            if Line_Of (S) = Taken then
               BBI.Interrupt_Wrapper (S + 1);
            end if;
         end loop;
         return;
      end if;

      --  Several sources may share the line. One of them is served here. If
      --  another one asks too, the line stays active and the next trap comes
      --  as soon as this one ends.

      for W in Pending'Range loop
         Bits := Pending (W);
         for Bit in 0 .. 31 loop
            exit when Bits = 0;
            if (Bits and 1) = 1 and then 32 * W + Bit in Source then
               S := 32 * W + Bit;
               if Line_Of (S) = Taken then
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
