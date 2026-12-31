/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * What comes before the common start-up code on a Teensy 4: the blocks that
 * the boot ROM of the i.MX RT1062 reads from the flash, and the code it starts.
 *
 * Values of the blocks: PaulStoffregen/cores, teensy4/bootdata.c (facts only);
 * their layout: NXP's fsl_flexspi_nor_config.h and fsl_flexspi_nor_boot.h.
 */
	.syntax unified
	.thumb

/* FlexSPI NOR configuration block. Every word that is not named is zero. */

	.section .boot_config,"a",%progbits
	.p2align 2
__boot_config:
	.word	0x42464346		/* tag "FCFB" */
	.word	0x56010000		/* version 1.0 */
	.org	__boot_config + 0x00C
	.word	0x00020101		/* sample at the DQS pad; CS hold 1, set-up 2 */
	.org	__boot_config + 0x044
	.word	0x01060401		/* NOR, 4 lines, 100 MHz, own commands */
	.org	__boot_config + 0x050
	.word	__flash_chip_size		/* size of the chip */
	.org	__boot_config + 0x080
	.word	0x0A1804EB		/* read: 0xEB on 1 line, 24 bits of address on 4 */
	.word	0x32041EFF		/* mode bits 0xFF, 4 dummy cycles */
	.word	0x00002601		/* data on 4 lines, stop */
	.org	__boot_config + 0x1C0
	.word	256			/* page */
	.word	4096			/* sector */
	.word	1			/* clock for other commands */
	.org	__boot_config + 0x1D0
	.word	0x00010000		/* block */
	.org	__boot_config + 0x200

/* Image vector table, boot data */

	.section .boot_ivt,"a",%progbits
	.p2align 2
__boot_ivt:
	.word	0x432000D1		/* tag 0xD1, length 32, version 4.3 */
	.word	__boot_vectors
	.word	0
	.word	0			/* no device configuration data */
	.word	__boot_data
	.word	__boot_ivt
	.word	0			/* not signed */
	.word	0
__boot_data:
	.word	__flash_start
	.word	__image_size
	.word	0
	.word	0

/* The ROM takes the stack and the entry from here. The vector table of the
 * program may be in memory that is still empty. */

	.section .boot,"ax",%progbits
	.p2align 7
__boot_vectors:
	.word	__stack_end
	.word	__boot
	.rept	14
	.word	__boot_fault
	.endr

	.type	__boot_fault, %function
	.thumb_func
__boot_fault:
	b	__boot_fault

	.globl	__boot
	.type	__boot, %function
	.thumb_func
__boot:	/* No stack here: the memory it is in is being divided anew */
	cpsid	i
	movs	r4, #0
	ldr	r0, =0xE000E010		/* SysTick: the ROM may have left it on */
	str	r4, [r0]

	/* FlexRAM: how many banks are ITCM and DTCM */
	ldr	r0, =0x400AC000		/* IOMUXC_GPR */
	ldr	r1, =__itcm_size	/* GPR17: two bits for each bank of 32 KB, */
	lsr	r1, r1, #14
	mov	r2, #1
	lsl	r2, r2, r1
	sub	r2, r2, #1		/* 3 = ITCM */
	orr	r2, r2, #0xAAAAAAAA	/* 2 = DTCM */
	str	r2, [r0, #0x44]
	ldr	r1, [r0, #0x40]		/* GPR16 */
	orr	r1, r1, #7		/* both on, divided as GPR17 says */
	str	r1, [r0, #0x40]
	ldr	r1, [r0, #0x38]		/* GPR14 */
	bic	r1, r1, #0x00FF0000
	orr	r1, r1, #0x00AA0000	/* the processor decodes 512 KB for each */
	str	r1, [r0, #0x38]
	dsb
	isb

	/* WDOG1 and WDOG2 have 16-bit registers. PDE is a counter that raises
	 * the output of the watchdog 16 s after a reset, unless it is stopped. */
	ldr	r0, =0x400B8000
	ldrh	r1, [r0]		/* WCR */
	bic	r1, r1, #4		/* WDE */
	strh	r1, [r0]
	strh	r4, [r0, #8]		/* WMCR.PDE */
	ldr	r0, =0x400D0000
	ldrh	r1, [r0]
	bic	r1, r1, #4
	strh	r1, [r0]
	strh	r4, [r0, #8]

	/* RTWDOG: unlock, then stop it; it can be set up again later */
	ldr	r0, =0x400BC000
	ldr	r1, [r0]		/* CS */
	tst	r1, #(1 << 13)		/* CMD32EN */
	beq	1f
	ldr	r2, =0xD928C520
	str	r2, [r0, #4]		/* CNT */
	b	2f
1:	movw	r2, #0xC520
	str	r2, [r0, #4]
	movw	r2, #0xD928
	str	r2, [r0, #4]
2:	movw	r2, #0xFFFF
	str	r2, [r0, #8]		/* TOVAL */
	bic	r1, r1, #(1 << 7)	/* EN */
	orr	r1, r1, #(1 << 5)	/* UPDATE */
	str	r1, [r0]

	/* WFI must only stop the processor, not its clocks and timers */
	ldr	r0, =0x400FC000		/* CCM */
	ldr	r1, [r0, #0x54]		/* CLPCR */
	bic	r1, r1, #3		/* LPM */
	str	r1, [r0, #0x54]

	/* The ROM uses the PIT and leaves it running */
	ldr	r1, [r0, #0x6C]		/* CCGR1 */
	orr	r1, r1, #(3 << 12)
	str	r1, [r0, #0x6C]
	dsb
	ldr	r0, =0x40084000		/* PIT */
	str	r4, [r0]		/* MCR */
	add	r0, r0, #0x100
	str	r4, [r0, #0x08]		/* TCTRL 0 .. 3 */
	str	r4, [r0, #0x18]
	str	r4, [r0, #0x28]
	str	r4, [r0, #0x38]

	/* Code that does not run where it is stored */
	ldr	r0, =__itcm_start
	ldr	r1, =__itcm_end
	ldr	r2, =__itcm_load
	b	2f
1:	ldr	r3, [r2], #4
	str	r3, [r0], #4
2:	cmp	r0, r1
	blo	1b
	ldr	r0, =__code_start
	ldr	r1, =__code_end
	ldr	r2, =__code_load
	cmp	r0, r2
	beq	3f
	b	2f
1:	ldr	r3, [r2], #4
	str	r3, [r0], #4
2:	cmp	r0, r1
	blo	1b
3:	dsb
	ldr	r0, =0xE000EF50		/* ICIALLU: forget what was read before */
	str	r4, [r0]
	dsb
	isb

	ldr	r0, =_start_rom
	bx	r0
	.pool
	.size	__boot, . - __boot

/* For Ada: a register is written before the next instruction is fetched */

	.section .text.__imxrt_barrier,"ax",%progbits
	.globl	__imxrt_barrier
	.type	__imxrt_barrier, %function
	.thumb_func
__imxrt_barrier:
	dsb
	isb
	bx	lr
	.size	__imxrt_barrier, . - __imxrt_barrier
