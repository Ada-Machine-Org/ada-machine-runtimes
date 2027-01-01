package body Steps is

   procedure Step (Number : Integer) is
   begin
      case Number is
         when 0      => Done := Done + 7;
         when 1      => Done := Done * 2;
         when 2      => Done := Done - 3;
         when 3      => Done := 17 - Done;
         when 4      => Done := Done / 2;
         when 5      => Done := 100 - Done;
         when 6      => Done := Done + Number;
         when 7      => Done := abs (Done - 90);
         when 8      => Done := Done * 3;
         when 9      => Done := Done mod 50;
         when others => Done := -1;
      end case;
   end Step;

end Steps;
