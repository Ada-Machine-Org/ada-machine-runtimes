--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  For the family test_lx106: the simulated machine has no clock unit

package body System.Esp_Clocks
  with SPARK_Mode,
       Refined_State => (Hardware => null)
is
   use System.Clock_Status;

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Result : Status;
   begin
      Setup (Result);
      System.Clock_Status.Current := Result;
   end Initialize;

   -----------
   -- Setup --
   -----------

   procedure Setup (Result : out Status) is
   begin
      Result := Not_Run;
   end Setup;

end System.Esp_Clocks;
