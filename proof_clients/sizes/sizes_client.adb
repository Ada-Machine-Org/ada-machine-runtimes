package body Sizes_Client with SPARK_Mode is

   procedure Check (Offset : System.Storage_Elements.Storage_Offset) is
      use type System.Storage_Elements.Storage_Offset;
   begin
      pragma Assert
        (Long_Long_Integer (Offset) in
           -(2 ** (Address_Size - 1)) .. 2 ** (Address_Size - 1) - 1);
      pragma Assert
        (if Address_Size <= 32
         then Long_Long_Integer (Offset) * 2 / 2
                = Long_Long_Integer (Offset));
   end Check;

end Sizes_Client;
