/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * PolarFire SoC and FU540, before memory is used. After a reset all harts
 * start at the same address; one of them goes on (setting Hart), the others
 * sleep. A boot loader starts only the hart of the program.
 *
 * Some registers are random after power-up (HSS, mss_entry.S). Physical memory
 * protection is left as it is: entries that are not locked do not bind machine
 * mode, and locked ones cannot be changed.
 */
	.section .vectors.early,"ax",@progbits
	.globl	__chip_early_init
	.type	__chip_early_init, @function
__chip_early_init:
	csrw	mie, zero		/* else wfi would not sleep */
	csrr	t0, mhartid
	lui	t1, %hi(__boot_hart)
	addi	t1, t1, %lo(__boot_hart)
	beq	t0, t1, 1f
	tail	__park
1:	csrw	mideleg, zero
	csrw	medeleg, zero
	csrw	satp, zero
	ret
	.size	__chip_early_init, . - __chip_early_init
