package Steps is

   Done : Integer := 0 with Volatile;

   procedure Step (Number : Integer) with No_Inline;
   --  Each number does something else to Done

end Steps;
