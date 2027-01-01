with AVR_Device;
with Interfaces;

package Handlers is

   Count : Interfaces.Unsigned_8 := 0 with Atomic;
   Large : aliased Interfaces.Unsigned_32 := 16#FFFE# with Volatile;
   --  The main program uses Atomic_Load: only GNAT-LLVM allows Atomic for more
   --  than 8 bits (tests/avr_atomic_objects).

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
