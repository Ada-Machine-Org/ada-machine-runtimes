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

with Interfaces;
with Rts_Config;
with System.BB.MCU_Parameters;

package System.IMXRT_MPU
  with SPARK_Mode,
       Abstract_State => (Hardware with External),
       Initializes    => Hardware
is
   pragma Preelaborate;

   procedure Enable
     with Global => (In_Out => Hardware), Always_Terminates;
   --  Sets the regions up and turns the unit and both caches on

private
   package MCU renames System.BB.MCU_Parameters;
   package Cfg renames Rts_Config.Cfg;
   use type Cfg.Code_Memory_Kind;
   use type Interfaces.Unsigned_32;

   subtype Reg is Interfaces.Unsigned_32;

   type Region_Number is range 0 .. 15;
   type Region is record
      Base       : Reg;
      Attributes : Reg;    --  as MPU_RASR
   end record;

   --  Size of a region: a power of two. Each eighth of it can be left out.

   function Covering (KB : Reg) return Reg is
     (if KB <= 32 then 32 elsif KB <= 64 then 64 elsif KB <= 128 then 128
      elsif KB <= 256 then 256 else 512)
     with Pre  => KB in 32 .. 512,
          Post => Covering'Result in 32 | 64 | 128 | 256 | 512
                  and then Covering'Result >= KB;
   --  The smallest size of a region in KB that has room for a part of FlexRAM

   function Size_Bits (KB : Reg) return Reg is
     (case KB is when 32 => 14 * 2, when 64 => 15 * 2, when 128 => 16 * 2,
                 when 256 => 17 * 2, when others => 18 * 2)
     with Pre => KB in 32 | 64 | 128 | 256 | 512,
          Post => 2 ** (Natural (Size_Bits'Result / 2) + 1) = KB * 1024;
   --  The field SIZE of MPU_RASR

   function Unused_Eighths (KB : Reg) return Reg is
     ((16#FF# * 2 ** Natural ((KB * 8 + Covering (KB) - 1) / Covering (KB))
         and 16#FF#) * 2 ** 8)
     with Pre => KB in 32 .. 512;
   --  The field SRD of MPU_RASR: the eighths after the end of the memory

   Region_On     : constant := 1;
   No_Execute    : constant := 2 ** 28;
   No_Access     : constant := 0;
   Read_Only     : constant := 6 * 2 ** 24;
   Read_Write    : constant := 3 * 2 ** 24;
   Device_Memory : constant := 1 * 2 ** 16;                 --  B
   Not_Cached    : constant := 1 * 2 ** 19;                 --  TEX = 1
   Write_Back    : constant := 1 * 2 ** 19 + 3 * 2 ** 16;   --  TEX = 1, C, B
   Size_32_B     : constant := 4 * 2;
   Size_128_KB   : constant := 16 * 2;
   Size_512_KB   : constant := 18 * 2;
   Size_1_MB     : constant := 19 * 2;
   Size_64_MB    : constant := 25 * 2;
   Size_4_GB     : constant := 31 * 2;

   Size_Flash    : constant := (if MCU.Flash_MB = 2 then 20 * 2
                                elsif MCU.Flash_MB = 8 then 22 * 2
                                else 23 * 2);

   function Regions (N : Region_Number) return Region is
     (case N is
         when 0 => (0, Region_On or Size_4_GB or No_Execute or No_Access),
         when 1 => (0, Region_On or Size_Bits (Covering (MCU.ITCM_KB))
                      or Unused_Eighths (MCU.ITCM_KB)
                      or Not_Cached or Read_Only),
         when 2 => (0, Region_On or Size_32_B or No_Execute or No_Access),
         when 3 => (16#0020_0000#,
                    Region_On or Size_128_KB or Not_Cached or Read_Only),
         when 4 => (16#2000_0000#,
                    Region_On or Size_Bits (Covering (MCU.DTCM_KB))
                      or Unused_Eighths (MCU.DTCM_KB)
                      or Not_Cached or Read_Write or No_Execute),
         when 5 => (16#2020_0000#,
                    Region_On or Size_512_KB or Read_Write
                      or (if Rts_Config.OCRAM_Cached then Write_Back
                          else Not_Cached)
                      or (if Cfg.Code_Memory = Cfg.Ocram then 0
                          else No_Execute)),
         when 6 => (16#4000_0000#,
                    Region_On or Size_64_MB or Device_Memory or Read_Write
                      or No_Execute),
         when 7 => (16#6000_0000#,
                    Region_On or Size_Flash or Write_Back or Read_Only),
         when 8 => (16#E000_0000#,
                    Region_On or Size_1_MB or Device_Memory or Read_Write
                      or No_Execute),
         when others => (0, 0));

end System.IMXRT_MPU;
