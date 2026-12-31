--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Own_Clocks: an application that looks at how its clocks came up.
--  Runtime: light_stm32f4.

with System.Clock_Status;

package Own_Clocks
  with SPARK_Mode
is
   use System.Clock_Status;

   function Is_Exact return Boolean is
     (System.Clock_Status.Current = PLL_From_HSE);
   --  Nothing changes the status after the start, so a function may read it

   procedure Require_PLL (Exact : out Boolean)
     with Post => System.Clock_Status.Current /= Failed
                    and then Exact = Is_Exact;
   --  Stops the program if the PLL does not run

   procedure Restart (Good : out Boolean)
     with Always_Terminates;
   --  Sets the clocks up again, for example after the Stop mode

end Own_Clocks;
