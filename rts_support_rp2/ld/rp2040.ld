/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * RP2040: 264 KB of memory in one piece, the two small banks at its end
 * included. The size of the flash comes from the runtime crate (--defsym).
 */
MEMORY
{
  boot2 (r)   : ORIGIN = 0x10000000, LENGTH = 256
  flash (rx)  : ORIGIN = 0x10000100, LENGTH = __flash_size - 256
  sram  (rwx) : ORIGIN = 0x20000000, LENGTH = 264K
}
REGION_ALIAS("CODE", flash)
REGION_ALIAS("LOAD", flash)
REGION_ALIAS("DATA", sram)

/* The boot ROM checks and runs the second stage, which makes the flash readable
 * and goes on with the vector table behind it. */
SECTIONS
{
  .boot2 : { KEEP(*(.boot2)) } > boot2
  ASSERT(SIZEOF(.boot2) == 256, "no second boot stage")
}

INCLUDE cortexm-sections.ld
