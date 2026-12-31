with Interfaces;

--  Variables with addresses of their own, in .data and .bss

package Tiny_Data is

   Initialized : Interfaces.Integer_16 := 16#1234# with Volatile;
   Zero        : Interfaces.Integer_16 := 0 with Volatile;

   Result : Interfaces.Unsigned_16 := 0
     with Volatile, Export, Convention => C, External_Name => "test_result";
   --  A bit for each check that is not good, and bit 15 at the end

end Tiny_Data;
