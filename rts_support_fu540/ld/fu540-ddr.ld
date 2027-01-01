/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Code and data in DDR, where a boot loader has put them
 */
ENTRY(_start)
INCLUDE fu540-memory.ld
MEMORY
{
  ram (rwx) : ORIGIN = __ram_base + __ram_offset, LENGTH = __ram_size - __ram_offset
}
REGION_ALIAS("CODE", ram)
REGION_ALIAS("CONST", ram)
REGION_ALIAS("DATA", ram)
REGION_ALIAS("LOAD", ram)

SECTIONS
{
  INCLUDE riscv-stacks.ld
  INCLUDE riscv-code.ld
  INCLUDE riscv-const.ld
  INCLUDE riscv-tables.ld
  INCLUDE riscv-data.ld
}
