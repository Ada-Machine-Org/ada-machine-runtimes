/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * MPS2 with the image AN505, secure addresses: the processor starts with the
 * vector table at 0x10000000 and stays in the secure state.
 */
MEMORY
{
  code  (rx)  : ORIGIN = 0x10000000, LENGTH = 4M
  sram  (rwx) : ORIGIN = 0x38000000, LENGTH = 512K
}
REGION_ALIAS("CODE", code)
REGION_ALIAS("LOAD", code)
REGION_ALIAS("DATA", sram)

INCLUDE cortexm-sections.ld
