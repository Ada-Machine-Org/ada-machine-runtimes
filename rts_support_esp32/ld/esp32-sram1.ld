/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * SRAM1. Its first part belongs to the ROM: variables at 0x3FFE0000 and
 * 0x3FFE4000, and the stack that the ROM uses while it loads the program. So
 * nothing goes to the rest by itself: use the section .sram1, which is not
 * cleared at start. Source: soc/espressif/esp32/memory.h of Zephyr.
 */
MEMORY
{
  sram1 (rw) : ORIGIN = 0x3FFE8000, LENGTH = 0x18000
}
SECTIONS
{
  .sram1 (NOLOAD) : ALIGN(16) { *(.sram1 .sram1.*) } > sram1
}
