package body Shapes is

   overriding function Area (Item : Square) return Natural is
     (Item.Side * Item.Side);

   overriding function Image (Item : Square) return String is
     (Describe (Item));

   overriding function Area (Item : Box) return Natural is
     (2 * Square (Item).Area + 4 * Item.Side * Item.Height);

   function Describe (Item : Shape'Class) return String is
     (Item.Name & Item.Area'Image);

   function Describe_Printable (Item : Printable'Class) return String is
     ("<" & Item.Image & ">");

end Shapes;
