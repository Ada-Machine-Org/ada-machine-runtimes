--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  What an application may conclude from GNAT.Bounded_Buffers and
--  GNAT.Semaphores. The elements of a buffer need a default value, else SPARK
--  does not allow the protected object.

pragma Partition_Elaboration_Policy (Sequential);

with GNAT.Bounded_Buffers;
with GNAT.Semaphores;
with System;

package Buffers_Client with SPARK_Mode is

   type Sample is record
      Value : Integer := 0;
   end record;

   package Samples is new GNAT.Bounded_Buffers (Sample);

   Queue : Samples.Bounded_Buffer (8, System.Priority'Last);

   Free : GNAT.Semaphores.Counting_Semaphore (0, System.Priority'Last);
   Lock : GNAT.Semaphores.Binary_Semaphore (True, System.Priority'Last);

   procedure Load (Percent : out Natural)
     with Always_Terminates,
          Global => (Input => Queue),
          Post   => Percent <= 100;
   --  How full the queue is

   procedure Give
     with Always_Terminates, Global => (In_Out => (Free, Lock));

end Buffers_Client;
