with Ada.Interrupts.Names; use Ada.Interrupts;

package Software_Interrupts is

   First  : constant Interrupt_ID := Names.FROM_CPU_0_Interrupt;
   Second : constant Interrupt_ID := Names.FROM_CPU_1_Interrupt;

   Two_Interrupts : constant Boolean := True;

   procedure Set (Which : Interrupt_ID);
   procedure Clear (Which : Interrupt_ID);

end Software_Interrupts;
