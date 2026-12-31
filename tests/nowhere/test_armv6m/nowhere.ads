with System.Storage_Elements; use System.Storage_Elements;

--  For the tests of faults: an address where reading is a fault

package Nowhere is

   Address : constant System.Address := To_Address (16#EFFF_0000#);
   --  The nRF51 of the machine microbit in QEMU has something from
   --  16#F000_0000# on

end Nowhere;
