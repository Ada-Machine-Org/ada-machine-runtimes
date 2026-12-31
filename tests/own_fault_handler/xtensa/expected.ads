with Fault_Reports; use Fault_Reports;
with System;        use System;

package Expected is

   function Is_Right (R : Report; Nowhere : Address) return Boolean is
     (R.Number = 9 and then R.Status = 15 and then R.Data_Address = Nowhere);
   --  A load from an address that the bus refuses

end Expected;
