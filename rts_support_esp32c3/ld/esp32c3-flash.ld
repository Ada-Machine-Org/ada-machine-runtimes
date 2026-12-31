/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * The program in flash, read through the cache. The boot ROM loads the start-up
 * code, the trap entry and the variables from the beginning of the flash; the
 * rest follows at 0x10000 (tools/esp_image.py).
 */
ENTRY(_start)
INCLUDE esp32c3-memory.ld

/* Page n of each window is page n of the flash; see src/flash_map.S */
MEMORY
{
  irom (rx) : ORIGIN = 0x42010000, LENGTH = __flash_size - 0x10000
  drom (r)  : ORIGIN = 0x3C010000, LENGTH = __flash_size - 0x10000
}
REGION_ALIAS("CODE", irom)
REGION_ALIAS("CONST", drom)

SECTIONS
{
  INCLUDE riscv-stacks.ld
  .iram_gap (NOLOAD) : { . += SIZEOF(.stacks); } > iram
  .ram_code :
  {
    KEEP(*(.start))
    KEEP(*(.vectors.table))
    *(.vectors.*)
    *s-espclo.o(.text .text.*)
    *(.ramfunc .ramfunc.*)
    . = ALIGN(16);
  } > iram
  .dram_gap (NOLOAD) : { . += SIZEOF(.ram_code); } > dram

  INCLUDE riscv-code.ld
  .drom_gap (NOLOAD) : { . += SIZEOF(.text); } > drom
  INCLUDE riscv-const.ld
  INCLUDE riscv-unwind.ld
  INCLUDE riscv-data.ld
  ASSERT(__data_end <= __load_limit, "too many variables with initial values")
}
__flash_first_page = 1;
__flash_pages = (__const_end - 0x3C010000 + 0xFFFF) >> 16;
