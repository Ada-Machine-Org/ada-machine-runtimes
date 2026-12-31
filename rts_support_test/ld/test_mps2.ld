/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * The MPS2 boards of QEMU. The main memory is made as small as that of a chip:
 * the board has 4 MB.
 */
MEMORY
{
  code (rx)  : ORIGIN = 0x00000000, LENGTH = 4M
  sram (rwx) : ORIGIN = 0x20000000, LENGTH = 64K
}
REGION_ALIAS("CODE", code)
REGION_ALIAS("LOAD", code)
REGION_ALIAS("DATA", sram)

INCLUDE cortexm-sections.ld
