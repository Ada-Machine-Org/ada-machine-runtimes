/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * The RP2350 before its memory is ready, and the block that makes its boot ROM
 * accept the image.
 */
#include "chip_registers.h"
#include "cortex_m.h"

	.syntax unified
	.thumb
	.cpu	cortex-m33

	/* IMAGE_DEF: an executable for the secure state of the Arm cores. The boot
	 * ROM looks for it in the first 4 KB and starts what the vector table at
	 * the beginning says. One block, so its link leads to itself. See
	 * "Bootrom concepts" in the RP2350 datasheet, and boot/picobin.h. */
	.section .chip_header.image_def,"a",%progbits
	.p2align 2
	.word	0xffffded3		/* PICOBIN_BLOCK_MARKER_START */
	.word	0x10210142		/* IMAGE_TYPE: EXE, S, ARM, RP2350 */
	.word	0x000001ff		/* LAST, one word of items */
	.word	0x00000000		/* relative link */
	.word	0xab123579		/* PICOBIN_BLOCK_MARKER_END */
	.globl	__image_def_end
__image_def_end:

	.section .text.__chip_early_init,"ax",%progbits
	.p2align 2
	.globl	__chip_early_init
	.type	__chip_early_init, %function
	.thumb_func
__chip_early_init:
	/* Only core 0 goes on. The boot ROM holds core 1, but a debugger can
	 * start both at the same address. */
	ldr	r0, =SIO_CPUID
	ldr	r1, [r0]
	cbz	r1, 2f
1:	wfe
	b	1b

2:	mvns	r1, r1			/* no interrupts from what ran before */
	ldr	r0, =NVIC_ICER
	str	r1, [r0]
	str	r1, [r0, #4]
	ldr	r0, =NVIC_ICPR
	str	r1, [r0]
	str	r1, [r0, #4]

	/* The reset of a debugger or of AIRCR stops only the processors. A DMA
	 * channel of the program before would go on writing to the memory. All
	 * but USB, SYSCFG, the PLLs, and pads and pins of the flash. */
	ldr	r0, =RESET_Set
	ldr	r1, =(RESET_Set_All & ~(RESET_Set_IO_QSPI | RESET_Set_PADS_QSPI \
			| RESET_Set_PLL_SYS | RESET_Set_PLL_USB \
			| RESET_Set_SYSCFG | RESET_Set_USBCTRL))
	str	r1, [r0]

	/* Exclusive accesses of this core also through the global monitor: DMA
	 * and the other core are then noticed */
	ldr	r0, =SCnSCB_ACTLR
	ldr	r1, [r0]
	orr	r1, r1, #SCnSCB_ACTLR_EXTEXCLALL
	str	r1, [r0]

	/* Coprocessors 0 (GPIO), 4 (double precision) and 7 (redundancy) */
	ldr	r0, =SCB_CPACR
	ldr	r1, [r0]
	ldr	r2, =(SCB_CPACR_CP0 | SCB_CPACR_CP4 | SCB_CPACR_CP7)
	orrs	r1, r2
	str	r1, [r0]
	dsb
	isb

	/* The redundancy coprocessor stops the core if something uses it, such
	 * as the boot ROM, before its salt is set. The boot ROM sets it, but a
	 * debugger may have gone past that. */
	mrc	p7, #1, apsr_nzcv, c0, c0, #0
	bmi	3f
	mcrr	p7, #8, r0, r0, c0
	mcrr	p7, #8, r0, r0, c1
	sev
3:	mrc	p4, #0, r0, c0, c0, #1	/* double-precision unit not in use */
	bx	lr
	.size	__chip_early_init, . - __chip_early_init
	.pool
