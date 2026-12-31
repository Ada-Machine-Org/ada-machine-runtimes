with System.Multiprocessors; use System.Multiprocessors;

package body Tasks_Client with SPARK_Mode is

   ----------
   -- Wake --
   ----------

   procedure Wake (On : Boolean) is
   begin
      if On then
         Set_True (Start);
      else
         Set_False (Start);
      end if;
   end Wake;

   ---------------
   -- Self_Test --
   ---------------

   procedure Self_Test (Alive : out Boolean) is
      Me : constant Task_Id := Current_Task;
      Terminated : Boolean;
   begin
      pragma Assert (Me /= Null_Task_Id);
      Terminated := Is_Terminated (Me);
      Alive := Activation_Is_Complete (Me);
      Alive := Alive and then not Terminated;
      pragma Assert (Image (Me) = "");
      pragma Assert (Image (Me)'Length = 0);
   end Self_Test;

   ----------------
   -- Identities --
   ----------------

   procedure Identities (A, B, C : Task_Id) is
   begin
      pragma Assert (A = A);
      pragma Assert ((A = B) = (B = A));
      pragma Assert (if A = B and then B = C then A = C);
      pragma Assert (if A = Null_Task_Id and then B = A
                     then B = Null_Task_Id);
   end Identities;

   ----------------
   -- Processors --
   ----------------

   procedure Processors is
      Last : constant CPU := Number_Of_CPUs;
   begin
      pragma Assert (Last = 1);
      pragma Assert (Last = CPU'Last);
   end Processors;

end Tasks_Client;
