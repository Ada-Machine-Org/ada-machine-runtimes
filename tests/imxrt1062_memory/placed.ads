with Interfaces; use Interfaces;

package Placed is

   function In_ITCM (X : Unsigned_32) return Unsigned_32
     with No_Inline, Linker_Section => ".itcm.test";

   Buffer : array (1 .. 1000) of Unsigned_32
     with Volatile, Linker_Section => ".ocram.test";

end Placed;
