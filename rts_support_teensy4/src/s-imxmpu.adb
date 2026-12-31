--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Registers and order of the steps: Armv7-M Architecture Reference Manual,
--  B3.5 and B2.2

with System.Storage_Elements; use System.Storage_Elements;

package body System.IMXRT_MPU
  with SPARK_Mode,
       Refined_State => (Hardware => (MPU_CTRL, MPU_RNR, MPU_RBAR, MPU_RASR,
                                      SCB_CCR, SCB_CSSELR, SCB_ICIALLU,
                                      SCB_DCISW))
is
   MPU_CTRL    : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#E000_ED94#);
   MPU_RNR     : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#E000_ED98#);
   MPU_RBAR    : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#E000_ED9C#);
   MPU_RASR    : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#E000_EDA0#);

   SCB_CCR     : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#E000_ED14#);
   SCB_CSSELR  : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#E000_ED84#);
   SCB_ICIALLU : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#E000_EF50#);
   SCB_DCISW   : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#E000_EF60#);

   CCR_DC : constant := 2 ** 16;
   CCR_IC : constant := 2 ** 17;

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
      MPU_CTRL := 1;
      --  Faults and NMI run without the unit, everything else has no default
      Barrier;

      --  After a reset the caches are off, and their contents are random. If
      --  one is on, a debugger started the program: it must not lose data.

      T := SCB_CCR;
      if (T and CCR_IC) = 0 then
         SCB_ICIALLU := 0;
         Barrier;
         SCB_CCR := T or CCR_IC;
         Barrier;
      end if;

      T := SCB_CCR;
      if (T and CCR_DC) = 0 then
         SCB_CSSELR := 0;
         Barrier;
         for Set in Set_Number loop
            for Way in Way_Number loop
               SCB_DCISW := Reg (Way) * 2 ** 30 or Reg (Set) * 2 ** 5;
            end loop;
         end loop;
         Barrier;
         T := SCB_CCR;
         SCB_CCR := T or CCR_DC;
         Barrier;
      end if;
   end Enable;

end System.IMXRT_MPU;
