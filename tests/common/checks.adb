with Ada.Text_IO; use Ada.Text_IO;
with Signal;

package body Checks is

   Count, Bad, First_Bad : Natural := 0;

   -----------
   -- Check --
   -----------

   procedure Check (Good : Boolean; Name : String) is
   begin
      if Count = 0 then
         Signal.Started;
      end if;
      Count := Count + 1;
      Put (if Good then "ok     " else "FAILED ");
      Put_Line (Name);
      if not Good then
         Bad := Bad + 1;
         if First_Bad = 0 then
            First_Bad := Count;
         end if;
      end if;
   end Check;

   ------------
   -- Finish --
   ------------

   procedure Finish is
   begin
      if Bad = 0 then
         Put ("DONE");
         Put (Count'Image);
         Put_Line (" checks");
      else
         Put ("FAILED");
         Put (Bad'Image);
         Put_Line (" checks");
      end if;
      Signal.Finished (First_Bad);
   end Finish;

end Checks;
