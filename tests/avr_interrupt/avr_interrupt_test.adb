with Ada.Text_IO;
with Checks;
with Handlers;
with Interfaces; use Interfaces;
with System;

--  The first run ends with an exception. The chip restarts, and the second run
--  reports.

procedure Avr_Interrupt_Test is

   Reset_Flags : Unsigned_8
     with Volatile, Import, Convention => C,
          External_Name => "__gnat_reset_flags";
   Restarted : constant := 16#18#;
   --  By the watchdog, or on chips with TCA0 by software

   function Atomic_Load
     (Item : System.Address; Model : Integer := 5) return Unsigned_32
     with Import, Convention => Intrinsic, External_Name => "__atomic_load_n";

   Sum  : Unsigned_32 := 0;
   Last : Unsigned_8;

   type Small is range 1 .. 10;
   Value : Small := 10 with Volatile;
begin
   if (Reset_Flags and Restarted) = 0 then
      Handlers.Runs := 16#A5#;
      Value := Value + 1;
      Ada.Text_IO.Put_Line ("FAILED: no exception");
   end if;

   Ada.Text_IO.New_Line;
   --  The restart may have cut the line of the exception

   Checks.Check
     (Handlers.Runs = 16#A5#, "restart after an exception");

   Handlers.Start;
   Last := Handlers.Count + 5;
   while Handlers.Count /= Last loop
      Sum := Sum + 1;
   end loop;
   Checks.Check (Sum > 1000, "main program between interrupts");
   Checks.Check
     (Atomic_Load (Handlers.Large'Address) in 16#1_0003# .. 16#1_0004#,
      "atomic variable of 32 bits");
   Checks.Finish;
end Avr_Interrupt_Test;
