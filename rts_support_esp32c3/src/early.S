/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * ESP32-C3: stops the watchdogs that the boot ROM leaves on. The registers of
 * one peripheral have the same %hi.
 */
#include "chip_registers.h"

/* These open the write protection. From ESP-IDF, commit 30aaf64,
 * soc/rtc_cntl_reg.h: the defaults of WDT_WKEY and SWD_WKEY. */
#define WDT_KEY 0x50D83AA1
#define SWD_KEY 0x8F1D312A

	.section .vectors.early,"ax",@progbits
	.globl	__chip_early_init
	.type	__chip_early_init, @function
__chip_early_init:
	li	t1, WDT_KEY

	/* Watchdogs of both timer groups: all off. CONF_UPDATE_EN makes the
	 * new configuration valid. */
	li	t2, TIMG0_WDTCONFIG0_WDT_CONF_UPDATE_EN
	lui	t0, %hi(TIMG0_WDTWPROTECT)
	sw	t1, %lo(TIMG0_WDTWPROTECT)(t0)
	sw	t2, %lo(TIMG0_WDTCONFIG0)(t0)
	sw	zero, %lo(TIMG0_WDTWPROTECT)(t0)
	lui	t0, %hi(TIMG1_WDTWPROTECT)
	sw	t1, %lo(TIMG1_WDTWPROTECT)(t0)
	sw	t2, %lo(TIMG1_WDTCONFIG0)(t0)
	sw	zero, %lo(TIMG1_WDTWPROTECT)(t0)

	/* RTC watchdog, off */
	lui	t0, %hi(RTC_CNTL_WDTWPROTECT)
	sw	t1, %lo(RTC_CNTL_WDTWPROTECT)(t0)
	sw	zero, %lo(RTC_CNTL_WDTCONFIG0)(t0)
	sw	zero, %lo(RTC_CNTL_WDTWPROTECT)(t0)

	/* Super watchdog: cannot be turned off, but feeds itself */
	li	t1, SWD_KEY
	sw	t1, %lo(RTC_CNTL_SWD_WPROTECT)(t0)
	lw	t2, %lo(RTC_CNTL_SWD_CONF)(t0)
	li	t3, RTC_CNTL_SWD_CONF_SWD_AUTO_FEED_EN
	or	t2, t2, t3
	sw	t2, %lo(RTC_CNTL_SWD_CONF)(t0)
	sw	zero, %lo(RTC_CNTL_SWD_WPROTECT)(t0)
	ret
	.size	__chip_early_init, . - __chip_early_init
