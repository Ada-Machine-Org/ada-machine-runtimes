with Ada.Real_Time;               use Ada.Real_Time;
with Ada.Real_Time.Timing_Events; use Ada.Real_Time.Timing_Events;
with Checks;
with System;

package body Actors is

   use System;

   type Digit_List is range 0 .. 999_999;

   protected Gate with Priority => Priority'Last is
      entry Pass (Who : Positive);
      entry Wait_Full;
      procedure Open (Count : Natural);
      function Order return Digit_List;
      --  The digits are the callers of Pass in the order of their service
      function Waiting return Natural;
   private
      Tickets : Natural := 0;
      Served  : Natural := 0;
      Digit   : Digit_List := 0;
   end Gate;

   protected Events with Priority => Interrupt_Priority'Last is
      procedure Happened (Event : in out Timing_Event);
      function Count return Natural;
      function Last return Time;
   private
      Number : Natural := 0;
      Moment : Time := Time_First;
   end Events;

   Event : Timing_Event;

   task type Caller (Number : Positive; Urgency : Priority)
     with Priority => Urgency;

   One   : Caller (1, Priority'First + 1);
   Two   : Caller (2, Priority'First + 2);
   Three : Caller (3, Priority'First + 3);

   ----------
   -- Gate --
   ----------

   protected body Gate is

      entry Pass (Who : Positive) when Tickets > 0 and then Served < 6 is
      begin
         Tickets := Tickets - 1;
         Served := Served + 1;
         Digit := Digit * 10 + Digit_List (Who);
      end Pass;

      entry Wait_Full when Served >= 6 is
      begin
         null;
      end Wait_Full;

      procedure Open (Count : Natural) is
      begin
         Tickets := Tickets + Count;
      end Open;

      function Order return Digit_List is (Digit);

      function Waiting return Natural is (Pass'Count);

   end Gate;

   ------------
   -- Events --
   ------------

   protected body Events is

      procedure Happened (Event : in out Timing_Event) is
         pragma Unreferenced (Event);
      begin
         Number := Number + 1;
         Moment := Clock;
      end Happened;

      function Count return Natural is (Number);

      function Last return Time is (Moment);

   end Events;

   task body Caller is
   begin
      Gate.Pass (Number);
      Gate.Pass (Number);
      delay until Time_Last;
   end Caller;

   -----------
   -- Judge --
   -----------

   procedure Judge is
      Start  : Time;
      Cancel : Boolean;
   begin
      --  All callers get into the queue while this task sleeps

      delay until Clock + Milliseconds (20);
      Checks.Check (Gate.Waiting = 3, "three tasks in one queue");

      Gate.Open (3);
      Checks.Check (Gate.Waiting = 0, "one action serves the whole queue");
      Checks.Check (Gate.Order = 321, "in the order of arrival");

      delay until Clock + Milliseconds (20);
      Checks.Check (Gate.Waiting = 3, "all of them came back");
      Gate.Open (1);
      Checks.Check (Gate.Waiting = 2, "a barrier closes again");
      Gate.Open (2);
      Gate.Wait_Full;
      Checks.Check (Gate.Order = 321_321, "second entry of the same object");

      Start := Clock;
      Set_Handler (Event, Start + Milliseconds (30), Events.Happened'Access);
      delay until Start + Milliseconds (20);
      Checks.Check (Events.Count = 0, "timing event is not early");
      delay until Start + Milliseconds (50);
      Checks.Check (Events.Count = 1, "timing event happened");
      Checks.Check
        (Events.Last - Start >= Milliseconds (30)
           and then Events.Last - Start <= Milliseconds (40),
         "timing event is in time");

      Set_Handler (Event, Clock + Milliseconds (10), Events.Happened'Access);
      Cancel_Handler (Event, Cancel);
      delay until Clock + Milliseconds (20);
      Checks.Check
        (Cancel and then Events.Count = 1, "cancelled event stays away");

      Checks.Finish;
   end Judge;

end Actors;
