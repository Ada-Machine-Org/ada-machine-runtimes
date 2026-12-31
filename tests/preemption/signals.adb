with Work;

package body Signals is

   protected body Low is
      function Count return Natural is (N);
      function Right return Boolean is (Good);

      procedure Handle is
      begin
         Software_Interrupts.Clear (Software_Interrupts.First);
         N        := N + 1;
         Low_Runs := True;
         Good     := Good and then Work.Recursion (3, N);

         if N mod 2 = 0 then
            Software_Interrupts.Set (Software_Interrupts.Second);
         end if;

         Good     := Good and then Work.Recursion (4, -N);
         Low_Runs := False;
      end Handle;
   end Low;

   protected body High is
      function Count return Natural is (N);
      function Right return Boolean is (Good);
      function Nested return Natural is (Inside);

      procedure Handle is
      begin
         Software_Interrupts.Clear (Software_Interrupts.Second);
         N    := N + 1;
         Good := Good and then Work.Recursion (3, 7 * N);

         if Low_Runs then
            Inside := Inside + 1;
         end if;
      end Handle;
   end High;

end Signals;
