with AVR_Device;
with Interfaces;

package Objects is

   Half  : Interfaces.Unsigned_16 := 16#FF# with Atomic;
   Whole : Interfaces.Unsigned_32 := 16#00FF_FFFF# with Atomic;
   --  The first interrupts change all bytes

   Count : Interfaces.Unsigned_8 := 0 with Atomic;

   procedure Start;
   --  Timer 1 overflows every 65536 clocks

   procedure Overflow
     with Export, Convention => C,
          External_Name => AVR_Device.Vectors.TIMER1_OVF;
   pragma Machine_Attribute (Overflow, "signal");

end Objects;
