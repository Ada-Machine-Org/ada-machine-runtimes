with Ada.Execution_Time; use Ada.Execution_Time;
with Ada.Real_Time;      use Ada.Real_Time;

package body Second_Task is

   ---------------
   -- In_Bounds --
   ---------------

   function In_Bounds (T : Task_Id) return Boolean is
      First  : constant CPU_Time := Clock (T);
      Second : constant CPU_Time := Clock (T);
   begin
      return First >= Time_Of (0)
        and then Second >= First
        and then Second <= Time_Of (9_000_000_000)
        and then Second <= Time_Of (0) + (Clock - Time_First);
   end In_Bounds;

   ------------
   -- Worker --
   ------------

   task body Worker is
   begin
      loop
         Suspend_Until_True (Go);
         Id := Current_Task;
         Clock_In_Bounds := In_Bounds (Id);
         Set_True (Ready);
      end loop;
   end Worker;

end Second_Task;
