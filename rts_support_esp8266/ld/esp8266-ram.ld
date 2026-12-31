/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * ESP8266, the whole program in internal memory: at most 32 KB of code. The
 * ROM loads all of it. The ROM owns the memory above 0x3FFFC000.
 */
MEMORY
{
  iram (rwx) : ORIGIN = 0x40100000, LENGTH = 0x8000
  dram (rw)  : ORIGIN = 0x3FFE8000, LENGTH = 0x14000
}
REGION_ALIAS("IRAM", iram)
REGION_ALIAS("CODE", iram)
REGION_ALIAS("RODATA", dram)
REGION_ALIAS("DATA", dram)

INCLUDE xtensa-code.ld
INCLUDE xtensa-data.ld

__mapped_flash_size = 0;
