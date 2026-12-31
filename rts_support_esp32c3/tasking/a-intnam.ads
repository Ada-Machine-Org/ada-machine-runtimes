--  SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
--
--  Ada.Interrupts.Names for the ESP32-C3: the peripheral sources. The value is
--  the number of the source in Espressif's documentation + 1. It is not a line
--  of the processor: the runtime chooses that by the priority of the handler.
--
--  Names and numbers from ESP-IDF, commit 30aaf64, components/soc/esp32c3/
--  include/soc/interrupts.h.

package Ada.Interrupts.Names is

   --  All identifiers in this unit are implementation defined

   pragma Implementation_Defined;

   WIFI_MAC_Interrupt             : constant Interrupt_ID := 1;
   WIFI_MAC_NMI_Interrupt         : constant Interrupt_ID := 2;
   WIFI_PWR_Interrupt             : constant Interrupt_ID := 3;
   WIFI_BB_Interrupt              : constant Interrupt_ID := 4;
   BT_MAC_Interrupt               : constant Interrupt_ID := 5;
   BT_BB_Interrupt                : constant Interrupt_ID := 6;
   BT_BB_NMI_Interrupt            : constant Interrupt_ID := 7;
   RWBT_Interrupt                 : constant Interrupt_ID := 8;
   RWBLE_Interrupt                : constant Interrupt_ID := 9;
   RWBT_NMI_Interrupt             : constant Interrupt_ID := 10;
   RWBLE_NMI_Interrupt            : constant Interrupt_ID := 11;
   I2C_MASTER_Interrupt           : constant Interrupt_ID := 12;
   SLC0_Interrupt                 : constant Interrupt_ID := 13;
   SLC1_Interrupt                 : constant Interrupt_ID := 14;
   APB_CTRL_Interrupt             : constant Interrupt_ID := 15;
   UHCI0_Interrupt                : constant Interrupt_ID := 16;
   GPIO_Interrupt                 : constant Interrupt_ID := 17;
   GPIO_NMI_Interrupt             : constant Interrupt_ID := 18;
   SPI1_Interrupt                 : constant Interrupt_ID := 19;
   SPI2_Interrupt                 : constant Interrupt_ID := 20;
   I2S0_Interrupt                 : constant Interrupt_ID := 21;
   UART0_Interrupt                : constant Interrupt_ID := 22;
   UART1_Interrupt                : constant Interrupt_ID := 23;
   LEDC_Interrupt                 : constant Interrupt_ID := 24;
   EFUSE_Interrupt                : constant Interrupt_ID := 25;
   TWAI_Interrupt                 : constant Interrupt_ID := 26;
   USB_SERIAL_JTAG_Interrupt      : constant Interrupt_ID := 27;
   RTC_CORE_Interrupt             : constant Interrupt_ID := 28;
   RMT_Interrupt                  : constant Interrupt_ID := 29;
   I2C_EXT0_Interrupt             : constant Interrupt_ID := 30;
   TIMER1_Interrupt               : constant Interrupt_ID := 31;
   TIMER2_Interrupt               : constant Interrupt_ID := 32;
   TG0_T0_LEVEL_Interrupt         : constant Interrupt_ID := 33;
   TG0_WDT_LEVEL_Interrupt        : constant Interrupt_ID := 34;
   TG1_T0_LEVEL_Interrupt         : constant Interrupt_ID := 35;
   TG1_WDT_LEVEL_Interrupt        : constant Interrupt_ID := 36;
   CACHE_IA_Interrupt             : constant Interrupt_ID := 37;
   SYSTIMER_TARGET0_Interrupt     : constant Interrupt_ID := 38;
   SYSTIMER_TARGET1_Interrupt     : constant Interrupt_ID := 39;
   SYSTIMER_TARGET2_Interrupt     : constant Interrupt_ID := 40;
   SPI_MEM_REJECT_CACHE_Interrupt : constant Interrupt_ID := 41;
   ICACHE_PRELOAD0_Interrupt      : constant Interrupt_ID := 42;
   ICACHE_SYNC0_Interrupt         : constant Interrupt_ID := 43;
   APB_ADC_Interrupt              : constant Interrupt_ID := 44;
   DMA_CH0_Interrupt              : constant Interrupt_ID := 45;
   DMA_CH1_Interrupt              : constant Interrupt_ID := 46;
   DMA_CH2_Interrupt              : constant Interrupt_ID := 47;
   RSA_Interrupt                  : constant Interrupt_ID := 48;
   AES_Interrupt                  : constant Interrupt_ID := 49;
   SHA_Interrupt                  : constant Interrupt_ID := 50;
   FROM_CPU_INTR0_Interrupt       : constant Interrupt_ID := 51;
   FROM_CPU_INTR1_Interrupt       : constant Interrupt_ID := 52;
   FROM_CPU_INTR2_Interrupt       : constant Interrupt_ID := 53;
   FROM_CPU_INTR3_Interrupt       : constant Interrupt_ID := 54;
   ASSIST_DEBUG_Interrupt         : constant Interrupt_ID := 55;
   DMA_APBPERI_PMS_Interrupt      : constant Interrupt_ID := 56;
   CORE0_IRAM0_PMS_Interrupt      : constant Interrupt_ID := 57;
   CORE0_DRAM0_PMS_Interrupt      : constant Interrupt_ID := 58;
   CORE0_PIF_PMS_Interrupt        : constant Interrupt_ID := 59;
   CORE0_PIF_PMS_SIZE_Interrupt   : constant Interrupt_ID := 60;
   BAK_PMS_VIOLATE_Interrupt      : constant Interrupt_ID := 61;
   CACHE_CORE0_ACS_Interrupt      : constant Interrupt_ID := 62;

end Ada.Interrupts.Names;
