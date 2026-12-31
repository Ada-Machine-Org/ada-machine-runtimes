with Ada.Real_Time; use Ada.Real_Time;
with Ada.Text_IO;   use Ada.Text_IO;
with Deep_Task;
pragma Unreferenced (Deep_Task);

procedure Overflow_Task is
   X    : Float := 1.0 with Volatile;
   Next : Time := Clock;
begin
   Put_Line ("start");

   for J in 1 .. 1000 loop
      Next := Next + Milliseconds (1);
      delay until Next;
      X := X * 1.001;
   end loop;

   Put_Line ("still running");
end Overflow_Task;
