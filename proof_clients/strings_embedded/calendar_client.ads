--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

--  Calendar_Client: what an application proves with the contracts of
--  Ada.Calendar

with Ada.Calendar; use Ada.Calendar;

package Calendar_Client with SPARK_Mode is

   function Is_Later (Left, Right : Time) return Boolean with
     Post => Is_Later'Result = (Right < Left);

   function New_Year (Year : Year_Number) return Time with
     Post => Month (New_Year'Result) = 1 and then Day (New_Year'Result) = 1
       and then Ada.Calendar.Year (New_Year'Result) = Year
       and then Seconds (New_Year'Result) = 0.0;

   procedure Date_Of
     (T     : Time;
      Y     : out Year_Number;
      M     : out Month_Number;
      D     : out Day_Number)
   with
     Post => Y = Year (T) and then M = Month (T) and then D = Day (T);

   function In_One_Hour (T : Time) return Time with
     Post => T < In_One_Hour'Result
       and then In_One_Hour'Result - T = 3600.0;

   function Seconds_Left (Now, Limit : Time) return Duration with
     Post => (if Seconds_Left'Result = 0.0 then Limit <= Now
              else Now < Limit)
       and then Seconds_Left'Result >= 0.0;
   --  0 as soon as the limit has passed

end Calendar_Client;
