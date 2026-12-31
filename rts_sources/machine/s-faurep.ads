--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.Fault_Reports: what the handler of an application for faults of the
--  processor gets to know. An application defines one by a procedure with the
--  external name __gnat_fault_handler:
--
--     procedure Handle (Report : Fault_Reports.Report)
--       with Export, Convention => C,
--            External_Name => "__gnat_fault_handler";
--
--  The runtime has written its line to the console before. The handler runs
--  with interrupts disabled, on the stack of the main program from its start
--  on, and nothing of the program goes on after it: neither the statement that
--  failed nor another task. So it must not wait, use protected objects or let
--  an exception leave it. When it returns, the program stops, or restarts with
--  Restart_On_Fault. A fault in the handler does the same.

package System.Fault_Reports is
   pragma No_Elaboration_Code_All;
   pragma Preelaborate;

   type Word is mod 2 ** System.Word_Size;

   type Report is record
      Number : Word;
      --  What the console shows after "fault": the number of the exception on
      --  Cortex-M, mcause on RISC-V, the number of the vector on Xtensa

      Status : Word;
      --  More about the reason: CFSR on Cortex-M (0 on Armv6-M), mtval on
      --  RISC-V, EXCCAUSE on Xtensa; for an interrupt without a handler on
      --  Xtensa, the lines that wait, one bit for each

      PC : System.Address;
      --  The instruction; Null_Address if it is not known. A write on Cortex-M
      --  may be noticed only some instructions later.

      Caller : System.Address;
      --  The register with the return address: the caller, if the subprogram
      --  has not called another one yet. Null_Address if it is not known.

      Data_Address : System.Address;
      --  What a load or a store wanted to access; Null_Address if it was
      --  something else, or if the processor does not say
   end record
     with Convention => C;

end System.Fault_Reports;
