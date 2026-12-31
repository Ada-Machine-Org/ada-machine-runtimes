/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * RAM of the ESP32-C3 and the entry points of its boot ROM.
 *
 * The RAM has two addresses: instructions at 0x40380000, data at 0x3FC80000.
 * Code can only be loaded and stored in whole words, so constants belong to the
 * other side. Each byte may be used on one side only: after a part for one
 * side comes a gap of the same size on the other.
 *
 * From 0x3FCDE700 on, the RAM belongs to the variables of the ROM. Below it are
 * the stack and the buffers of the ROM. They are free as soon as the program
 * runs, but the ROM must not load over them. For a download over the serial
 * port that begins at 0x3FCCAE00.
 *
 * Addresses of the ROM: ESP-IDF, commit 30aaf64,
 * components/esp_rom/esp32c3/ld/esp32c3.rom.ld.
 */
MEMORY
{
  iram (rx)  : ORIGIN = 0x40380000, LENGTH = 0x5E700
  dram (rwx) : ORIGIN = 0x3FC80000, LENGTH = 0x5E700
}
REGION_ALIAS("DATA", dram)
REGION_ALIAS("LOAD", dram)

__ram_start = 0x3FC80000;
__ram_end = 0x3FCDE700;
__load_limit = 0x3FCCAE00;

rom_i2c_writeReg = 0x4000195c;
rom_i2c_writeReg_Mask = 0x40001960;
ets_update_cpu_frequency = 0x40000588;
Cache_Invalidate_ICache_All = 0x400004d8;
Cache_Disable_ICache = 0x4000051c;
Cache_Enable_ICache = 0x40000520;
Cache_MMU_Init = 0x4000055c;
