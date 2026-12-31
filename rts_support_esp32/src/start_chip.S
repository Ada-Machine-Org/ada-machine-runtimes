/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * What the ESP32 needs before the common start code (start.S of
 * rts_core_xtensa) goes on: watchdogs off, the second core without a clock,
 * flash in the address space.
 *
 * Addresses: ESP-IDF, commit 30aaf64, components/soc/esp32/register/soc and
 * components/esp_rom/esp32/ld/esp32.rom.ld.
 */
#define WDT_KEY			0x50D83AA1
#define TIMG0_WDTCONFIG0	0x3FF5F048
#define TIMG0_WDTWPROTECT	0x3FF5F064
#define TIMG1_WDTCONFIG0	0x3FF60048
#define TIMG1_WDTWPROTECT	0x3FF60064
#define RTC_CNTL_WDTCONFIG0	0x3FF4808C
#define RTC_CNTL_WDTWPROTECT	0x3FF480A4

#define DPORT_APPCPU_CTRL_A	0x3FF0002C	/* bit 0: reset */
#define DPORT_APPCPU_CTRL_B	0x3FF00030	/* bit 0: clock */
#define DPORT_PRO_CACHE_CTRL1	0x3FF00044	/* a set bit closes a bus */
#define CTRL1_MASK_IRAM0	0x01		/* 0x400D0000 */
#define CTRL1_MASK_DROM0	0x10		/* 0x3F400000 */
#define MMU_TABLE		0x3FF10000	/* a word for each 64 KB */
#define MMU_DROM0_PAGE_1	(MMU_TABLE + 4 * 1)	/* 0x3F410000 */
#define MMU_IRAM0_PAGE_0	(MMU_TABLE + 4 * 77)	/* 0x400D0000 */

	/* The routines of the ROM have the windowed ABI */
	.macro	rom function, p1=0
	movi	a10, \p1
	movi	a8, \function
	callx8	a8
	.endm
#define mmu_init		0x400095A4
#define Cache_Flush		0x40009A14
#define Cache_Read_Enable	0x40009A84
#define Cache_Read_Disable	0x40009AB8

	.macro	watchdog_off protect, config
	movi	a2, WDT_KEY
	movi	a3, \protect
	s32i	a2, a3, 0
	memw
	movi	a2, 0
	movi	a4, \config
	s32i	a2, a4, 0
	memw
	s32i	a2, a3, 0
	memw
	.endm

	.section .iram1.__chip_early_init,"ax",@progbits
	.literal_position
	.balign	4
	.globl	__chip_early_init
	.type	__chip_early_init, @function
__chip_early_init:
	entry	a1, 32

	/* The whole register: the bit for the flash boot alone is not enough */
	watchdog_off RTC_CNTL_WDTWPROTECT, RTC_CNTL_WDTCONFIG0
	watchdog_off TIMG0_WDTWPROTECT, TIMG0_WDTCONFIG0
	watchdog_off TIMG1_WDTWPROTECT, TIMG1_WDTCONFIG0

	/* Core 1 has no clock after a reset; a debugger may have changed it */
	movi	a2, 0
	movi	a3, DPORT_APPCPU_CTRL_B
	s32i	a2, a3, 0
	memw
	movi	a2, 1
	movi	a3, DPORT_APPCPU_CTRL_A
	s32i	a2, a3, 0
	memw

	movi	a4, __mapped_flash_size
	beqz	a4, 9f
	addi	a4, a4, -1
	srli	a4, a4, 16
	addi	a4, a4, 1			/* number of pages */

	rom	Cache_Read_Disable
	rom	Cache_Flush
	rom	mmu_init			/* all pages invalid */

	/* The program is in the flash from page 1. Code and constants each see
	 * all of it, in their own part of the address space. */
	movi	a2, MMU_DROM0_PAGE_1
	movi	a5, MMU_IRAM0_PAGE_0
	movi	a3, 1
	movi	a6, 51				/* pages up to 0x40400000 */
1:	s32i	a3, a2, 0
	memw
	blt	a6, a3, 2f
	s32i	a3, a5, 0
	memw
2:	addi	a2, a2, 4
	addi	a5, a5, 4
	addi	a3, a3, 1
	bgeu	a4, a3, 1b

	movi	a3, DPORT_PRO_CACHE_CTRL1
	l32i	a2, a3, 0
	movi	a5, ~(CTRL1_MASK_IRAM0 | CTRL1_MASK_DROM0)
	and	a2, a2, a5
	s32i	a2, a3, 0
	memw
	rom	Cache_Read_Enable
	isync
9:	retw
	.size	__chip_early_init, . - __chip_early_init

	/* Routines of the ROM for System.Esp_Clocks. Registers of the analogue
	 * parts: (block, host, register, value) */
	.globl	rom_i2c_writeReg
	.set	rom_i2c_writeReg, 0x400041A4
	.globl	ets_delay_us
	.set	ets_delay_us, 0x40008534
