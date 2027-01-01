--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
with Interfaces; use Interfaces;
with System.IMXRT_Temperature.Registers;

package body System.IMXRT_Temperature
  with SPARK_Mode,
       Refined_State =>
         (Hardware =>
           (Registers.CCM_CCGR2, Registers.TEMPMON_TEMPSENSE0,
            Registers.TEMPMON_TEMPSENSE1, Registers.TEMPMON_TEMPSENSE2,
            Registers.OCOTP_ANA1))
is
   use Registers;

   subtype Reg is Unsigned_32;

   Interval : constant := 16#3FF#;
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
      T := CCM_CCGR2;
      CCM_CCGR2 := T or CCM_CCGR2_CG6;
      T := CCM_CCGR2;                 --  wait until the clock is there
      pragma Unreferenced (T);
      T := OCOTP_ANA1;
      C := (Hot_Temperature => Degrees (T and OCOTP_ANA1_HOT_TEMP),
            Hot_Count       => Count
              (Shift_Right (T and OCOTP_ANA1_HOT_COUNT,
                            OCOTP_ANA1_HOT_COUNT_Shift)),
            Room_Count      => Count
              (Shift_Right (T and OCOTP_ANA1_ROOM_COUNT,
                            OCOTP_ANA1_ROOM_COUNT_Shift)));
      if not Is_Valid (C) then
         return;
      end if;
      Panic := Count_At (Limit, C);
      if Panic not in 1 .. 4095 then
         return;
      end if;

      --  Off, so that there is no alarm in between

      TEMPMON_TEMPSENSE0 := TEMPMON_TEMPSENSE0_POWER_DOWN;
      TEMPMON_TEMPSENSE1 := Interval;
      TEMPMON_TEMPSENSE2 :=
        Reg (Panic) * 2 ** TEMPMON_TEMPSENSE2_PANIC_ALARM_VALUE_Shift;
      TEMPMON_TEMPSENSE0 := 0;
      TEMPMON_TEMPSENSE0 := TEMPMON_TEMPSENSE0_MEASURE_TEMP;
      OK := True;
   end Watch;

end System.IMXRT_Temperature;
