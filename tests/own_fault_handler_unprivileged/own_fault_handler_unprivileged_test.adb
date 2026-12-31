with Ada.Text_IO;
with Interfaces;              use Interfaces;
with Simple_Faults;
pragma Unreferenced (Simple_Faults);
with System.Machine_Code;     use System.Machine_Code;
with System.Storage_Elements; use System.Storage_Elements;

procedure Own_Fault_Handler_Unprivileged_Test is
   SCR : Unsigned_32
     with Volatile, Import, Address => To_Address (16#E000_ED10#);
begin
   Ada.Text_IO.Put_Line ("start");
   SCR := 2;
   Asm ("movs r0, #1" & ASCII.LF & ASCII.HT
        & "msr control, r0" & ASCII.LF & ASCII.HT
        & "isb" & ASCII.LF & ASCII.HT
        & "udf #0",
        Clobber => "r0", Volatile => True);
   Ada.Text_IO.Put_Line ("still running");
end Own_Fault_Handler_Unprivileged_Test;
