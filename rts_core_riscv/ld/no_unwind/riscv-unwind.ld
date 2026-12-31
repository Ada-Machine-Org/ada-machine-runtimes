/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Without exception propagation only a debugger reads the tables: they stay in
 * the file and take no memory. The linker places such a section at address 0,
 * and the relative pointers in it reach 2 GB; an image at a higher address has
 * to use riscv-tables.ld.
 */
  .eh_frame 0 (INFO) : { *(.eh_frame .eh_frame.*) }
