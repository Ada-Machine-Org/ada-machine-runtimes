/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Memory of an image for a U54. The leaf passes the numbers with --defsym,
 * from the settings Memory, Memory_KB and the offsets:
 *   __ram_base, __ram_offset, __ram_size      variables, and code as well
 *                                             unless that has its own place
 *   __code_base, __code_offset, __code_size   code, in fu540-split.ld
 *
 *   eNVM        0x2022_0000  128 KB; the first 256 bytes belong to the boot
 *                            header, the reset vector points behind them
 *   L2-LIM      0x0800_0000  1920 KB after reset (15 of 16 ways)
 *   scratchpad  0x0A00_0000  none after reset; a boot loader takes ways from
 *                            the LIM
 *   DDR         0x8000_0000  cached; hangs the hart until it is trained
 */
__ram_start = __ram_base + __ram_offset;
__ram_end = __ram_base + __ram_size;
