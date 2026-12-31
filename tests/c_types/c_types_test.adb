with Checks;                  use Checks;
with Interfaces.C;            use Interfaces.C;
with Interfaces.C.Pointers;
with System.Storage_Elements; use System.Storage_Elements;

procedure C_Types_Test is

   Size_Of_Double : constant int
     with Import, Convention => C, External_Name => "size_of_double";
   Size_Of_Long_Double : constant int
     with Import, Convention => C, External_Name => "size_of_long_double";

   function Half (X : double) return double
     with Import, Convention => C, External_Name => "half";
   function Same (Before : int; X : long_double; After : int)
     return long_double
     with Import, Convention => C, External_Name => "same";

   type Items is array (size_t range <>) of aliased short;
   package Pointers is new Interfaces.C.Pointers (size_t, short, Items, 0);
   use Pointers;

   --  Two objects around the middle of the address space, where the sign of a
   --  signed address changes. Nothing is read or written there.

   Middle : constant Integer_Address := Integer_Address'Last / 2 + 1;

   Low  : aliased short with Import, Address => To_Address (Middle - 600);
   High : aliased short with Import, Address => To_Address (Middle + 598);

   First : constant Pointer := Low'Unchecked_Access;
   Last  : constant Pointer := High'Unchecked_Access;

begin
   Check (double'Object_Size / 8 = Size_Of_Double, "size of double");
   Check (long_double'Object_Size / 8 = Size_Of_Long_Double,
          "size of long double");
   Check (Half (3.0) = 1.5, "double");
   Check (Same (1, 3.25, 2) = 3.25, "long double");
   Check (Last - First = 599, "difference of pointers");
   Check (First - Last = -599, "negative difference of pointers");
   Check (First + 599 = Last and then Last - 599 = First,
          "pointer and number");
   Finish;
end C_Types_Test;
