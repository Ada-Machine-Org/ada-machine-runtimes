--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Interrupt_Controller for the PLIC and the CLINT of SiFive.
--  The interrupts have the numbers of the PLIC's sources, which begin with 1.
--  The one behind the last source is the timer of the hart.
--
--  The PLIC accepts only accesses to whole words.
--
--  Derived from s-bbripl.ads and s-bbbosu__riscv.adb of AdaCore's
--  bb-runtimes. Copyright (C) 2019-2025 AdaCore.

pragma Restrictions (No_Elaboration_Code);

with Interfaces;              use Interfaces;
with System.BB.Board_Parameters;
with System.BB.Interrupt_Controller.Registers;
with System.Faults;
with System.Machine_Code;     use System.Machine_Code;
with System.PLIC_Map;         use System.PLIC_Map;
with System.Storage_Elements; use System.Storage_Elements;

package body System.BB.Interrupt_Controller is

   use Registers;

   package Board renames System.BB.Board_Parameters;
   use type CPU_Specific.Register_Word;

   Timer_Interrupt    : constant := 7;    --  in mcause
   External_Interrupt : constant := 11;

   Sources  : constant := Board.PLIC_Nbr_Of_Sources;
   Timer_ID : constant := Sources + 1;

   --  SiFive's numbering of the contexts: hart 0 has only machine mode, each
   --  other hart has one context for machine and one for supervisor mode

   subtype Context_Id is Natural range 0 .. 2 * (Board.PLIC_Nbr_Of_Harts - 1);
   Context : constant :=
     (if Board.PLIC_Hart_Id = 0 then 0 else 2 * Board.PLIC_Hart_Id - 1);

   pragma Compile_Time_Error
     (Max_Level /= PLIC_PRIORITY1_PRIORITY,
      "System.PLIC_Map is for another number of priority bits");

   Word_Bytes : constant := 4;

   type Priority_Table is array (1 .. Sources) of Unsigned_32
     with Volatile_Components;
   type Enable_Words is array
     (0 .. (PLIC_ENABLE_H1_M0 - PLIC_ENABLE_H0_M0) / Word_Bytes - 1)
     of Unsigned_32
     with Volatile_Components;
   type Enable_Table is array (Context_Id) of Enable_Words
     with Volatile_Components;

   type Control_Words is array
     (0 .. (PLIC_THRESHOLD_H1_M - PLIC_THRESHOLD_H0_M) / Word_Bytes - 1)
     of Unsigned_32
     with Volatile_Components;
   type Control_Table is array (Context_Id) of Control_Words
     with Volatile_Components;
   Threshold      : constant := 0;        --  index of Control_Words
   Claim_Complete : constant :=
     (PLIC_CLAIM_COMPLETE_H0_M - PLIC_THRESHOLD_H0_M) / Word_Bytes;

   Priorities : Priority_Table
     with Import, Address => To_Address (PLIC_PRIORITY1);
   Enables    : Enable_Table
     with Import, Address => To_Address (PLIC_ENABLE_H0_M0);
   Control    : Control_Table
     with Import, Address => To_Address (PLIC_THRESHOLD_H0_M);

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
   begin
      --  The registers are random after power-up. If another program has
      --  started this one, the other contexts belong to it.

      for C in Context_Id loop
         if Board.Owns_Chip or else C = Context then
            for W in 0 .. Enable_Word (Sources) loop
               Enables (C) (W) := 0;
            end loop;
            Control (C) (Threshold) := Max_Level;
         end if;
      end loop;

      if Board.Owns_Chip then
         for S in Priorities'Range loop
            Priorities (S) := 0;
         end loop;
      end if;

      Control (Context) (Threshold) := 0;
      CPU_Specific.Set_Mie_Bits (CPU_Specific.Mie_MEIE);
   end Initialize;

   ------------
   -- Enable --
   ------------

   procedure Enable
     (Interrupt : BBI.Interrupt_ID;
      Prio      : Interrupt_Priority)
   is
      Word : constant Natural := Enable_Word (Interrupt);
   begin
      if Interrupt in Priorities'Range then
         Priorities (Interrupt) := To_Level (Prio, Interrupt_Priority'First);
         Enables (Context) (Word) :=
           Enables (Context) (Word) or Enable_Mask (Interrupt);
      end if;
   end Enable;

   ---------------------------
   -- Priority_Of_Interrupt --
   ---------------------------

   function Priority_Of_Interrupt
     (Interrupt : BBI.Interrupt_ID) return Any_Priority
   is
     (if Interrupt = Timer_ID then Interrupt_Priority'Last
      else To_Priority (Priorities (Interrupt) and PLIC_PRIORITY1_PRIORITY,
                        Interrupt_Priority'First));

   ----------------------------
   -- Set_Priority_Threshold --
   ----------------------------

   procedure Set_Priority_Threshold (Priority : Integer) is
      Arrived : Unsigned_32 with Unreferenced;
   begin
      Control (Context) (Threshold) :=
        To_Level (Priority, Interrupt_Priority'First);

      --  The caller opens the interrupts next, with an instruction that does
      --  not wait for a store. The PLIC has the new threshold when it answers
      --  a read, and the fence waits for the answer.

      Arrived := Control (Context) (Threshold);
      Asm ("fence iorw, iorw", Volatile => True, Clobber => "memory");
   end Set_Priority_Threshold;

   ------------
   -- Handle --
   ------------

   procedure Handle (Cause : CPU_Specific.Register_Word) is
      Claimed : Unsigned_32;
   begin
      case Cause is
         when Timer_Interrupt =>
            BBI.Interrupt_Wrapper (Timer_ID);

         when External_Interrupt =>
            --  One claim for each trap. If more is pending, the next trap
            --  comes as soon as this one ends.

            Claimed := Control (Context) (Claim_Complete);

            if Claimed in 1 .. Sources then
               BBI.Interrupt_Wrapper (BBI.Interrupt_ID (Claimed));

               --  The source stays quiet until its handler is done, while
               --  sources of higher priority can interrupt it

               Control (Context) (Claim_Complete) := Claimed;
            end if;

         when others =>
            --  Not enabled in mie by this runtime

            System.Faults.Handle
              (System.Faults.Word (Cause or CPU_Specific.Mcause_Interrupt),
               0, 0, 0);
      end case;
   end Handle;

end System.BB.Interrupt_Controller;
