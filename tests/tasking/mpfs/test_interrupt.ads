with Ada.Interrupts;
with Rts_Config;
with System;

--  An interrupt that software can raise: the end of a transfer of channel 0 of
--  the DMA controller, which PolarFire SoC and FU540 share

package Test_Interrupt is

   use type Rts_Config.Cfg.Device_Kind;

   Available : constant Boolean := True;

   Number : constant Ada.Interrupts.Interrupt_ID :=
     (if Rts_Config.Cfg.Device = Rts_Config.Cfg.Polarfire_Soc then 5 else 23);

   protected Handler with Interrupt_Priority => System.Interrupt_Priority'First
   is
      entry Wait;
      function Count return Natural;
   private
      procedure Handle
        with Attach_Handler => Number;
      Seen : Boolean := False;
      N    : Natural := 0;
   end Handler;

   procedure Trigger;

end Test_Interrupt;
