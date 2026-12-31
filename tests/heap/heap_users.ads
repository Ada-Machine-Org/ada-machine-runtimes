--  Tasks that use the heap at the same time

package Heap_Users is

   procedure Start;
   --  Until then the tasks wait: they do not expect an empty heap

   function Tasks_Are_Right return Boolean;
   --  Waits for the tasks

end Heap_Users;
