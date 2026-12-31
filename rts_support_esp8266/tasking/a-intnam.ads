--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Ada.Interrupts.Names for the ESP8266: the interrupt lines of the processor,
--  each with its number + 1. Names and numbers from ETS_*_INUM in
--  components/esp8266/include/rom/ets_sys.h of ESP8266_RTOS_SDK, commit
--  858c7c2; lines 6 and 7 from core-isa.h of the LX106.

package Ada.Interrupts.Names is

   --  All identifiers in this unit are implementation defined

   pragma Implementation_Defined;

   SLC_Interrupt        : constant Interrupt_ID := 2;    --  DMA of I2S, SDIO
   SPI_Interrupt        : constant Interrupt_ID := 3;
   GPIO_Interrupt       : constant Interrupt_ID := 5;
   UART_Interrupt       : constant Interrupt_ID := 6;    --  both UARTs
   CCOMPARE0_Interrupt  : constant Interrupt_ID := 7;    --  belongs to the
                                                         --  runtime
   Software_Interrupt   : constant Interrupt_ID := 8;    --  INTSET
   WDT_Interrupt        : constant Interrupt_ID := 9;
   FRC_TIMER1_Interrupt : constant Interrupt_ID := 10;

end Ada.Interrupts.Names;
