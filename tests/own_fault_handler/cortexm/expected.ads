with Fault_Reports; use Fault_Reports;
with System;        use System;
with System.Storage_Elements;

package Expected is

   CPUID : Word
     with Volatile, Import,
          Address => System.Storage_Elements.To_Address (16#E000_ED00#);

   function Is_V6 return Boolean is ((CPUID / 2 ** 16) mod 16 = 16#C#);

   function Is_Right (R : Report; Nowhere : Address) return Boolean is
     (if Is_V6 then R.Number = 3
        and then ((R.Status = 0 and then R.Data_Address = Null_Address)
                  or else (R.Status = 16#82# and then R.Data_Address = Nowhere))
      else R.Data_Address = Nowhere
        and then ((R.Number = 3 and then R.Status = 16#8200#)
                  or else (R.Number = 4 and then R.Status = 16#82#)));
   --  HardFault, from a precise bus fault with a valid address. Renode makes a
   --  memory management fault of it. Armv6-M has no more than the number.

end Expected;
