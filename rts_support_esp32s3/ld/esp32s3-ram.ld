/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * ESP32-S3, the whole program in internal memory. The ROM loads all of it.
 */
MEMORY
{
  iram (rwx) : ORIGIN = 0x40378000, LENGTH = 0x65700
  dram (rw)  : ORIGIN = 0x3FC88000, LENGTH = 0x65700
}
REGION_ALIAS("IRAM", iram)
REGION_ALIAS("CODE", iram)
REGION_ALIAS("RODATA", dram)
REGION_ALIAS("DATA", dram)

INCLUDE xtensa-code.ld
INCLUDE esp32s3-data.ld

__mapped_flash_size = 0;
