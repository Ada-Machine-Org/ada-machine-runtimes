with Ada.Interrupts.Names; use Ada.Interrupts;

package Software_Interrupts is

   First  : constant Interrupt_ID := Names.Software_Interrupt;
   Second : constant Interrupt_ID := Names.FRC_TIMER1_Interrupt;

   Two_Interrupts : constant Boolean := False;
   --  Software can raise only the first one, and all have the same level

   procedure Set (Which : Interrupt_ID);
   procedure Clear (Which : Interrupt_ID) is null;

end Software_Interrupts;
