with Fault_Reports;       use Fault_Reports;
with System.Machine_Code; use System.Machine_Code;

package body Wrong_Instruction is

   ---------
   -- Run --
   ---------

   procedure Run is
   begin
      Asm (".globl wrong_instruction" & ASCII.LF
           & "wrong_instruction: ill", Volatile => True);
   end Run;

   --------------
   -- Is_Right --
   --------------

   function Is_Right (R : Fault_Reports.Report) return Boolean is
     (R.Number = 9 and then R.Status = 0);

end Wrong_Instruction;
