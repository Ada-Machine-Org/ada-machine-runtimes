--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.NRF52_RTC_Counts: the arithmetic of a clock of 32 bits on a counter
--  of 24 bits, without hardware, so that it can be proved

pragma Restrictions (No_Elaboration_Code);

with Interfaces;

package System.NRF52_RTC_Counts with SPARK_Mode is
   pragma Pure;
   use type Interfaces.Unsigned_32;


   Modulus : constant := 2 ** 24;

   subtype Count is Interfaces.Unsigned_32 range 0 .. Modulus - 1;

   subtype Interval is Interfaces.Unsigned_32 range 2 .. Modulus / 4;
   --  How far ahead an alarm can be. A compare value less than 2 counts ahead
   --  may pass unnoticed. The upper limit (128 s) has the clock read long
   --  before the counter has gone round.

   function Is_Base (Value : Interfaces.Unsigned_32) return Boolean is
     (Value mod Modulus = 0);

   function Next_Base (Base : Interfaces.Unsigned_32; Last, Now : Count)
     return Interfaces.Unsigned_32
   is (if Now < Last then Base + Modulus else Base)
     with Pre  => Is_Base (Base),
          Post => Is_Base (Next_Base'Result);
   --  The upper digits of the time, when the counter was Last at the previous
   --  reading and is Now. Wraps around with the time.

   function Elapsed (From, To : Count) return Count is
     ((To - From) mod Modulus);

   function After (From : Count; Distance : Interval) return Count is
     ((From + Distance) mod Modulus)
     with Post => Elapsed (From, After'Result) = Distance;

   function To_Interval (Ticks : Interfaces.Unsigned_32) return Interval is
     (Interfaces.Unsigned_32'Max
        (2, Interfaces.Unsigned_32'Min (Ticks / 2 + Ticks mod 2, Modulus / 4)))
     with Post =>
       (if Ticks <= Modulus / 2 then 2 * To_Interval'Result >= Ticks);
   --  Counts for this many ticks of the kernel, of which two make a count. Not
   --  less, unless it is too much for one alarm.

   function Is_Missed (From, Now : Count; Distance : Interval) return Boolean
   is (Elapsed (From, Now) >= Distance - 1)
     with Post =>
       (if not Is_Missed'Result
          and then Elapsed (From, Now) <= Modulus / 2
        then Elapsed (Now, After (From, Distance)) in 2 .. Modulus / 4);
   --  Whether the compare value, computed at From and in the register Now, may
   --  have come too late to be noticed

end System.NRF52_RTC_Counts;
