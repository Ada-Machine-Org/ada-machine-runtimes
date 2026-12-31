with Fault_Reports;

package Interrupt_Line is

   procedure Request;
   --  Enables an interrupt that nothing handles, and lets it come

   function Is_Right (R : Fault_Reports.Report) return Boolean;
   --  Whether Number and Status name this interrupt

end Interrupt_Line;
