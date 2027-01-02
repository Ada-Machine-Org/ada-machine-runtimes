/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * nRF52832, nRF52833 and nRF52840: sizes come from the runtime crate (--defsym).
 */
MEMORY
{
  flash (rx)  : ORIGIN = __flash_offset, LENGTH = __flash_size - __flash_offset
  sram  (rwx) : ORIGIN = 0x20000000, LENGTH = __ram_size
}
REGION_ALIAS("CODE", flash)
REGION_ALIAS("LOAD", flash)
REGION_ALIAS("DATA", sram)

INCLUDE cortexm-sections.ld
