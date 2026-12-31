package body Low_Ceiling is

   protected body Object is

      procedure Change is
      begin
         Value := Value + 1;
      end Change;

   end Object;

end Low_Ceiling;
