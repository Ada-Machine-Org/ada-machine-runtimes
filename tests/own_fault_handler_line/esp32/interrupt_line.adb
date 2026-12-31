with Fault_Reports;       use Fault_Reports;
with System.Machine_Code; use System.Machine_Code;

package body Interrupt_Line is

   Line  : constant := 16;
   Level : constant := 5;
   --  The timer of CCOMPARE2

   -------------
   -- Request --
   -------------

   procedure Request is
      Now : Word;
   begin
      Asm ("rsr %0, ccount", Word'Asm_Output ("=r", Now), Volatile => True);
      Asm ("wsr %0, ccompare2" & ASCII.LF & ASCII.HT
           & "wsr %1, intenable" & ASCII.LF & ASCII.HT & "rsync",
           Inputs   => (Word'Asm_Input ("r", Now + 10_000),
                        Word'Asm_Input ("r", 2 ** Line)),
           Volatile => True);
   end Request;

   --------------
   -- Is_Right --
   --------------

   function Is_Right (R : Fault_Reports.Report) return Boolean is
     (R.Number = Level and then R.Status = 2 ** Line);

end Interrupt_Line;
