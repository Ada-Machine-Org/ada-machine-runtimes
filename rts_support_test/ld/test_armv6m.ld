/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * micro:bit as QEMU simulates it: 256 KB of flash, 16 KB of memory
 */
MEMORY
{
  flash (rx)  : ORIGIN = 0x00000000, LENGTH = 256K
  sram  (rwx) : ORIGIN = 0x20000000, LENGTH = 16K
}
REGION_ALIAS("CODE", flash)
REGION_ALIAS("LOAD", flash)
REGION_ALIAS("DATA", sram)

INCLUDE cortexm-sections.ld
