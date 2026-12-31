package Fpu_Tasks is
   pragma Elaborate_Body;

   function Fpu_Spin (Pattern, Rounding, Turns : Long_Integer) return Integer
     with Import, Convention => C, External_Name => "fpu_spin";
   procedure Fpu_Set (Pattern, Rounding : Long_Integer)
     with Import, Convention => C, External_Name => "fpu_set";
   function Fpu_Changed (Pattern, Rounding : Long_Integer) return Integer
     with Import, Convention => C, External_Name => "fpu_changed";

   Rounds : Natural := 0 with Atomic;
   Wrong  : Natural := 0 with Atomic;
   --  Of the task that interrupts the main program

   Events : Natural := 0 with Atomic;
   --  Calls of a handler of a timing event, which changes registers as well.
   --  Most of them do not lead to a task switch

end Fpu_Tasks;
