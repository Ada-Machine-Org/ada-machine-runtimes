--  Two tasks that raise. The one with the higher priority interrupts the other
--  at any point of its work.

package Climbers is

   procedure Wait_Until_Ready
     (Slow_Good, Fast_Good : out Boolean;
      Inside               : out Natural);
   --  Waits for both. Inside is how often the fast one ran while the other
   --  was between "raise" and its handler.

end Climbers;
