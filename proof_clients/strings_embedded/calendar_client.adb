--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

package body Calendar_Client with SPARK_Mode is

   function Is_Later (Left, Right : Time) return Boolean is (Left > Right);

   function New_Year (Year : Year_Number) return Time is
     (Time_Of (Year, 1, 1));

   procedure Date_Of
     (T     : Time;
      Y     : out Year_Number;
      M     : out Month_Number;
      D     : out Day_Number)
   is
      S : Day_Duration;
   begin
      Split (T, Y, M, D, S);
      pragma Assert (S = Seconds (T));
   end Date_Of;

   function In_One_Hour (T : Time) return Time is (T + 3600.0);

   function Seconds_Left (Now, Limit : Time) return Duration is
      Rest : constant Duration := Now - Limit;
   begin
      return (if Rest < 0.0 then Limit - Now else 0.0);
   end Seconds_Left;

end Calendar_Client;
