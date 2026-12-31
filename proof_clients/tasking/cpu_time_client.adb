with Ada.Execution_Time.Interrupts;
with Ada.Task_Identification;       use Ada.Task_Identification;

package body CPU_Time_Client with SPARK_Mode is

   -----------------
   -- Budget_Left --
   -----------------

   procedure Budget_Left (Budget : Time_Span; Left : out Time_Span) is
      Me   : constant Task_Id := Current_Task;
      Used : constant CPU_Time := Clock (Me);
      Stop : constant CPU_Time := Time_Of (0, Budget);
   begin
      pragma Assert (Used >= Time_Of (0));
      if Used < Stop then
         Left := Stop - Used;
         pragma Assert (Left > Time_Span_Zero);
      else
         Left := Time_Span_Zero;
      end if;
   end Budget_Left;

   -----------
   -- Order --
   -----------

   procedure Order (A, B : CPU_Time; D : Time_Span) is
      SC : Seconds_Count;
      TS : Time_Span;
   begin
      pragma Assert ((A < B) = (B > A));
      pragma Assert ((A <= B) = not (B < A));
      pragma Assert (if A = B then A <= B);
      pragma Assert (Time_Of (1, Milliseconds (500)) > Time_Of (1));
      pragma Assert (A >= Time_Of (0));
      if A <= Time_Of (1_000)
        and then D > Time_Span_Zero and then D < Seconds (1)
      then
         pragma Assert (A + D > A);
         pragma Assert ((A + D) - A = D);
         pragma Assert (D + A <= Time_Of (1_001));
         pragma Assert ((A + D) - D <= A);
         Split (A, SC, TS);
         pragma Assert (SC <= 1_000);
         pragma Assert (TS >= Time_Span_Zero and then TS < Seconds (1));
         pragma Assert (Time_Of (SC, TS) <= A);
      end if;
   end Order;

   ----------
   -- Copy --
   ----------

   procedure Copy (A : CPU_Time; B : out CPU_Time) is
      SC : Seconds_Count;
      TS : Time_Span;
   begin
      Split (A, SC, TS);
      pragma Assert (SC <= 2 ** 64 / 50_000);
      B := Time_Of (SC, TS);
   end Copy;

   -------------
   -- Restore --
   -------------

   procedure Restore (SC : Seconds_Count; A : out CPU_Time) is
   begin
      A := Time_Of (SC);
   end Restore;

   --------------------
   -- Interrupt_Load --
   --------------------

   procedure Interrupt_Load
     (Interrupt : Ada.Interrupts.Interrupt_ID; Share : out Duration)
   is
      Used : constant CPU_Time :=
        Ada.Execution_Time.Interrupts.Clock (Interrupt);
      All_Used : constant CPU_Time := Clock_For_Interrupts;
   begin
      pragma Assert (Ada.Execution_Time.Interrupts.Supported (Interrupt));
      pragma Assert (All_Used + Seconds (1) > All_Used);
      Share := To_Duration (Used - Time_Of (0));
   end Interrupt_Load;

end CPU_Time_Client;
