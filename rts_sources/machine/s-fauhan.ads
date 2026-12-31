--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Fault_Handling: what is the same after a fault on every processor.
--  System.Faults of the processor calls Start, writes its line and ends with
--  Finish.

with System.Fault_Reports;

package System.Fault_Handling is
   pragma Preelaborate;

   procedure Start;
   --  Returns for the first fault only. One while that is being handled stops
   --  the program.

   procedure Finish (Report : System.Fault_Reports.Report)
     with No_Return;
   --  Calls the handler of the application, if there is one; then stops the
   --  program

   function In_Handler return Boolean with Inline;
   --  Whether a fault is being handled. The kernel must not enable interrupts
   --  or let another task run then.

   procedure Stop_Waiting
     with No_Return;
   --  Stops the program, because the handler of the application waits. The usual
   --  reason is an exception in it, with a last chance handler that wants to
   --  stop only the current task.

private

   type State is mod 2 ** 32;

   First : constant State := 16#FA17_0001#;

   Now : State := 0
     with Volatile;
   --  Numbers that memory does not hold by chance: a fault can come before the
   --  start code has cleared it

   function In_Handler return Boolean is (Now = First);

end System.Fault_Handling;
