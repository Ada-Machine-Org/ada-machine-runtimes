/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * The tables that exception propagation needs, in region CONST. Used inside of
 * SECTIONS, by ld/unwind/riscv-unwind.ld.
 */
  .eh_frame_hdr : { *(.eh_frame_hdr) } > CONST
  .eh_frame : { *(.eh_frame .eh_frame.*) } > CONST
  .gcc_except_table : { *(.gcc_except_table .gcc_except_table.*) } > CONST
  __const_end = .;
