--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  The cycle counter and its comparator, CCOUNT and CCOMPARE0. The interrupt
--  is raised in the one cycle in which both are equal, so a moment that has
--  passed already would be missed until the counter comes round again. Set
--  looks for that and then tries a moment a little later.

with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.Machine_Code;        use System.Machine_Code;

package body System.BB.Alarm is

   use type Timer_Interval;

   ---------------
   -- Interrupt --
   ---------------

   function Interrupt return System.BB.Interrupts.Interrupt_ID is
     (Timer_Line + 1);

   ----------------
   -- Read_Clock --
   ----------------

   function Read_Clock return Timer_Interval is
      Result : Timer_Interval;
   begin
      Asm ("rsr %0, ccount",
           Outputs  => Timer_Interval'Asm_Output ("=r", Result),
           Volatile => True);
      return Result;
   end Read_Clock;

   ---------
   -- Set --
   ---------

   procedure Set (Ticks : Timer_Interval) is
      Start : Timer_Interval := Read_Clock;
      Wait  : Timer_Interval := Ticks;
      Later : Timer_Interval := 32;
   begin
      while Later < 2 ** 30 loop
         --  Writing CCOMPARE0 also takes back the interrupt of an earlier alarm

         Asm ("wsr %0, ccompare0" & ASCII.LF & ASCII.HT & "esync",
              Inputs   => Timer_Interval'Asm_Input ("r", Start + Wait),
              Volatile => True);
         exit when Read_Clock - Start < Wait;

         Start := Read_Clock;
         Wait  := Later;
         Later := Later * 2;
      end loop;
   end Set;

   -----------
   -- Clear --
   -----------

   procedure Clear is
      Before : Timer_Interval;
   begin
      Asm ("rsr %0, ccompare0",
           Outputs  => Timer_Interval'Asm_Output ("=r", Before),
           Volatile => True);
      Asm ("wsr %0, ccompare0" & ASCII.LF & ASCII.HT & "esync",
           Inputs   => Timer_Interval'Asm_Input ("r", Before),
           Volatile => True);
   end Clear;

end System.BB.Alarm;
