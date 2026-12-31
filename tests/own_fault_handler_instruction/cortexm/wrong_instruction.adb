with Fault_Reports;       use Fault_Reports;
with System.Machine_Code; use System.Machine_Code;
with System.Storage_Elements;

package body Wrong_Instruction is

   CPUID : Word
     with Volatile, Import,
          Address => System.Storage_Elements.To_Address (16#E000_ED00#);

   Is_V6 : constant Boolean := (CPUID / 2 ** 16) mod 16 = 16#C#;

   ---------
   -- Run --
   ---------

   procedure Run is
   begin
      Asm (".globl wrong_instruction" & ASCII.LF
           & "wrong_instruction: udf #0", Volatile => True);
   end Run;

   --------------
   -- Is_Right --
   --------------

   function Is_Right (R : Fault_Reports.Report) return Boolean is
     (if Is_V6 then R.Number = 3
      else R.Number = 6 and then R.Status = 2 ** 16);
   --  A HardFault, or a UsageFault with UNDEFINSTR

end Wrong_Instruction;
