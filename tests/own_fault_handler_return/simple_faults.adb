with Ada.Text_IO;
with System.Machine_Code; use System.Machine_Code;

package body Simple_Faults is

   procedure Handle (Report : Fault_Reports.Report) is
      pragma Unreferenced (Report);
   begin
      Ada.Text_IO.Put_Line ("own fault handler");
   end Handle;

   procedure Interrupt is
   begin
      Asm ("movs r0, #0" & ASCII.LF & ASCII.HT
           & "mvns r0, r0" & ASCII.LF & ASCII.HT
           & "push {r0}" & ASCII.LF & ASCII.HT
           & "pop {pc}",
           Clobber => "r0", Volatile => True);
   end Interrupt;

end Simple_Faults;
