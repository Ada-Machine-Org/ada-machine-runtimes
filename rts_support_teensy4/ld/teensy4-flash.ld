/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * The program runs in the flash, through the instruction cache.
 */
INCLUDE teensy4-memory.ld
REGION_ALIAS("CODE", flash)
INCLUDE teensy4-sections.ld
