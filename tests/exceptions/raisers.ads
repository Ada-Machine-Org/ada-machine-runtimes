--  Subprograms that raise, in another unit than the handlers

package Raisers is

   Local_Error : exception;

   type Color is (Red, Green, Blue);
   type List is array (Positive range <>) of Integer;

   type Shape (Round : Boolean) is record
      case Round is
         when True  => Radius : Integer;
         when False => Width  : Integer;
      end case;
   end record;

   type Pointer is access all Integer;

   function Deep (Levels : Natural; Value : Integer) return Integer;
   --  Calls itself Levels times, with results of unknown size in between, and
   --  raises Local_Error with a message if Value is negative

   function Element  (Items : List; Index : Integer) return Integer;
   function Sum      (Left, Right : Integer) return Integer;
   function Quotient (Left, Right : Integer) return Integer;
   function Small    (Value : Integer) return Natural;
   function Target   (Item : Pointer) return Integer;
   function Width_Of (Item : Shape) return Integer;
   function Name_To_Color (Name : String) return Color;
   procedure Copy (From : List; To : out List);
   --  Each fails one kind of check with the wrong argument

   Survived : Natural := 0;
   --  Counts lines after a raise that must not be reached

end Raisers;
