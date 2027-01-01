/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Code in one memory, data in another; the initial values of the variables are
 * stored behind the code
 */
ENTRY(_start)
INCLUDE fu540-memory.ld

/* LIM and scratchpad have error correction: write all of it once */
__clear_heap = 1;

MEMORY
{
  code (rx)  : ORIGIN = __code_base + __code_offset, LENGTH = __code_size - __code_offset
  ram  (rwx) : ORIGIN = __ram_base + __ram_offset, LENGTH = __ram_size - __ram_offset
}
REGION_ALIAS("CODE", code)
REGION_ALIAS("CONST", code)
REGION_ALIAS("DATA", ram)
REGION_ALIAS("LOAD", code)

SECTIONS
{
  INCLUDE riscv-stacks.ld
  INCLUDE riscv-code.ld
  INCLUDE riscv-const.ld
  INCLUDE riscv-unwind.ld
  INCLUDE riscv-data.ld
}
