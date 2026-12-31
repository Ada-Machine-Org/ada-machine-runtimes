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
--                     Copyright (C) 2003-2025, AdaCore                     --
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

with System.Machine_Code;

with System.BB.Alarm;

with System.BB.Parameters; use System.BB.Parameters;
with System.BB.CPU_Primitives;

package body System.BB.Board_Support is
   use CPU_Primitives, BB.Interrupts, Machine_Code, Time;

   Interrupt_Request_Vector : constant Vector_Id := 16;
   --  See the vector definitions of System.BB.CPU_Primitives

   -------------------------------------------------
   -- Nested Vectored Interrupt Controller (NVIC) --
   -------------------------------------------------

   NVIC_Base : constant := 16#E000_E000#;

   NVIC_ISER : array (0 .. 15) of Word with
     Volatile, Import,
     Address => NVIC_Base + 16#100#;
   --  Writing a bit mask to this register enables the corresponding interrupts

   subtype Cortex_Priority_Shift_Width is Integer
      range 0 .. Cortex_Priority_Bits_Width'Last - 1;
   --  The priority bits allocated within BASEPRI etc. are not necessarily
   --  allocated in the least-significant bits of the registers. When not all
   --  priority bits are allocated, they are located in the upper part of the
   --  low-order bytes of the registers. Therefore, priority assignments to the
   --  registers must shift the intended value up into these bits, and reading
   --  must shift back down. (This approach aids portability by maintaining the
   --  relative priority orders when moving from an implementation allocating
   --  more priority bits to one with fewer.) If all bits are allocated for
   --  the priority we need to shift by 0 bits, i.e., none. If only 1 bit is
   --  allocated we need to shift all but 1 bits.

   NVIC_Priority_Bits_Position : constant Cortex_Priority_Shift_Width :=
     Cortex_Priority_Bits_Width'Last - NVIC_Priority_Bits;
   --  The starting bit number for the priority bits within the hardware
   --  registers, used to shift the bits when converting. The priority
   --  group selection could allocate a subset of the possible bits to the
   --  sub-priority field, such that NVIC_Priority_Bits (the total possible)
   --  would not be the right value to subtract. We can ignore that possibility
   --  because we know the total number of bits possible have been allocated to
   --  the selected group's preemption level bits.

   type NVIC_Priority is mod 2 ** Cortex_Priority_Bits_Width'Last;
   --  Type representing Cortex-M NVIC interrupt priorities. These hardware
   --  priorities vary inversely with Ada priorities, so numerically higher Ada
   --  priority values map to numerically lower hardware values. Therefore, 0
   --  is the most urgent hardware priority but it is reserved for the kernel
   --  and has no corresponding Interrupt_Priority value.
   pragma Provide_Shift_Operators (NVIC_Priority);

   type Priority_Words is
     array (Natural range 0 .. Interrupt_ID'Last / 4) of Word;

   IP : Priority_Words with
     Volatile, Import,
     Address => NVIC_Base + 16#400#;
   --  Four priorities in each word. Armv6-M allows only accesses to whole
   --  words here, so that is what every Cortex-M gets.

   function To_NVIC_Priority (P : Integer) return NVIC_Priority is
     (if P not in Interrupt_Priority then 0
      else Shift_Left (NVIC_Priority (Interrupt_Priority'Last - P + 1),
                       NVIC_Priority_Bits_Position));
   --  Return the NVIC priority for the given Ada Interrupt_Priority. The value
   --  zero means no interrupts would be masked.

   function To_Ada_Priority (P : NVIC_Priority) return Interrupt_Priority is
     (if P = 0 then Interrupt_Priority'Last
      else (Interrupt_Priority'Last
            - Any_Priority'Base (Shift_Right (P, NVIC_Priority_Bits_Position))
            + 1));
   --  Return the Ada Interrupt_Priority for the given NVIC_Priority.
   --  The value zero has no corresponding Ada priority, but
   --  Interrupt_Priority'Last is closest so we use that.

   --  Local utility functions

   procedure Enable_Interrupt_Request
     (Interrupt : Interrupt_ID;
      Prio      : Interrupt_Priority);
   --  Enable interrupt requests for the given interrupt. When called
   --  for the alarm handler, verifies that the specified priority is
   --  Interrupt_Priority'Last.

   procedure Interrupt_Handler;
   --  Determine the IRQ number for the active interrupt and then call the
   --  common interrupt wrapper routine for that interrupt number (to set
   --  the appropriate software priorities before calling the user-defined
   --  protected procedure handler).

   ----------------------
   -- Initialize_Board --
   ----------------------

   procedure Initialize_Board is
   begin
      Disable_Interrupts;

      System.BB.Alarm.Initialize;
      System.BB.Alarm.Clear;

      Install_Trap_Handler
        (Interrupt_Handler'Address, Interrupt_Request_Vector);

      Enable_Interrupts (Priority'Last);
   end Initialize_Board;

   ----------
   -- Time --
   ----------

   package body Time is

      ------------------------
      -- Max_Timer_Interval --
      ------------------------

      function Max_Timer_Interval return Timer_Interval is (2**32 - 1);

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
        (Handler : BB.Interrupts.Interrupt_Handler)
      is
      begin
         BB.Interrupts.Attach_Handler
           (Handler, System.BB.Alarm.Interrupt, Interrupt_Priority'Last);
      end Install_Alarm_Handler;

   end Time;

   ---------------------
   -- Multiprocessors --
   ---------------------

   package body Multiprocessors is separate;

   -----------------------
   -- Interrupt_Handler --
   -----------------------

   procedure Interrupt_Handler is
      IRQ_Number       : Interrupt_ID;
      Exception_Number : Word;

      PRIMASK : Word;
   begin
      Asm ("mrs %0, PRIMASK",
           Outputs => Word'Asm_Output ("=&r", PRIMASK),
           Volatile => True);
      Asm ("msr PRIMASK, %0",
           Inputs  => Word'Asm_Input  ("r", 1),
           Volatile => True);

      --  The exception number is read from the IPSR

      Asm ("mrs %0, ipsr",
           Word'Asm_Output ("=r", Exception_Number),
           Volatile => True);

      Exception_Number := Exception_Number and 16#1FF#;

      --  Convert it to an IRQ number by subtracting the number of CPU
      --  exceptions

      IRQ_Number := Interrupt_ID'Base (Exception_Number) - (Trap_Vectors - 1);

      Interrupt_Wrapper (IRQ_Number);

      --  Restore interrupt mask

      Asm ("msr PRIMASK, %0",
           Inputs => Word'Asm_Input ("r", PRIMASK),
           Volatile => True);
   end Interrupt_Handler;

   ------------------------------
   -- Enable_Interrupt_Request --
   ------------------------------

   procedure Enable_Interrupt_Request
     (Interrupt : Interrupt_ID;
      Prio      : Interrupt_Priority)
   is
   begin
      if Interrupt = System.BB.Alarm.Interrupt then
         pragma Assert (Prio = Interrupt_Priority'Last);
         System.BB.Alarm.Clear;
         System.BB.Alarm.Enable;
      end if;

      if Interrupt >= 0 then
         NVIC_ISER (Interrupt / 32) := 2 ** (Interrupt mod 32);
      end if;
   end Enable_Interrupt_Request;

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
      begin
         if Interrupt >= 0 then
            declare
               Shift : constant Natural := 8 * (Interrupt mod 4);
               Mask  : constant Word := Shift_Left (16#FF#, Shift);
               Value : constant Word :=
                 Shift_Left (Word (To_NVIC_Priority (Prio)), Shift);
            begin
               IP (Interrupt / 4) :=
                 (IP (Interrupt / 4) and not Mask) or Value;
            end;
         end if;

         Enable_Interrupt_Request (Interrupt, Prio);
      end Install_Interrupt_Handler;

      ---------------------------
      -- Priority_Of_Interrupt --
      ---------------------------

      function Priority_Of_Interrupt
        (Interrupt : Interrupt_ID)
         return Any_Priority
      is
         (if Interrupt < 0 then Interrupt_Priority'Last
          else To_Ada_Priority
                 (NVIC_Priority
                    (Shift_Right (IP (Interrupt / 4), 8 * (Interrupt mod 4))
                       and 16#FF#)));

      ----------------
      -- Power_Down --
      ----------------

      procedure Power_Down is
      begin
         --  A pending interrupt ends WFI even if it is masked. The nRF52832
         --  needs that: its memory is not ready in the first cycles after
         --  sleep, and an interrupt would store registers there (anomaly 220).
         --  The other chips lose nothing but these cycles.

         Asm ("cpsid i"  & ASCII.LF &
              "dsb"      & ASCII.LF &
              "wfi"      & ASCII.LF &
              ".rept 12" & ASCII.LF &
              "nop"      & ASCII.LF &
              ".endr"    & ASCII.LF &
              "cpsie i"  & ASCII.LF &
              "isb",
              Volatile => True, Clobber => "memory");
      end Power_Down;

      --------------------------
      -- Set_Current_Priority --
      --------------------------

      procedure Set_Current_Priority (Priority : Integer) is
      begin
         if Is_ARMv6m then

            --  There is no BASEPRI, and one interrupt priority: see
            --  CPU_Primitives.Enable_Interrupts

            return;
         end if;

         Asm ("msr BASEPRI, %0",
              Inputs => NVIC_Priority'Asm_Input
                          ("r", To_NVIC_Priority (Priority)),
              Volatile => True);
      end Set_Current_Priority;

   end Interrupts;

end System.BB.Board_Support;
