with Ada.Interrupts.Names;

package Test_Interrupt_Number is
   Number : constant Ada.Interrupts.Interrupt_ID :=
     Ada.Interrupts.Names.Software_Interrupt;

   Request_Register : constant := 0;
   --  None: INTSET of the processor
end Test_Interrupt_Number;
