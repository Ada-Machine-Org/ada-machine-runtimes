/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Without exception propagation nothing reads the tables
 */
  /DISCARD/ : { *(.eh_frame .eh_frame.*) }
