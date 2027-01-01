/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * RP2350: 520 KB of memory in one piece, the two small banks at its end
 * included. The size of the flash comes from the runtime crate (--defsym).
 */
MEMORY
{
  flash (rx)  : ORIGIN = 0x10000000, LENGTH = __flash_size
  sram  (rwx) : ORIGIN = 0x20000000, LENGTH = 520K
}
REGION_ALIAS("CODE", flash)
REGION_ALIAS("LOAD", flash)
REGION_ALIAS("DATA", sram)

INCLUDE cortexm-sections.ld

ASSERT(__image_def_end - __image_start <= 4096, "the boot ROM does not find the image definition")
