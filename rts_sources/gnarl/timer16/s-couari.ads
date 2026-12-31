--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Counter_Arithmetic: time and alarms with a counter that has only 16
--  bits and wraps around

pragma Restrictions (No_Elaboration_Code);

with Interfaces;

package System.Counter_Arithmetic
  with Pure, SPARK_Mode
is

   use type Interfaces.Unsigned_16;
   use type Interfaces.Unsigned_64;

   subtype Count_16 is Interfaces.Unsigned_16;
   subtype Time_64 is Interfaces.Unsigned_64;

   Period : constant := 2 ** 16;

   function Extended
     (Last  : Time_64;
      Count : Count_16) return Time_64
   is (Last + Time_64 (Count - Count_16 (Last mod Period)))
   with
     Pre  => Last <= Time_64'Last - Period,
     Post => Extended'Result >= Last
       and then Extended'Result - Last < Period
       and then Extended'Result mod Period = Time_64 (Count);
   --  The first time from Last on at which the counter shows Count. This is
   --  the present time if somebody has updated Last within the last Period
   --  steps; the kernel does so in the interrupt of its timer.

   function Is_Ahead
     (Start, Steps, Now : Count_16) return Boolean
   is (Now - Start < Steps)
   with
     Post => Is_Ahead'Result =
       (Steps > 0 and then Start + Steps - Now in 1 .. Steps);
   --  Whether a counter that was at Start and is at Now has yet to reach
   --  Start + Steps. It has to be asked within a Period.

end System.Counter_Arithmetic;
