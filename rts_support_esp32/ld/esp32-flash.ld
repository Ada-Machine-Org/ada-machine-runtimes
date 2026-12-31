/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * ESP32, program in flash
 *
 * Flash:  0x01000   header, .iram0 and .data, loaded by the ROM
 *         0x10000   .flash_text and .rodata, mapped by start_chip.S
 */
MEMORY
{
  iram (rwx) : ORIGIN = 0x40080000, LENGTH = 0x20000
  dram (rw)  : ORIGIN = 0x3FFB0000, LENGTH = 0x30000
  irom (rx)  : ORIGIN = 0x400D0000, LENGTH = MIN(__flash_size - 0x10000, 0x330000)
  drom (r)   : ORIGIN = 0x3F410000, LENGTH = MIN(__flash_size - 0x10000, 0x3F0000)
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
INCLUDE xtensa-data.ld
INCLUDE esp32-sram1.ld

__mapped_flash_size = SIZEOF(.flash_text) + __rodata_end - __rodata_start;
ASSERT(SIZEOF(.iram0) + SIZEOF(.data) < 0xEF00, "code in .iram0 and .data do not fit below 0x10000 in the flash")
