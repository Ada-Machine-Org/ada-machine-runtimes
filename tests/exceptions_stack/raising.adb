package body Raising is

   use System.Storage_Elements;

   procedure Raises (A, B, C, D, E, F, G, H, I, J, K, L : Integer) is
      Mark : Integer with Volatile;
   begin
      Mark := A + B + C + D + E + F + G + H + I + J + K + L;
      Sum  := Sum + Mark;
      Last := To_Integer (Mark'Address);
      if First = 0 then
         First := Last;
      end if;
      raise Lost;
   end Raises;

   procedure Raises_Large (Item : Block; Index : Integer) is
      Mark : Integer with Volatile;
   begin
      Mark := Item.Values (Index);
      Sum  := Sum + Mark;
      Last := To_Integer (Mark'Address);
      if First = 0 then
         First := Last;
      end if;
      raise Lost;
   end Raises_Large;

end Raising;
