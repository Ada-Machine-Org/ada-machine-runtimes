--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
with System.BB.Board_Support;
with System.BB.Threads;

package body System.Main_Done is

   procedure Wait is
   begin
      --  A program without tasks does not have the units that start the
      --  kernel. Then there is no thread that could sleep, only a processor.

      while not System.BB.Threads.Initialized loop
         System.BB.Board_Support.Interrupts.Power_Down;
      end loop;

      loop
         System.BB.Threads.Sleep;
      end loop;
   end Wait;

end System.Main_Done;
