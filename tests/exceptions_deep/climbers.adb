with Ada.Real_Time;                 use Ada.Real_Time;
with Ada.Synchronous_Task_Control;  use Ada.Synchronous_Task_Control;
with Climbing;
with System;

package body Climbers is

   Rounds : constant := 300;

   Climbing_Now, Slow_Is_Ready : Boolean := False with Volatile;

   Good_Rounds  : array (1 .. 2) of Natural := (0, 0);
   Interrupted  : Natural := 0;
   Slow_Done, Fast_Done : Suspension_Object;

   Stack : constant := 16 * 1024 * System.Word_Size / 32;
   --  Every fourth call has room for an occurrence, about half a KB

   task Slow with
     Priority => System.Default_Priority + 1, Storage_Size => Stack;
   task Fast with
     Priority => System.Default_Priority + 2, Storage_Size => Stack;

   ----------
   -- Slow --
   ----------

   task body Slow is
      F      : Float   := 1.0;
      Failed : Boolean := False;
   begin
      for Round in 1 .. Rounds loop
         F            := F + 0.5;
         Climbing_Now := True;
         Failed := not Climbing.Survived (Round mod 14, Round, Good_Rounds (1))
           or else Failed;
         Climbing_Now := False;
      end loop;

      if Failed or else F /= 1.0 + 0.5 * Float (Rounds) then
         Good_Rounds (1) := 0;
      end if;

      Slow_Is_Ready := True;
      Set_True (Slow_Done);

      loop
         delay until Time_Last;
      end loop;
   end Slow;

   ----------
   -- Fast --
   ----------

   task body Fast is
      N : Natural := 0;
   begin
      loop
         --  Relative to now: the other task has to get some time as well

         delay until Clock + Microseconds (150 + N * 7 mod 211);
         exit when Slow_Is_Ready;

         if Climbing_Now then
            Interrupted := Interrupted + 1;
         end if;

         N := N + 1;
         exit when not Climbing.Survived (N mod 10, -N, Good_Rounds (2));
      end loop;

      if Good_Rounds (2) /= N then
         Good_Rounds (2) := 0;
      end if;

      Set_True (Fast_Done);

      loop
         delay until Time_Last;
      end loop;
   end Fast;

   ----------------------
   -- Wait_Until_Ready --
   ----------------------

   procedure Wait_Until_Ready
     (Slow_Good, Fast_Good : out Boolean;
      Inside               : out Natural) is
   begin
      Suspend_Until_True (Slow_Done);
      Suspend_Until_True (Fast_Done);
      Slow_Good := Good_Rounds (1) = Rounds;
      Fast_Good := Good_Rounds (2) > 0;
      Inside    := Interrupted;
   end Wait_Until_Ready;

end Climbers;
