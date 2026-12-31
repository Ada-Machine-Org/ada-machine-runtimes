--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Sums and differences of Ada.Calendar. With negative ones too: they failed
--  in the build with checks.

with Ada.Calendar; use Ada.Calendar;
with Checks;       use Checks;

procedure Calendar_Test is

   Day : constant := 86_400.0;

   Noon   : constant Time := Time_Of (2020, 1, 1, 43_200.0);
   Before : constant Time := Time_Of (2019, 12, 31, 43_200.0);
   First  : constant Time := Time_Of (1901, 1, 1);
   Last   : constant Time := Time_Of (2099, 12, 31, 86_399.0);

   function Is_Late (Date : Time; Step : Duration) return Boolean;
   --  Whether each way to add Step raises Time_Error

   function Is_Late (Date : Time; Step : Duration) return Boolean is
      Count : Natural := 0;
      T     : Time;
   begin
      for Way in 1 .. 3 loop
         begin
            case Way is
               when 1 => T := Date + Step;
               when 2 => T := Step + Date;
               when 3 => T := Date - (-Step);
            end case;
            Count := Count + Boolean'Pos (T < T);
         exception
            when Time_Error => Count := Count + 1;
         end;
      end loop;
      return Count = 3;
   end Is_Late;

begin
   Check (Noon + (-Day) = Before and then (-Day) + Noon = Before
          and then Before - (-Day) = Noon, "negative duration");
   Check (Noon - Day = Before and then Before + Day = Noon
          and then Day + Before = Noon, "positive duration");
   Check (Before - Noon = -Day and then Noon - Before = Day
          and then Noon - Noon = 0.0, "difference");
   Check (First - Last = -(Last - First)
          and then First + (Last - First) = Last
          and then Last + (First - Last) = First, "whole range");
   Check (Year (Noon + (-0.5)) = 2020
          and then Seconds (Noon + (-0.5)) = 43_199.5
          and then Year (Noon + (-Day)) = 2019, "parts");
   Check (Is_Late (Last, 2.0 * Day) and then Is_Late (First, -50_000.0 * Day)
          and then Is_Late (Last, 200.0 * 365.0 * Day)
          and then not Is_Late (Last, 0.5), "Time_Error");
   Finish;
end Calendar_Test;
