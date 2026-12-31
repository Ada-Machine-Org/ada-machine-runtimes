with AVR_Device;
with Interfaces;

package Handlers is

   Count : Interfaces.Unsigned_16 := 0 with Atomic;
   Large : Interfaces.Unsigned_32 := 16#FFFE# with Atomic;

   Runs : Interfaces.Unsigned_16 with Volatile;
   pragma Linker_Section (Runs, ".noinit.runs");
   --  A restart does not clear it

   procedure Start;
   --  Timer 1 overflows every 65536 clocks

   procedure Overflow
     with Export, Convention => C,
          External_Name => AVR_Device.Vectors.TIMER1_OVF;
   pragma Machine_Attribute (Overflow, "signal");

end Handlers;
