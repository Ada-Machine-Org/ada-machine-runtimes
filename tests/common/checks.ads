--  Checks: the results of a test on the console

package Checks is

   procedure Check (Good : Boolean; Name : String);
   --  Writes one line

   procedure Finish;
   --  Writes DONE with the number of checks, or FAILED

end Checks;
