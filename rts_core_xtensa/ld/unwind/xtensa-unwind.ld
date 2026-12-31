/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * For runtimes that propagate exceptions: the tables are constants. The code
 * that reads them takes single bytes, which the instruction bus cannot do.
 */
  .eh_frame_hdr : { *(.eh_frame_hdr) } > RODATA
  .eh_frame : { *(.eh_frame .eh_frame.*) } > RODATA
  .gcc_except_table : { *(.gcc_except_table .gcc_except_table.*) } > RODATA
