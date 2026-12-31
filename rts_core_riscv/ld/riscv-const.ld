/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Constants, in region CONST. Used inside of SECTIONS.
 */
  .rodata :
  {
    *(.rodata .rodata.* .srodata .srodata.*)
    . = ALIGN(16);
  } > CONST
  __const_end = .;
