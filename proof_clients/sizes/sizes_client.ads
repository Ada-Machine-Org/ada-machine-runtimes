--  The sizes that GNATprove takes for the types are those of the chip, not
--  those of the host. tools/prove.py proves this for chips of 8, 32 and 64
--  bits.
with Interfaces.C;
with System.Storage_Elements;

package Sizes_Client with SPARK_Mode is

   Address_Size : constant := Standard'Address_Size;

   procedure Check (Offset : System.Storage_Elements.Storage_Offset)
     with Global => null;

   pragma Assert (Integer'Size = (if Address_Size = 16 then 16 else 32));
   pragma Assert
     (Interfaces.C.int'Size = Integer'Size
        and then Interfaces.C.long'Size
                   = Integer'Max (Address_Size, 32));
   pragma Assert
     (Long_Float'Size = (if Address_Size = 16 then 32 else 64));

end Sizes_Client;
