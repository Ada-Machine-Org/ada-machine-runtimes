--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
with Interfaces;                 use Interfaces;
with System.BB.Board_Parameters; use System.BB.Board_Parameters;
with System.Storage_Elements;    use System.Storage_Elements;

package body System.Chip_Start
  with SPARK_Mode, Refined_State => (Hardware => NVIC_ISER2)
is
   NVIC_ISER2 : Unsigned_32 with Volatile_Full_Access, Import,
     Address => To_Address (16#E000_E108#);

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      Result : System.Clock_Status.Status;
      OK     : Boolean;
   begin
      System.IMXRT_MPU.Enable;
      System.IMXRT_Clocks.Setup (Result);
      System.Clock_Status.Current := Result;

      if Temperature_Limit /= 0 then
         System.IMXRT_Temperature.Watch (Temperature_Limit, OK);

         --  Without a kernel the vector table leads to System.Faults. With
         --  one, System.BB.Alarm attaches a handler; before that there is
         --  none, and the attempt to call it is a fault as well.

         if OK then
            NVIC_ISER2 :=
              2 ** (System.IMXRT_Temperature.Panic_Interrupt mod 32);
         end if;
      end if;
   end Initialize;

end System.Chip_Start;
