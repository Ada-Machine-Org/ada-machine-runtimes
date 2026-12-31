--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Fault_Handling for AVR: no faults, so none in the handler either

package System.Fault_Handling is
   pragma Preelaborate;

   procedure Finish
     with No_Return;
   --  Calls the handler of the application, if there is one; then stops the
   --  program

   function In_Handler return Boolean is (False);
   procedure Stop_Waiting is null;
   --  For the kernel: with tasking, the handler is never called

end System.Fault_Handling;
