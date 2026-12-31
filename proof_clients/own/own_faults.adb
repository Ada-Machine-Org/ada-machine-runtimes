--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with GNAT.IO;
with System;

package body Own_Faults
  with SPARK_Mode
is
   use type System.Address;
   use type Fault_Reports.Word;

   procedure Handle (Report : Fault_Reports.Report) is
   begin
      GNAT.IO.Put (Integer (Report.Number mod 256));
      if Report.Data_Address /= System.Null_Address then
         GNAT.IO.Put (" data");
      end if;
      GNAT.IO.New_Line;
   end Handle;

end Own_Faults;
