/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * The program runs in the OCRAM: boot.S copies it there.
 */
INCLUDE teensy4-memory.ld
REGION_ALIAS("CODE", ocram)
INCLUDE teensy4-sections.ld
