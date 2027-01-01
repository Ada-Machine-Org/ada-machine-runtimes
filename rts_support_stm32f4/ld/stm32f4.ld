/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * STM32F401, F405, F407, F411, F446: sizes come from the runtime crate (--defsym).
 * The 64 KB of core-coupled memory of the F405 and F407 are not reachable by
 * DMA, so nothing goes there by itself: use the section .ccm.
 */
MEMORY
{
  flash (rx)  : ORIGIN = 0x08000000 + __flash_offset, LENGTH = __flash_size - __flash_offset
  sram  (rwx) : ORIGIN = 0x20000000, LENGTH = __ram_size
  ccm   (rw)  : ORIGIN = 0x10000000, LENGTH = __ccm_size
}
REGION_ALIAS("CODE", flash)
REGION_ALIAS("LOAD", flash)
REGION_ALIAS("DATA", sram)

SECTIONS
{
  .ccm (NOLOAD) : ALIGN(8) { *(.ccm .ccm.*) } > ccm
}

INCLUDE cortexm-sections.ld
