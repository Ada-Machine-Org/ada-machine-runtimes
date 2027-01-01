--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  System.IMXRT_MPU: the memory protection unit and the caches of a Teensy 4.
--
--  A higher number wins where two regions overlap.
--
--    0  everything  no access. Without it, the processor could read ahead at
--                   addresses that no region covers (erratum 1013783 of Arm,
--                   ERR011573 of NXP), and the FlexSPI and SEMC areas without
--                   a chip would hang the bus.
--    1  ITCM        code, not writable
--    2  0 .. 31     no access: null pointers
--    3  boot ROM    for its flash programming interface
--    4  DTCM        data, not cached by its nature, no code
--    5  OCRAM       cached write-back, or not cached (OCRAM_Cached); code only
--                   if the program runs there (Code_Memory)
--    6  peripherals
--    7  flash       code and constants, cached, not writable
--    8  registers of the processor. It allows them without a region, too, but
--                   not every simulator knows that.
--
--  Regions 9 to 15 are free for the application, for example for the PSRAM
--  of a Teensy 4.1.

pragma Restrictions (No_Elaboration_Code);

package System.IMXRT_MPU
  with SPARK_Mode,
       Abstract_State => (Hardware with External),
       Initializes    => Hardware
is
   pragma Preelaborate;

   procedure Enable
     with Global => (In_Out => Hardware), Always_Terminates;
   --  Sets the regions up and turns the unit and both caches on

end System.IMXRT_MPU;
