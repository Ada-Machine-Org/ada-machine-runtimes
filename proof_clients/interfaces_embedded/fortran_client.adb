--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with Interfaces.Fortran; use Interfaces.Fortran;

package body Fortran_Client with SPARK_Mode is

   -------------
   -- Convert --
   -------------

   procedure Convert (Text : String) is
      F : constant Fortran_Character := To_Fortran (Text);
   begin
      pragma Assert (F'First = 1 and then F'Last = Text'Length);
      pragma Assert (To_Fortran ('a') = 'a');
      if Text'Length > 2 then
         pragma Assert (F (3) = To_Fortran (Text (Text'First + 2)));
      end if;
      pragma Assert (To_Ada (F) = Text);
   end Convert;

   ----------
   -- Fill --
   ----------

   procedure Fill (Text : String) is
      Target : Fortran_Character (1 .. 10) with Relaxed_Initialization;
      Back   : String (11 .. 20) with Relaxed_Initialization;
      Last   : Natural;
   begin
      To_Fortran (Text, Target, Last);
      pragma Assert (Last = Text'Length);
      pragma Assert (Target (1) = To_Fortran (Text (Text'First)));
      pragma Assert (Target (1 .. Last) = To_Fortran (Text));
      To_Ada (Target (1 .. Last), Back, Last);
      pragma Assert (Last = 10 + Text'Length);
      pragma Assert (Back (11) = Text (Text'First));
   end Fill;

end Fortran_Client;
