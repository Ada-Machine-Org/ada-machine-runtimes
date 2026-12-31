with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;

package body Test_Interrupt is

   SYSTEM_CPU_INTR_FROM_CPU_0 : Unsigned_32
     with Volatile, Import, Address => To_Address (16#600C_0028#);

   protected body Handler is

      entry Wait when Seen is
      begin
         Seen := False;
      end Wait;

      function Count return Natural is (N);

      procedure Handle is
      begin
         SYSTEM_CPU_INTR_FROM_CPU_0 := 0;
         N    := N + 1;
         Seen := True;
      end Handle;

   end Handler;

   procedure Trigger is
   begin
      SYSTEM_CPU_INTR_FROM_CPU_0 := 1;
   end Trigger;

end Test_Interrupt;
