with Fault_Reports; use Fault_Reports;
with System;        use System;
with System.Storage_Elements; use System.Storage_Elements;

package Expected is

   function Is_Right (R : Report; Nowhere : Address) return Boolean is
     (R.Number = 5
      and then R.Status = Word (To_Integer (Nowhere))
      and then R.Data_Address = Nowhere);
   --  Load access fault

end Expected;
