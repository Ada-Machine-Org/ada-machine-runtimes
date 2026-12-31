--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
with System.Console;
with System.Machine_Reset;

package body System.Fault_Handling is

   Second : constant State := 16#FA17_0002#;

   procedure Application_Handler (Report : System.Fault_Reports.Report)
     with Import, Convention => C, External_Name => "__gnat_fault_handler";

   procedure Stop
     with No_Return;
   --  Memory keeps its contents over a restart. So the state goes back, or a
   --  fault before the start code clears it would count as one in the handler.

   procedure Stop_Handler (Message : String)
     with No_Return;

   ------------
   -- Finish --
   ------------

   procedure Finish (Report : System.Fault_Reports.Report) is
   begin
      Application_Handler (Report);
      Stop;
   end Finish;

   -----------
   -- Start --
   -----------

   procedure Start is
   begin
      if Now = First then
         Stop_Handler ("fault in the fault handler");
      elsif Now = Second then
         Stop;
      end if;

      Now := First;
   end Start;

   ----------
   -- Stop --
   ----------

   procedure Stop is
   begin
      Now := 0;
      System.Machine_Reset.Stop;
   end Stop;

   ------------------
   -- Stop_Handler --
   ------------------

   procedure Stop_Handler (Message : String) is
   begin
      Now := Second;

      if System.Console.Has_Output then
         System.Console.Put (ASCII.LF);

         for C of Message loop
            System.Console.Put (C);
         end loop;

         System.Console.Put (ASCII.LF);
      end if;

      Stop;
   end Stop_Handler;

   ------------------
   -- Stop_Waiting --
   ------------------

   procedure Stop_Waiting is
   begin
      Stop_Handler ("the fault handler must not wait");
   end Stop_Waiting;

end System.Fault_Handling;
