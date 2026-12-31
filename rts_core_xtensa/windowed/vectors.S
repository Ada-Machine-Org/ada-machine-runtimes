/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * The exception vectors of ESP32 (LX6) and ESP32-S3 (LX7), behind the window
 * vectors of window_vectors.S. The offsets are those of XCHAL_*_VECOFS in
 * ESP-IDF, components/xtensa/<chip>/include/xtensa/config/core-isa.h; both
 * chips have the same ones.
 *
 * Levels 1 to 3 are for interrupts (trap.S). Nothing uses the levels above,
 * and they cannot be masked with the others, so they count as faults.
 */
	.section .vectors.1exceptions,"ax",@progbits
	.globl	__exception_vectors
__exception_vectors:
	.balign	4

	.macro	vector offset, level, target
	.org	\offset - 0x180
	wsr	a0, excsave\level
	j	\target
	.endm

	vector	0x180, 2, __gnat_irq_level_2
	vector	0x1C0, 3, __gnat_irq_level_3
	vector	0x200, 4, __gnat_fault_4
	vector	0x240, 5, __gnat_fault_5
	vector	0x280, 6, __gnat_fault_6	/* debug: "break" without a probe */
	vector	0x2C0, 7, __gnat_fault_7	/* NMI */
	vector	0x300, 1, __gnat_fault_8	/* kernel: PS.UM was 0 */
	vector	0x340, 1, __gnat_user_exception
	.org	0x3C0 - 0x180			/* exception in an exception */
	wsr	a0, excsave1
	j	__gnat_fault_10
	.balign	64
