with Ada.Interrupts.Names;

package Test_Interrupt_Number is
   Number : constant Ada.Interrupts.Interrupt_ID :=
     Ada.Interrupts.Names.SPI3_Interrupt;
end Test_Interrupt_Number;
