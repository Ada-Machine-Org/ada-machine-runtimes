/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * All of the program in RAM. The boot ROM loads it, from flash or over the
 * serial port.
 */
ENTRY(_start)
INCLUDE esp32c3-memory.ld
REGION_ALIAS("CODE", iram)
REGION_ALIAS("CONST", dram)

SECTIONS
{
  INCLUDE riscv-stacks.ld
  .iram_gap (NOLOAD) : { . += SIZEOF(.stacks); } > iram
  .ram_code : { *(.ramfunc .ramfunc.*) } > iram
  INCLUDE riscv-code.ld
  .dram_gap (NOLOAD) : { . = . + (ADDR(.text) + SIZEOF(.text) - ADDR(.ram_code)); } > dram
  INCLUDE riscv-const.ld
  INCLUDE riscv-unwind.ld
  INCLUDE riscv-data.ld
  ASSERT(__data_end <= __load_limit, "the program is too large for Memory=ram")
}
__flash_first_page = 0;
__flash_pages = 0;
