with Software_Interrupts;
with System;

--  Two interrupts. The handler of the first raises the second, whose priority
--  is higher, where the chip has two.

package Signals is
   use System;

   protected Low with Interrupt_Priority => Interrupt_Priority'First is
      function Count return Natural;
      function Right return Boolean;
   private
      procedure Handle with Attach_Handler => Software_Interrupts.First;
      N    : Natural := 0;
      Good : Boolean := True;
   end Low;

   protected High with Interrupt_Priority => Interrupt_Priority'Last is
      function Count return Natural;
      function Right return Boolean;
      function Nested return Natural;
   private
      procedure Handle with Attach_Handler => Software_Interrupts.Second;
      N, Inside : Natural := 0;
      Good      : Boolean := True;
   end High;

   Low_Runs : Boolean := False with Volatile;

end Signals;
