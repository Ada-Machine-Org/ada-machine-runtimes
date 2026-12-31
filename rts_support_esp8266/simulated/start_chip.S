/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * For the family test_lx106: QEMU's machine "sim" with the processor of the
 * ESP8266. It has memory at all addresses that the program uses, but neither
 * the registers of the chip nor its ROM, so nothing is set up here.
 */
	.section .iram1.__chip_early_init,"ax",@progbits
	.balign	4
	.globl	__chip_early_init
	.type	__chip_early_init, @function
__chip_early_init:
	ret
	.size	__chip_early_init, . - __chip_early_init
