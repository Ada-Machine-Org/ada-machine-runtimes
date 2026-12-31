/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Before the memory of the RP2040 is ready: only core 0 goes on. The boot ROM
 * holds core 1, but a debugger can start both at the same address.
 */
#include "chip_registers.h"
#include "cortex_m.h"

	.syntax unified
	.thumb
	.cpu	cortex-m0plus

	.section .text.__chip_early_init,"ax",%progbits
	.p2align 2
	.globl	__chip_early_init
	.type	__chip_early_init, %function
	.thumb_func
__chip_early_init:
	ldr	r0, =SIO_CPUID
	ldr	r1, [r0]
	cmp	r1, #0
	beq	2f
1:	wfe
	b	1b

2:	mvns	r1, r1			/* no interrupts from what ran before */
	ldr	r0, =NVIC_ICER
	str	r1, [r0]
	ldr	r0, =NVIC_ICPR
	str	r1, [r0]

	/* The reset of a debugger or of AIRCR stops only the processors. A DMA
	 * channel of the program before would go on writing to the memory. All
	 * but USB, SYSCFG, the PLLs, and pads and pins of the flash. */
	ldr	r0, =RESET_Set
	ldr	r1, =(RESET_Set_All & ~(RESET_Set_IO_QSPI | RESET_Set_PADS_QSPI \
			| RESET_Set_PLL_SYS | RESET_Set_PLL_USB \
			| RESET_Set_SYSCFG | RESET_Set_USBCTRL))
	str	r1, [r0]
	bx	lr
	.size	__chip_early_init, . - __chip_early_init
	.pool
