with Fault_Reports;

package Wrong_Instruction is

   procedure Run with No_Inline;

   function Is_Right (R : Fault_Reports.Report) return Boolean;
   --  Whether Number and Status are what this processor gives

end Wrong_Instruction;
