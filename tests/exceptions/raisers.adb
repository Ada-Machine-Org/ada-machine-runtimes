package body Raisers is

   function Text (Length : Natural) return String with No_Inline;
   function Text (Length : Natural) return String is
     (String'(1 .. Length => 'x'));

   ----------
   -- Deep --
   ----------

   function Deep (Levels : Natural; Value : Integer) return Integer is
      Name : constant String := Text (Levels + 1);
   begin
      if Levels = 0 then
         if Value < 0 then
            raise Local_Error with "value" & Value'Image;
         end if;
         return Value;
      end if;

      return Result : constant Integer := Deep (Levels - 1, Value) + 1 do
         Survived := Survived + Name'Length;
      end return;
   end Deep;

   function Element (Items : List; Index : Integer) return Integer is
     (Items (Index));

   function Sum (Left, Right : Integer) return Integer is (Left + Right);

   function Quotient (Left, Right : Integer) return Integer is (Left / Right);

   function Small (Value : Integer) return Natural is (Value);

   function Target (Item : Pointer) return Integer is (Item.all);

   function Width_Of (Item : Shape) return Integer is (Item.Width);

   function Name_To_Color (Name : String) return Color is
     (Color'Value (Name));

   ----------
   -- Copy --
   ----------

   procedure Copy (From : List; To : out List) is
   begin
      To := From;
   end Copy;

end Raisers;
