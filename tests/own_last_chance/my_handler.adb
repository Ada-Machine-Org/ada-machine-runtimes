with Ada.Text_IO;
with System.Storage_Elements; use System.Storage_Elements;

package body My_Handler is

   procedure Handle (Message : System.Address; Line : Interfaces.C.int) is
      pragma Unreferenced (Line);
      Next : System.Address := Message;
   begin
      Ada.Text_IO.Put ("own handler: ");
      loop
         declare
            C : Character with Import, Address => Next;
         begin
            exit when C = ASCII.NUL;
            Ada.Text_IO.Put (C);
         end;
         Next := Next + 1;
      end loop;
      Ada.Text_IO.New_Line;
      loop
         null;
      end loop;
   end Handle;

end My_Handler;
