--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1

with System.BB.Board_Parameters;
with System.Machine_Reset;
with System.STM32_Clocks;

package body Own_Clocks
  with SPARK_Mode
is
   -----------------
   -- Require_PLL --
   -----------------

   procedure Require_PLL (Exact : out Boolean) is
      Before : constant Status := System.Clock_Status.Current;
   begin
      if System.Clock_Status.Current = Failed then
         System.Machine_Reset.Stop;
      end if;
      pragma Assert (Before = System.Clock_Status.Current);
      pragma Assert (Before /= Failed);
      Exact := Before = PLL_From_HSE;
   end Require_PLL;

   -------------
   -- Restart --
   -------------

   procedure Restart (Good : out Boolean) is
      Result : Status;
   begin
      System.STM32_Clocks.Setup (Result);
      Good := Result in PLL_From_HSE | PLL_From_HSI;
      pragma Assert (if not Good then Result in No_Clock_Unit | Failed);
      pragma Assert
        (if Result = PLL_From_HSE
         then System.BB.Board_Parameters.Use_HSE);
   end Restart;

end Own_Clocks;
