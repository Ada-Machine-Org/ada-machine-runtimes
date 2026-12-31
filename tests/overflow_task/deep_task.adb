with Ada.Real_Time; use Ada.Real_Time;

package body Deep_Task is

   Limit : Natural := 0 with Volatile;

   function Deep (N : Natural) return Float with No_Inline;

   function Deep (N : Natural) return Float is
      Block : array (1 .. 8) of Float := (others => 0.0) with Volatile;
   begin
      Block (N mod 8 + 1) := Float (N);
      delay until Clock + Milliseconds (1);
      return (if N = 0 then 0.0 else Deep (N - 1) + Block (N mod 8 + 1));
   end Deep;

   task body Digger is
      Sum : Float with Volatile;
   begin
      Limit := 1_000;
      Sum   := Deep (Limit);
      delay until Time_Last;
   end Digger;

end Deep_Task;
