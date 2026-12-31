package body Real_Time_Client with SPARK_Mode is

   ------------------
   -- Next_Release --
   ------------------

   procedure Next_Release (Period_Ms : Positive; Next : out Time) is
      Now : constant Time := Clock;
   begin
      Next := Now + Milliseconds (Period_Ms);
      pragma Assert (Next >= Now);
      pragma Assert (Next - Now = Milliseconds (Period_Ms));
   end Next_Release;

   -------------
   -- Measure --
   -------------

   procedure Measure (Start : Time; Seconds : out Duration) is
      Now : constant Time := Clock;
   begin
      if Now > Start then
         Seconds := To_Duration (Now - Start);
      else
         Seconds := 0.0;
      end if;
   end Measure;

   ------------
   -- Uptime --
   ------------

   procedure Uptime (Days : out Day_Count; Rest : out Time_Span) is
      Now     : constant Time := Clock;
      Whole   : Seconds_Count;
      Day_Sec : constant := 24 * 60 * 60;
   begin
      Split (Now, Whole, Rest);
      pragma Assert (Whole <= 9_000_000_000);
      pragma Assert (Rest >= Time_Span_Zero and then Rest < Seconds (1));
      pragma Assert (Time_Of (Whole, Rest) = Now);
      Days := Day_Count (Whole / Day_Sec);
      Rest := Rest + Minutes (Integer (Whole mod Day_Sec / 60))
        + Seconds (Integer (Whole mod 60));
   end Uptime;

   -----------------
   -- Conversions --
   -----------------

   procedure Conversions (N : Integer; Span : Time_Span) is
   begin
      pragma Assert (Milliseconds (1_000) = Seconds (1));
      pragma Assert (Minutes (1) = Seconds (60));
      pragma Assert (To_Duration (Seconds (1)) = 1.0);
      pragma Assert (To_Duration (Seconds (N)) = Duration (N));
      pragma Assert (To_Time_Span (0.5) * 2 = Seconds (1));
      pragma Assert (Tick = Time_Span_Unit);
      pragma Assert (if N > 0 then Milliseconds (N) > Time_Span_Zero);
      pragma Assert
        (if Span > Time_Span_Zero and then Span < Seconds (1)
         then Span * 2 > Span);
   end Conversions;

end Real_Time_Client;
