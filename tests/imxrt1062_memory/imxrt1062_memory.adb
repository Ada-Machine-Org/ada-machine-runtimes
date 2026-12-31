with Ada.Text_IO;             use Ada.Text_IO;
with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;
with Checks;                  use Checks;
with Placed;                  use Placed;

procedure IMXRT1062_Memory is

   Clock_Status : constant Unsigned_32
     with Volatile, Import, External_Name => "__clock_status";
   --  System.Clock_Status

   function Register (Address : Integer_Address) return Unsigned_32 is
      R : Unsigned_32 with Volatile, Import, Address => To_Address (Address);
   begin
      return R;
   end Register;

   Address : Integer_Address := To_Integer (In_ITCM'Address) with Volatile;
   Sum     : Unsigned_32 := 0;
begin
   Check (Clock_Status = 1, "voltage and clocks");
   Check (Address in 16#20# .. 16#7_FFFF#, "section .itcm is in the ITCM");
   Check (In_ITCM (14) = 43, "and its code has been copied");

   Address := To_Integer (Buffer'Address);
   Check (Address in 16#2020_0000# .. 16#2027_FFFF#, "section .ocram");
   for J in Buffer'Range loop
      Buffer (J) := Unsigned_32 (J);
   end loop;
   for X of Buffer loop
      Sum := Sum + X;
   end loop;
   Check (Sum = 500_500, "OCRAM can be written");

   Check (Register (16#E000_ED94#) = 1, "memory protection is on");
   Finish;

   --  Nothing is there: the processor must not even ask the bus

   Address := 0;
   Put_Line (Register (Address)'Image);
   Put_Line ("FAILED: a null pointer can be read");
end IMXRT1062_Memory;
