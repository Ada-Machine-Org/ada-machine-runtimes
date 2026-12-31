package Jobs is
   procedure Go;
   Errors : Natural := 0 with Atomic;
   Rounds : Natural := 0 with Atomic;
end Jobs;
