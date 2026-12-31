with Ada.Interrupts.Names;

package Test_Interrupt_Number is
   Number : constant Ada.Interrupts.Interrupt_ID :=
     Ada.Interrupts.Names.FROM_CPU_0_Interrupt;

   Request_Register : constant := 16#600C_0030#;
   --  SYSTEM_CPU_INTR_FROM_CPU_0_REG
end Test_Interrupt_Number;
