with Ada.Containers.Bounded_Holders;

--  The instance is in another unit than its use, where the size of a holder is
--  not known.

package Variants is

   type Variant (Full : Boolean := False) is record
      case Full is
         when True  => Value : Integer := 5;
         when False => null;
      end case;
   end record;

   package Holders is new Ada.Containers.Bounded_Holders (Variant);

end Variants;
