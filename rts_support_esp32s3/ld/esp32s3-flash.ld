/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * ESP32-S3, program in flash
 *
 * Flash:  0x00000   header, .iram0 and .data, loaded by the ROM
 *         0x10000   .flash_text and .rodata, mapped by start_chip.S
 * Both address ranges of the flash share one page table, so a flash offset is
 * the offset in either of them.
 */
MEMORY
{
  iram (rwx) : ORIGIN = 0x40378000, LENGTH = 0x65700
  dram (rw)  : ORIGIN = 0x3FC88000, LENGTH = 0x65700
  irom (rx)  : ORIGIN = 0x42010000, LENGTH = __flash_size - 0x10000
  drom (r)   : ORIGIN = 0x3C010000, LENGTH = __flash_size - 0x10000
}
REGION_ALIAS("IRAM", iram)
REGION_ALIAS("CODE", irom)
REGION_ALIAS("RODATA", drom)
REGION_ALIAS("DATA", dram)

INCLUDE xtensa-code.ld
SECTIONS
{
  .drom_skip (NOLOAD) : { . += SIZEOF(.flash_text); } > drom
}
INCLUDE esp32s3-data.ld

__mapped_flash_size = SIZEOF(.flash_text) + __rodata_end - __rodata_start;
ASSERT(SIZEOF(.iram0) + SIZEOF(.data) < 0xFF00, "code in .iram0 and .data do not fit below 0x10000 in the flash")
