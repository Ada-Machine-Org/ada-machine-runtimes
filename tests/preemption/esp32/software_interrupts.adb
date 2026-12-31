with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;

package body Software_Interrupts is

   FROM_CPU : array (First .. Second) of Unsigned_32
     with Volatile_Components, Import, Address => To_Address (16#3FF0_00DC#);

   procedure Set (Which : Interrupt_ID) is
   begin
      FROM_CPU (Which) := 1;
   end Set;

   procedure Clear (Which : Interrupt_ID) is
   begin
      FROM_CPU (Which) := 0;

      while FROM_CPU (Which) /= 0 loop
         null;
      end loop;
   end Clear;

end Software_Interrupts;
