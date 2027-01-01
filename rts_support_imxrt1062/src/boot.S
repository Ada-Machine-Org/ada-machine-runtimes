/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * What comes before the common start-up code on a Teensy 4: the blocks that
 * the boot ROM of the i.MX RT1062 reads from the flash, and the code it starts.
 *
 * Values of the blocks: PaulStoffregen/cores, teensy4/bootdata.c (facts only);
 * their layout: NXP's fsl_flexspi_nor_config.h and fsl_flexspi_nor_boot.h.
 */
#include "chip_registers.h"
#include "cortex_m7.h"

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
	ldr	r0, =SysTick_CSR		/* the ROM may have left it on */
	str	r4, [r0]

	/* FlexRAM: how many banks are ITCM and DTCM */
	ldr	r0, =IOMUXC_GPR_GPR0
	ldr	r1, =__itcm_size	/* GPR17: two bits for each bank of 32 KB, */
	lsr	r1, r1, #14
	mov	r2, #1
	lsl	r2, r2, r1
	sub	r2, r2, #1		/* 3 = ITCM */
	orr	r2, r2, #0xAAAAAAAA	/* 2 = DTCM */
	str	r2, [r0, #(IOMUXC_GPR_GPR17 - IOMUXC_GPR_GPR0)]
	ldr	r1, [r0, #(IOMUXC_GPR_GPR16 - IOMUXC_GPR_GPR0)]
	/* Both on, divided as GPR17 says */
	orr	r1, r1, #(IOMUXC_GPR_GPR16_INIT_ITCM_EN \
			| IOMUXC_GPR_GPR16_INIT_DTCM_EN \
			| IOMUXC_GPR_GPR16_FLEXRAM_BANK_CFG_SEL)
	str	r1, [r0, #(IOMUXC_GPR_GPR16 - IOMUXC_GPR_GPR0)]
	ldr	r1, [r0, #(IOMUXC_GPR_GPR14 - IOMUXC_GPR_GPR0)]
	bic	r1, r1, #(IOMUXC_GPR_GPR14_CM7_CFGITCMSZ \
			| IOMUXC_GPR_GPR14_CM7_CFGDTCMSZ)
	/* The processor decodes 512 KB for each */
	orr	r1, r1, #(IOMUXC_GPR_GPR14_CM7_CFGITCMSZ_512_KB \
			| IOMUXC_GPR_GPR14_CM7_CFGDTCMSZ_512_KB)
	str	r1, [r0, #(IOMUXC_GPR_GPR14 - IOMUXC_GPR_GPR0)]
	dsb
	isb

	/* WDOG1 and WDOG2 have 16-bit registers. PDE is a counter that raises
	 * the output of the watchdog 16 s after a reset, unless it is stopped. */
	ldr	r0, =WDOG1_WCR
	ldrh	r1, [r0]
	bic	r1, r1, #WDOG1_WCR_WDE
	strh	r1, [r0]
	strh	r4, [r0, #(WDOG1_WMCR - WDOG1_WCR)]
	ldr	r0, =WDOG2_WCR
	ldrh	r1, [r0]
	bic	r1, r1, #WDOG2_WCR_WDE
	strh	r1, [r0]
	strh	r4, [r0, #(WDOG2_WMCR - WDOG2_WCR)]

	/* RTWDOG: unlock, then stop it; it can be set up again later */
	ldr	r0, =RTWDOG_CS
	ldr	r1, [r0]
	tst	r1, #RTWDOG_CS_CMD32EN
	beq	1f
	ldr	r2, =0xD928C520		/* both keys at once */
	str	r2, [r0, #(RTWDOG_CNT - RTWDOG_CS)]
	b	2f
1:	movw	r2, #0xC520
	str	r2, [r0, #(RTWDOG_CNT - RTWDOG_CS)]
	movw	r2, #0xD928
	str	r2, [r0, #(RTWDOG_CNT - RTWDOG_CS)]
2:	movw	r2, #RTWDOG_TOVAL_All
	str	r2, [r0, #(RTWDOG_TOVAL - RTWDOG_CS)]
	bic	r1, r1, #RTWDOG_CS_EN
	orr	r1, r1, #RTWDOG_CS_UPDATE
	str	r1, [r0]

	/* WFI must only stop the processor, not its clocks and timers */
	ldr	r0, =CCM_CCR
	ldr	r1, [r0, #(CCM_CLPCR - CCM_CCR)]
	bic	r1, r1, #CCM_CLPCR_LPM
	str	r1, [r0, #(CCM_CLPCR - CCM_CCR)]

	/* The ROM uses the PIT and leaves it running */
	ldr	r1, [r0, #(CCM_CCGR1 - CCM_CCR)]
	orr	r1, r1, #CCM_CCGR1_CG6	/* its clock */
	str	r1, [r0, #(CCM_CCGR1 - CCM_CCR)]
	dsb
	ldr	r0, =PIT_MCR
	str	r4, [r0]
	add	r0, r0, #(PIT_TIMER0_LDVAL - PIT_MCR)
	str	r4, [r0, #(PIT_TIMER0_TCTRL - PIT_TIMER0_LDVAL)]
	str	r4, [r0, #(PIT_TIMER1_TCTRL - PIT_TIMER0_LDVAL)]
	str	r4, [r0, #(PIT_TIMER2_TCTRL - PIT_TIMER0_LDVAL)]
	str	r4, [r0, #(PIT_TIMER3_TCTRL - PIT_TIMER0_LDVAL)]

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
	ldr	r0, =SCB_ICIALLU		/* forget what was read before */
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
