--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
with Interfaces;              use Interfaces;
with System.Storage_Elements; use System.Storage_Elements;

package body System.IMXRT_Temperature
  with SPARK_Mode,
       Refined_State => (Hardware => (CCGR2, TEMPSENSE0, TEMPSENSE1,
                                      TEMPSENSE2, OCOTP_ANA1))
is
   subtype Reg is Unsigned_32;

   CCGR2      : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#400F_C070#);
   TEMPSENSE0 : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#400D_8180#);
   TEMPSENSE1 : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#400D_8190#);
   TEMPSENSE2 : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#400D_8290#);
   OCOTP_ANA1 : Reg with Volatile_Full_Access, Import,
     Address => To_Address (16#401F_44E0#);

   OCOTP_Clock_On : constant := 3 * 2 ** 12;
   POWER_DOWN     : constant := 2 ** 0;
   MEASURE_TEMP   : constant := 2 ** 1;
   PANIC_VALUE    : constant := 2 ** 16;
   Interval       : constant := 16#3FF#;
   --  Between two measurements, in cycles of the 32 kHz clock: 31 ms

   -----------
   -- Watch --
   -----------

   procedure Watch (Limit : Degrees; OK : out Boolean) is
      T     : Reg;
      C     : Calibration;
      Panic : Integer;
   begin
      OK := False;
      T := CCGR2;
      CCGR2 := T or OCOTP_Clock_On;
      T := CCGR2;                     --  wait until the clock is there
      pragma Unreferenced (T);
      T := OCOTP_ANA1;
      C := (Hot_Temperature => Degrees (T and 16#FF#),
            Hot_Count       => Count (Shift_Right (T, 8) and 16#FFF#),
            Room_Count      => Count (Shift_Right (T, 20)));
      if not Is_Valid (C) then
         return;
      end if;
      Panic := Count_At (Limit, C);
      if Panic not in 1 .. 4095 then
         return;
      end if;

      TEMPSENSE0 := POWER_DOWN;       --  no alarm in between
      TEMPSENSE1 := Interval;
      TEMPSENSE2 := Reg (Panic) * PANIC_VALUE;
      TEMPSENSE0 := 0;
      TEMPSENSE0 := MEASURE_TEMP;
      OK := True;
   end Watch;

end System.IMXRT_Temperature;
