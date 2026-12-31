/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * The program runs in the flash, through the instruction cache.
 */
INCLUDE imxrt1062-memory.ld
REGION_ALIAS("CODE", flash)
INCLUDE imxrt1062-sections.ld
