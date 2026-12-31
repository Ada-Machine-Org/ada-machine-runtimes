--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

--  Fortran_Client: what an application can prove with the contracts of
--  Interfaces.Fortran, which the profile embedded has

package Fortran_Client with SPARK_Mode is

   procedure Convert (Text : String);

   procedure Fill (Text : String) with
     Pre => Text'Length in 1 .. 10;

end Fortran_Client;
