/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * ESP8266, code in flash
 *
 * Flash:  0x00000   header, .iram0, .data and .rodata, loaded by the ROM
 *         0x10000   .flash_text, mapped by start_chip.S
 *
 * The processor can read the flash and the instruction memory only in whole
 * words, so constants have to be in data memory. The first megabyte of the
 * flash is at 0x40200000. The ROM owns the memory above 0x3FFFC000.
 */
MEMORY
{
  iram (rwx) : ORIGIN = 0x40100000, LENGTH = 0x8000
  dram (rw)  : ORIGIN = 0x3FFE8000, LENGTH = 0x14000
  irom (rx)  : ORIGIN = 0x40210000, LENGTH = MIN(__flash_size, 0x100000) - 0x10000
}
REGION_ALIAS("IRAM", iram)
REGION_ALIAS("CODE", irom)
REGION_ALIAS("RODATA", dram)
REGION_ALIAS("DATA", dram)

INCLUDE xtensa-code.ld
INCLUDE xtensa-data.ld

__mapped_flash_size = SIZEOF(.flash_text);
ASSERT(SIZEOF(.iram0) + SIZEOF(.data) + __rodata_end - __rodata_start < 0xFF00, ".iram0, .data and constants do not fit below 0x10000 in the flash")
