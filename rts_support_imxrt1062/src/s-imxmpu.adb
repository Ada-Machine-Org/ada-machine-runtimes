--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Attributes of the regions and order of the steps: Armv7-M Architecture
--  Reference Manual, B3.5 and B2.2

with Interfaces; use Interfaces;
with Rts_Config;
with System.BB.MCU_Parameters;
with System.IMXRT_MPU.Registers;

package body System.IMXRT_MPU
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.MPU_CTRL, Registers.MPU_RNR, Registers.MPU_RBAR,
            Registers.MPU_RASR, Registers.SCB_CCR, Registers.SCB_CSSELR,
            Registers.SCB_ICIALLU, Registers.SCB_DCISW))
is
   use Registers;

   package MCU renames System.BB.MCU_Parameters;
   package Cfg renames Rts_Config.Cfg;
   use type Cfg.Code_Memory_Kind;

   subtype Reg is Unsigned_32;

   type Region_Number is range 0 .. 15;
   type Region is record
      Base       : Reg;
      Attributes : Reg;    --  as MPU_RASR
   end record;

   Size_Unit : constant := 2 ** MPU_RASR_SIZE_Shift;

   --  Size of a region: a power of two. Each eighth of it can be left out.

   function Covering (KB : Reg) return Reg is
     (if KB <= 32 then 32 elsif KB <= 64 then 64 elsif KB <= 128 then 128
      elsif KB <= 256 then 256 else 512)
     with Pre  => KB in 32 .. 512,
          Post => Covering'Result in 32 | 64 | 128 | 256 | 512
                  and then Covering'Result >= KB;
   --  The smallest size of a region in KB that has room for a part of FlexRAM

   function Size_Bits (KB : Reg) return Reg is
     ((case KB is when 32 => 14, when 64 => 15, when 128 => 16,
                  when 256 => 17, when others => 18) * Size_Unit)
     with Pre => KB in 32 | 64 | 128 | 256 | 512,
          Post => 2 ** (Natural (Size_Bits'Result / Size_Unit) + 1)
                  = KB * 1024;
   --  The field SIZE of MPU_RASR

   function Unused_Eighths (KB : Reg) return Reg is
     ((16#FF# * 2 ** Natural ((KB * 8 + Covering (KB) - 1) / Covering (KB))
         and 16#FF#) * 2 ** MPU_RASR_SRD_Shift)
     with Pre => KB in 32 .. 512;
   --  The field SRD of MPU_RASR: the eighths after the end of the memory

   --  The SVD does not name the values of AP, TEX and SIZE

   Region_On     : constant Reg := MPU_RASR_ENABLE;
   No_Execute    : constant Reg := MPU_RASR_XN;
   No_Access     : constant Reg := 0;
   Read_Only     : constant Reg := 6 * 2 ** MPU_RASR_AP_Shift;
   Read_Write    : constant Reg := 3 * 2 ** MPU_RASR_AP_Shift;
   Device_Memory : constant Reg := MPU_RASR_B;
   Not_Cached    : constant Reg := 1 * 2 ** MPU_RASR_TEX_Shift;    --  normal
   Write_Back    : constant Reg := Not_Cached or MPU_RASR_C or MPU_RASR_B;
   Size_32_B     : constant := 4 * Size_Unit;
   Size_128_KB   : constant := 16 * Size_Unit;
   Size_512_KB   : constant := 18 * Size_Unit;
   Size_1_MB     : constant := 19 * Size_Unit;
   Size_64_MB    : constant := 25 * Size_Unit;
   Size_4_GB     : constant := 31 * Size_Unit;

   Size_Flash    : constant := (if MCU.Flash_MB = 2 then 20 * Size_Unit
                                elsif MCU.Flash_MB = 8 then 22 * Size_Unit
                                else 23 * Size_Unit);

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

   --  Data cache: 32 KB, 4 ways, lines of 32 bytes
   type Way_Number is range 0 .. 3;
   type Set_Number is range 0 .. 255;

   procedure Barrier
     with Import, Convention => C, External_Name => "__imxrt_barrier",
          Global => null, Always_Terminates;
   --  dsb and isb; see boot.S

   ------------
   -- Enable --
   ------------

   procedure Enable is
      T : Reg;
   begin
      Barrier;
      MPU_CTRL := 0;
      for N in Region_Number loop
         MPU_RNR  := Reg (N);
         MPU_RASR := 0;
         MPU_RBAR := Regions (N).Base;
         MPU_RASR := Regions (N).Attributes;
      end loop;
      MPU_CTRL := MPU_CTRL_ENABLE;
      --  Faults and NMI run without the unit, everything else has no default
      Barrier;

      --  After a reset the caches are off, and their contents are random. If
      --  one is on, a debugger started the program: it must not lose data.

      T := SCB_CCR;
      if (T and SCB_CCR_IC) = 0 then
         SCB_ICIALLU := 0;
         Barrier;
         SCB_CCR := T or SCB_CCR_IC;
         Barrier;
      end if;

      T := SCB_CCR;
      if (T and SCB_CCR_DC) = 0 then
         SCB_CSSELR := 0;
         Barrier;
         for Set in Set_Number loop
            for Way in Way_Number loop
               SCB_DCISW := Reg (Way) * 2 ** SCB_DCISW_WAY_Shift
                 or Reg (Set) * 2 ** SCB_DCISW_SET_Shift;
            end loop;
         end loop;
         Barrier;
         T := SCB_CCR;
         SCB_CCR := T or SCB_CCR_DC;
         Barrier;
      end if;
   end Enable;

end System.IMXRT_MPU;
