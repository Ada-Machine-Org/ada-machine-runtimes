--  A small hierarchy of tagged types with an interface

package Shapes is

   type Printable is interface;
   function Image (Item : Printable) return String is abstract;

   type Shape is abstract tagged record
      Side : Positive := 1;
   end record;
   function Area (Item : Shape) return Natural is abstract;
   function Name (Item : Shape) return String is ("shape");

   type Square is new Shape and Printable with null record;
   overriding function Area (Item : Square) return Natural;
   overriding function Name (Item : Square) return String is ("square");
   overriding function Image (Item : Square) return String;

   type Box is new Square with record
      Height : Positive := 1;
   end record;
   overriding function Area (Item : Box) return Natural;
   --  Of all six sides

   function Describe (Item : Shape'Class) return String;
   function Describe_Printable (Item : Printable'Class) return String;

end Shapes;
