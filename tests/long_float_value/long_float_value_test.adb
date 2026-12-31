--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Long_Float'Value. On AVR it is a type of 32 bits with tables of its own.

with Checks; use Checks;

procedure Long_Float_Value_Test is
begin
   Check (Long_Float'Value ("0.5") = 0.5, "Long_Float 0.5");
   Check (Long_Float'Value ("-3.14") = -3.14, "Long_Float -3.14");
   Check (Long_Float'Value ("3.0E15") = 3.0E15, "Long_Float 3.0E15");
   Check (Long_Float'Value ("1.7E-30") = 1.7E-30, "Long_Float 1.7E-30");
   Finish;
end Long_Float_Value_Test;
