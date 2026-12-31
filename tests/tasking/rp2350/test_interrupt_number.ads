with Ada.Interrupts.Names;

--  No peripheral has this interrupt

package Test_Interrupt_Number is
   Number : constant Ada.Interrupts.Interrupt_ID :=
     Ada.Interrupts.Names.SPARE_IRQ_0_Interrupt;
end Test_Interrupt_Number;
