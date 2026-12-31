with AVR_Device;
pragma Warnings (Off, "*internal GNAT unit*");
pragma Warnings (Off, "*non-portable*");
with System.AVR_Timers;

--  An interrupt that software can cause on every AVR: the second compare
--  register of the timer that is the clock of the kernel. Its vector follows
--  that of the first one.

package Test_Interrupt is

   Available : constant Boolean := True;

   Number : constant := System.AVR_Timers.Vector + 1;
   pragma Compile_Time_Error
     (Number > AVR_Device.Last_Vector, "there is no such vector");

   protected Handler
     with Interrupt_Priority => System.Interrupt_Priority'First
   is
      entry Wait;
      procedure Start;
      function Count return Natural;
   private
      procedure Handle with Attach_Handler => Number;
      Seen : Boolean := False;
      N    : Natural := 0;
   end Handler;

   procedure Trigger;

end Test_Interrupt;
