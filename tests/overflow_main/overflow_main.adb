with Ada.Text_IO; use Ada.Text_IO;

procedure Overflow_Main is

   function Deep (N : Natural) return Natural with No_Inline;

   function Deep (N : Natural) return Natural is
      Block : array (1 .. 16) of Natural := (others => 0) with Volatile;
   begin
      Block (N mod 16 + 1) := N;
      return (if N = 0 then 0 else Deep (N - 1) + Block (N mod 16 + 1));
   end Deep;

begin
   Put_Line ("start");
   Put_Line ("still running" & Natural'Image (Deep (100_000)));
end Overflow_Main;
