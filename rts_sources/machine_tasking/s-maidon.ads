--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Main_Done: the environment task after the main subprogram has
--  returned. The other tasks of the program go on (RM 10.2(25)); under
--  Ravenscar and Jorvik they never end, so neither does the environment task.

package System.Main_Done is
   pragma Preelaborate;

   procedure Wait
     with Export, Convention => C, External_Name => "__gnat_main_done",
          No_Return;
   --  Called by the start-up code. Replaces the weak routine of a runtime
   --  without a kernel, which only stops.

end System.Main_Done;
