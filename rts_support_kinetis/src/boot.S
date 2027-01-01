/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * What a Kinetis needs first after a reset. No stack and no RAM.
 *   KINETIS_COP      the watchdog of the KL26: one write turns it off
 *   KINETIS_SYSMPU   K64 and K66: the memory protection unit of the system
 */
#include "chip_registers.h"

	.syntax unified
	.thumb

	.section .text.__chip_early_init,"ax",%progbits
	.p2align 2
	.globl	__chip_early_init
	.type	__chip_early_init, %function
	.thumb_func
__chip_early_init:
#if defined(KINETIS_COP)
	/* SIM_COPC can be written once after each reset */
	ldr	r0, =SIM_COPC
	movs	r1, #0
	str	r1, [r0]
#else
	/* WDOG has 16-bit registers. It resets the chip if the settings do not
	 * change within 256 bus cycles after the reset, and if the two keys are
	 * more than 20 bus cycles apart. */
	ldr	r0, =WDOG_STCTRLH
	ldr	r1, =0xC520		/* the keys */
	ldr	r2, =0xD928
	movs	r3, #WDOG_STCTRLH_ALLOWUPDATE	/* off; can be turned on */
	strh	r1, [r0, #(WDOG_UNLOCK - WDOG_STCTRLH)]
	strh	r2, [r0, #(WDOG_UNLOCK - WDOG_STCTRLH)]
	nop
	nop
	strh	r3, [r0]
#endif

	/* After a wake-up from the deepest sleep the pins are held until ACKISO
	 * is written with 1. */
	ldr	r0, =PMC_REGSC
	ldrb	r1, [r0]
	movs	r2, #PMC_REGSC_ACKISO
	tst	r1, r2
	beq	1f
	strb	r1, [r0]
1:
#if defined(KINETIS_SYSMPU)
	/* It would keep the DMA of USB and Ethernet away from the memory */
	ldr	r0, =SYSMPU_CESR
	ldr	r1, [r0]
	movs	r2, #SYSMPU_CESR_VLD
	bics	r1, r1, r2
	str	r1, [r0]
#endif
	bx	lr
	.pool
	.size	__chip_early_init, . - __chip_early_init
