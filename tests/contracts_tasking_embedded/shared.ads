--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  The protected objects of the test: Jorvik wants them at library level

with GNAT.Bounded_Buffers;
with GNAT.Semaphores;
with System;

package Shared is

   package Buffers is new GNAT.Bounded_Buffers (Integer);

   One   : Buffers.Bounded_Buffer (1, System.Priority'Last);
   Two   : Buffers.Bounded_Buffer (2, System.Priority'Last);
   Seven : Buffers.Bounded_Buffer (7, System.Priority'Last);

   Counting : GNAT.Semaphores.Counting_Semaphore (2, System.Priority'Last);
   Binary   : GNAT.Semaphores.Binary_Semaphore (True, System.Priority'Last);

end Shared;
