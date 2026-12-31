--  Exceptions in tasks, with a switch to another task inside of a handler

with Ada.Exceptions;

package Raising_Tasks is

   procedure Wait_Until_Ready (Good : out Boolean);
   --  Waits for both tasks; Good if each has caught all it raised

   Saved : Ada.Exceptions.Exception_Occurrence;
   --  A copy that one of the tasks has made

end Raising_Tasks;
