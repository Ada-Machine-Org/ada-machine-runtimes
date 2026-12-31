with Ada.Synchronous_Task_Control;

package Contract_Checks is

   Done : Ada.Synchronous_Task_Control.Suspension_Object;
   --  True when all checks were made

   Never : Ada.Synchronous_Task_Control.Suspension_Object;
   --  Tasks do not end

   task Runner with
     Storage_Size         => 16 * 1024,
     Secondary_Stack_Size => 8 * 1024;

end Contract_Checks;
