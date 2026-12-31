/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * ESP32, the whole program in internal memory. The ROM loads all of it.
 */
MEMORY
{
  iram (rwx) : ORIGIN = 0x40080000, LENGTH = 0x20000
  dram (rw)  : ORIGIN = 0x3FFB0000, LENGTH = 0x30000
}
REGION_ALIAS("IRAM", iram)
REGION_ALIAS("CODE", iram)
REGION_ALIAS("RODATA", dram)
REGION_ALIAS("DATA", dram)

INCLUDE xtensa-code.ld
INCLUDE xtensa-data.ld
INCLUDE esp32-sram1.ld

__mapped_flash_size = 0;
