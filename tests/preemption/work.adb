package body Work is

   type Numbers is array (Positive range <>) of Integer;

   function Sum (Depth : Natural; Start : Integer; X : Float) return Float
     with No_Inline;

   function Total (Values : Numbers) return Integer
     with No_Inline;

   function Total (Values : Numbers) return Integer is
      T : Integer := 0;
   begin
      for V of Values loop
         T := T + V;
      end loop;

      return T;
   end Total;

   function Sum (Depth : Natural; Start : Integer; X : Float) return Float is
      A : constant Float := X + 1.0;
      B : constant Float := X * 2.0;
      C : constant Float := X - 3.0;
      Local : Numbers (1 .. Depth mod 5 + 1) := (others => Start);
      Below : Float;
   begin
      if Depth = 0 then
         return X;
      end if;

      Local (1) := Start + Depth;
      Below     := Sum (Depth - 1, Start + 1, X + 0.5);

      if Total (Local) /= Start * Local'Length + Depth then
         return -1.0;
      end if;

      --  A + B + C = 4 * X - 2

      return Below + (A + B + C) - (4.0 * X - 2.0);
   end Sum;

   function Recursion (Depth : Natural; Start : Integer) return Boolean is
      First : constant Float := Float (Start mod 1000);
   begin
      return Sum (Depth, Start, First) = First + 0.5 * Float (Depth);
   end Recursion;

end Work;
