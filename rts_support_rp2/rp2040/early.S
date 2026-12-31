/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Before the memory of the RP2040 is ready: only core 0 goes on. The boot ROM
 * holds core 1, but a debugger can start both at the same address.
 */
	.syntax unified
	.thumb
	.cpu	cortex-m0plus

	.section .text.__chip_early_init,"ax",%progbits
	.p2align 2
	.globl	__chip_early_init
	.type	__chip_early_init, %function
	.thumb_func
__chip_early_init:
	ldr	r0, =0xD0000000		/* SIO CPUID */
	ldr	r1, [r0]
	cmp	r1, #0
	beq	2f
1:	wfe
	b	1b

2:	mvns	r1, r1			/* no interrupts from what ran before */
	ldr	r0, =0xE000E180		/* NVIC ICER */
	str	r1, [r0]
	ldr	r0, =0xE000E280		/* NVIC ICPR */
	str	r1, [r0]

	/* The reset of a debugger or of AIRCR stops only the processors. A DMA
	 * channel of the program before would go on writing to the memory. All
	 * but USB, SYSCFG, the PLLs, and pads and pins of the flash. */
	ldr	r0, =0x4000E000		/* RESETS, set bits */
	ldr	r1, =(0x01FFFFFF & ~((1 << 6) | (1 << 9) | (1 << 12) | (1 << 13) | (1 << 18) | (1 << 24)))
	str	r1, [r0]
	bx	lr
	.size	__chip_early_init, . - __chip_early_init
	.pool
