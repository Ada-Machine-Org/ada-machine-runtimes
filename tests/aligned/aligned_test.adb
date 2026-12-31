--  Local objects with an alignment above that of the stack, next to one of
--  dynamic size, which makes the compiler address them in another way
with Checks;                  use Checks;
with System.Storage_Elements; use System.Storage_Elements;

procedure Aligned_Test is
   type Numbers is array (Positive range <>) of Integer;
   type Line is array (1 .. 4) of Integer with Alignment => 64;

   Good : Boolean := True;

   procedure Look (Item : Line; Other : Numbers; Depth : Natural)
   with No_Inline;

   procedure Look (Item : Line; Other : Numbers; Depth : Natural) is
   begin
      Good := Good and then To_Integer (Item'Address) mod 64 = 0
        and then (for all X of Item => X = Depth)
        and then (for all X of Other => X = -Depth);
   end Look;

   --  Each call moves the stack pointer by another amount. Two at a time: one
   --  takes 256 bytes on Armv6-M, and the Teensy LC has 1 KB for all of it.
   procedure Nest (Depth : Natural) with No_Inline;

   procedure Nest (Depth : Natural) is
      Local : constant Line := (others => Depth);
      Other : constant Numbers (1 .. Depth) := (others => -Depth);
   begin
      if Depth mod 2 = 1 then
         Nest (Depth - 1);
      end if;
      Look (Local, Other, Depth);
   end Nest;

begin
   for Depth in 1 .. 5 loop
      Nest (Depth);
   end loop;
   Check (Good, "local objects at multiples of 64");
   Finish;
end Aligned_Test;
