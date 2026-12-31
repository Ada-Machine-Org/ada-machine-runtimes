/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * The program runs in the OCRAM: boot.S copies it there.
 */
INCLUDE imxrt1062-memory.ld
REGION_ALIAS("CODE", ocram)
INCLUDE imxrt1062-sections.ld
