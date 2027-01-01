with Ada.Interrupts.Names;

package Test_Interrupt_Number is
   Number : constant Ada.Interrupts.Interrupt_ID :=
     Ada.Interrupts.Names.LPSPI3_Interrupt;
end Test_Interrupt_Number;
