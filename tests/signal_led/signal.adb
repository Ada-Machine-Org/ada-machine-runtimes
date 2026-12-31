with Board_LED;
with Wait_Tenths;

package body Signal is

   -------------
   -- Started --
   -------------

   procedure Started is
   begin
      Board_LED.Initialize;
      Board_LED.Set (True);
   end Started;

   --------------
   -- Finished --
   --------------

   procedure Finished (First_Bad : Natural) is
   begin
      loop
         if First_Bad = 0 then
            Board_LED.Set (True);
            Wait_Tenths (5);
            Board_LED.Set (False);
            Wait_Tenths (5);
         else
            for J in 1 .. First_Bad loop
               Board_LED.Set (True);
               Wait_Tenths (1);
               Board_LED.Set (False);
               Wait_Tenths (3);
            end loop;
            Wait_Tenths (15);
         end if;
      end loop;
   end Finished;

end Signal;
