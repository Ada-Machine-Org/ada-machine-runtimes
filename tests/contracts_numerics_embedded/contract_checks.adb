with Check_Checksums;
with Check_Complex;
with Check_Random;
with Check_Sorting;
with Check_Vectors;
with Parts;

package body Contract_Checks is

   task body Runner is
   begin
      Check_Sorting;
      Parts.Finish_Part ("Sorting");
      Check_Random;
      Parts.Finish_Part ("Random numbers");
      Check_Checksums;
      Parts.Finish_Part ("Checksums");
      Check_Vectors;
      Parts.Finish_Part ("Vectors and matrices");
      Check_Complex;
      Parts.Finish_Part ("Complex numbers");
      Ada.Synchronous_Task_Control.Set_True (Done);
      Ada.Synchronous_Task_Control.Suspend_Until_True (Never);
   end Runner;

end Contract_Checks;
