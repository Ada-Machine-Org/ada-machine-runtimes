with Ada.Exceptions; use Ada.Exceptions;
with Ada.Real_Time;  use Ada.Real_Time;
with Raisers;
with System;

package body Raising_Tasks is

   Rounds : constant := 50;

   protected Result is
      procedure Set (Good : Boolean);
      entry Wait (Good : out Boolean);
   private
      Count : Natural := 0;
      Right : Boolean := True;
      Ready : Boolean := False;
   end Result;

   protected body Result is

      procedure Set (Good : Boolean) is
      begin
         Right := Right and Good;
         Count := Count + 1;
         Ready := Count = 2;
      end Set;

      entry Wait (Good : out Boolean) when Ready is
      begin
         Good := Right;
      end Wait;
   end Result;

   task type Raiser (Number : Positive)
     with Priority => System.Default_Priority + Number;

   One : Raiser (1);
   Two : Raiser (2);

   procedure Fail_Twice (Number, Round : Positive) with No_Inline;
   --  Raises, lets the other task run in the handler, and raises again

   ----------------
   -- Fail_Twice --
   ----------------

   procedure Fail_Twice (Number, Round : Positive) is
      Unused : Integer;
      pragma Unreferenced (Unused);
   begin
      Unused := Raisers.Deep (3, -Round);
   exception
      when E : Raisers.Local_Error =>
         delay until Clock + Microseconds (Number * 300);
         if Exception_Message (E) /= "value" & Integer'Image (-Round) then
            raise Constraint_Error;
         end if;
         if Number = 1 then
            Save_Occurrence (Saved, E);
         end if;
         raise Program_Error with "round" & Round'Image;
   end Fail_Twice;

   ------------
   -- Raiser --
   ------------

   task body Raiser is
      Caught : Natural := 0;
      Factor : Float := 1.5;
   begin
      for Round in 1 .. Rounds loop
         begin
            Factor := Factor + 0.5;
            Fail_Twice (Number, Round);
         exception
            when E : Program_Error =>
               if Exception_Message (E) = "round" & Round'Image then
                  Caught := Caught + 1;
               end if;
         end;
      end loop;

      Result.Set (Caught = Rounds and then Factor = 26.5);

      loop
         delay until Time_Last;
      end loop;
   end Raiser;

   ----------------------
   -- Wait_Until_Ready --
   ----------------------

   procedure Wait_Until_Ready (Good : out Boolean) is
   begin
      Result.Wait (Good);
   end Wait_Until_Ready;

end Raising_Tasks;
