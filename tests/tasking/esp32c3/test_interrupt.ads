with Ada.Interrupts.Names;
with System;

--  An interrupt that software can raise: FROM_CPU_INTR0

package Test_Interrupt is

   Available : constant Boolean := True;

   protected Handler with Interrupt_Priority => System.Interrupt_Priority'First
   is
      entry Wait;
      function Count return Natural;
   private
      procedure Handle
        with Attach_Handler => Ada.Interrupts.Names.FROM_CPU_INTR0_Interrupt;
      Seen : Boolean := False;
      N    : Natural := 0;
   end Handler;

   procedure Trigger;

end Test_Interrupt;
