with System.Storage_Elements; use System.Storage_Elements;

--  For the tests of faults: an address where reading is a fault

package Nowhere is

   Address : constant System.Address :=
     To_Address (Integer_Address'Last - 16#0FFF_FFFF#);
   --  16#F000_0000# for 32 bits; no chip has anything there. The RP2040 has
   --  nothing at 16#EFFF_0000# either, but reading it is not a fault.

end Nowhere;
