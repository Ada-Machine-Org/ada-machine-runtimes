/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * What the ESP32-S3 needs before the common start code (start.S of
 * rts_core_xtensa) goes on: watchdogs off, the second core without a clock,
 * flash in the address space.
 *
 * Addresses in the ROM: ESP-IDF, commit 30aaf64,
 * components/esp_rom/esp32s3/ld/esp32s3.rom.ld.
 */
#include "chip_registers.h"

/* Opens the write protection of a watchdog: the reset values of WDTWPROTECT
 * and SWD_WPROTECT */
#define WDT_KEY			0x50D83AA1
#define SWD_KEY			0x8F1D312A

	/* The routines of the ROM have the windowed ABI */
	.macro	rom function, p1=0, p2=0, p3=0
	movi	a10, \p1
	movi	a11, \p2
	movi	a12, \p3
	movi	a8, \function
	callx8	a8
	.endm
#define Cache_Invalidate_ICache_All		0x400016D4
#define Cache_Invalidate_DCache_All		0x400016E0
#define Cache_Disable_ICache			0x4000186C
#define Cache_Enable_ICache			0x40001878
#define Cache_Disable_DCache			0x40001884
#define Cache_Enable_DCache			0x40001890
#define Cache_MMU_Init				0x40001998
#define rom_config_instruction_cache_mode	0x40001A1C	/* size, ways, */
#define rom_config_data_cache_mode		0x40001A28	/* bytes a line */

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

	/* A field of up to 16 bits; the processor wants to know how many */
	.macro	field to, from, mask, first=0
	.set	.Lwidth, 0
	.rept	16
	.if	(\mask >> \first) >> .Lwidth
	.set	.Lwidth, .Lwidth + 1
	.endif
	.endr
	extui	\to, \from, \first, .Lwidth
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

	/* The super watchdog guards the RTC clock; it can feed itself */
	movi	a2, SWD_KEY
	movi	a3, RTC_CNTL_SWD_WPROTECT
	s32i	a2, a3, 0
	memw
	movi	a4, RTC_CNTL_SWD_CONF
	l32i	a5, a4, 0
	movi	a2, RTC_CNTL_SWD_CONF_SWD_AUTO_FEED_EN
	or	a5, a5, a2
	s32i	a5, a4, 0
	memw
	movi	a2, 0
	s32i	a2, a3, 0
	memw

	/* Core 1 has no clock after a reset; a debugger may have changed it */
	movi	a3, SYSTEM_CORE_1_CONTROL_0
	movi	a2, SYSTEM_CORE_1_CONTROL_0_CONTROL_CORE_1_RESETING
	s32i	a2, a3, 0
	memw

	movi	a4, __mapped_flash_size
	beqz	a4, 9f
	addi	a4, a4, -1
	srli	a4, a4, 16
	addi	a4, a4, 1			/* number of pages */

	rom	Cache_Disable_ICache
	rom	Cache_Disable_DCache
	rom	rom_config_instruction_cache_mode, 0x4000, 8, 32
	rom	rom_config_data_cache_mode, 0x8000, 8, 32
	rom	Cache_MMU_Init			/* all pages invalid */

	/* Page n of both address ranges is page n of the flash, from page 1 */
	movi	a2, MMU_PAGE_1
	movi	a3, 1
1:	s32i	a3, a2, 0
	addi	a2, a2, 4
	addi	a3, a3, 1
	bgeu	a4, a3, 1b
	memw

	/* The buses of core 1 off, those of this one on. The bit is the same in
	 * both registers. */
#if EXTMEM_ICACHE_CTRL1_ICACHE_SHUT_CORE1_BUS \
	!= EXTMEM_DCACHE_CTRL1_DCACHE_SHUT_CORE1_BUS
#error "not the same bit"
#endif
	movi	a3, EXTMEM_ICACHE_CTRL1
	movi	a2, EXTMEM_ICACHE_CTRL1_ICACHE_SHUT_CORE1_BUS
	s32i	a2, a3, 0
	movi	a3, EXTMEM_DCACHE_CTRL1
	s32i	a2, a3, 0
	memw
	rom	Cache_Invalidate_ICache_All
	rom	Cache_Invalidate_DCache_All
	rom	Cache_Enable_ICache
	rom	Cache_Enable_DCache

	/* Until both caches are idle, but not for ever */
	movi	a3, EXTMEM_CACHE_STATE
	movi	a4, 100000
1:	memw
	l32i	a2, a3, 0
	field	a6, a2, EXTMEM_CACHE_STATE_ICACHE_STATE
	field	a7, a2, EXTMEM_CACHE_STATE_DCACHE_STATE, \
			EXTMEM_CACHE_STATE_DCACHE_STATE_Shift
	bnei	a6, 1, 2f
	beqi	a7, 1, 3f
2:	addi	a4, a4, -1
	bnez	a4, 1b
3:	isync
9:	retw
	.size	__chip_early_init, . - __chip_early_init

	/* Routines of the ROM for System.Esp_Clocks. Registers of the analogue
	 * parts: (block, host, register, value) and (block, host, register, last
	 * bit, first bit, value) */
	.globl	rom_i2c_writeReg
	.set	rom_i2c_writeReg, 0x40005D60
	.globl	rom_i2c_writeReg_Mask
	.set	rom_i2c_writeReg_Mask, 0x40005D6C
	.globl	ets_delay_us
	.set	ets_delay_us, 0x40000600
	.globl	ets_update_cpu_frequency
	.set	ets_update_cpu_frequency, 0x40001A4C
