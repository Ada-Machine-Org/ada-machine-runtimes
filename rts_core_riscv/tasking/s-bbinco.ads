--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.BB.Interrupt_Controller: finds the source of an interrupt and holds
--  back those of low priority. The privileged architecture of RISC-V leaves
--  this to the chip, so each controller has its own body: the PLIC in
--  rts_core_riscv/plic, others in the support crate. System.BB.Board_Support
--  is the only user.

pragma Restrictions (No_Elaboration_Code);

with System.BB.CPU_Specific;
with System.BB.Interrupts;

package System.BB.Interrupt_Controller is
   pragma Preelaborate;

   package BBI renames System.BB.Interrupts;

   procedure Initialize;
   --  Turns all sources off: what a boot loader left, and what is random
   --  after power-up

   procedure Enable
     (Interrupt : BBI.Interrupt_ID;
      Prio      : Interrupt_Priority);
   --  Lets the source raise interrupts at this priority

   function Priority_Of_Interrupt
     (Interrupt : BBI.Interrupt_ID) return Any_Priority;
   --  The priority given to Enable

   procedure Set_Priority_Threshold (Priority : Integer);
   --  From now on only interrupts of a higher priority are taken

   procedure Handle (Cause : CPU_Specific.Register_Word);
   --  Calls BBI.Interrupt_Wrapper for what has caused the trap. Cause is
   --  mcause without its highest bit.

end System.BB.Interrupt_Controller;
