with System;
with Test_Interrupt_Number;

--  An interrupt that software can raise: with a register of the chip
--  (FROM_CPU_0 of ESP32 and ESP32-S3), or with INTSET of the processor

package Test_Interrupt is

   Available : constant Boolean := True;

   protected Handler with Interrupt_Priority => System.Interrupt_Priority'First
   is
      entry Wait;
      function Count return Natural;
   private
      procedure Handle
        with Attach_Handler => Test_Interrupt_Number.Number;
      Seen : Boolean := False;
      N    : Natural := 0;
   end Handler;

   procedure Trigger;

end Test_Interrupt;
