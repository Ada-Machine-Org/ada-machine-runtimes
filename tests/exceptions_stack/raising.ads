with System.Storage_Elements;

package Raising is

   --  In a package of its own, so that the compiler does not adapt the
   --  procedure to its only call

   Lost : exception;

   First, Last : System.Storage_Elements.Integer_Address := 0;
   --  Where the stack was at the first and at the last call

   Sum : Natural := 0;

   procedure Raises (A, B, C, D, E, F, G, H, I, J, K, L : Integer);

   type Numbers is array (1 .. 140) of Integer;
   type Block is record
      Values : Numbers;
   end record
     with Convention => C_Pass_By_Copy;
   --  Above the limit of 510 bytes for Armv6-M. The others have 2047.

   procedure Raises_Large (Item : Block; Index : Integer) with Convention => C;

end Raising;
