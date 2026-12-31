/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Code, in region CODE. Used inside of SECTIONS. The first instruction of the
 * image is _start.
 */
  .text :
  {
    KEEP(*(.start))
    KEEP(*(.vectors.table))
    *(.vectors.*)
    *(.text .text.*)
    . = ALIGN(16);
  } > CODE
