with Ada.Real_Time; use Ada.Real_Time;

package body Wait_State is

   Next    : Time := Time_First;
   Started : Boolean := False;

   procedure Wait (Tenths : Positive) is
   begin
      if not Started then
         Next := Clock;
         Started := True;
      end if;
      Next := Next + Milliseconds (100 * Tenths);
      delay until Next;
   end Wait;

end Wait_State;
