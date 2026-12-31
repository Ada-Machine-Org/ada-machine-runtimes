/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * ESP32-C3: stops the watchdogs that the boot ROM leaves on. Register numbers
 * from ESP-IDF, commit 30aaf64, components/soc/esp32c3/register/soc:
 * timer_group_reg.h, rtc_cntl_reg.h.
 */
	.section .vectors.early,"ax",@progbits
	.globl	__chip_early_init
	.type	__chip_early_init, @function
__chip_early_init:
	li	t1, 0x50D83AA1			/* opens the write protection */

	/* Watchdogs of both timer groups: all off. Bit 22 makes the new
	 * configuration valid. */
	li	t2, 0x00400000
	li	t0, 0x6001F000
	sw	t1, 0x64(t0)
	sw	t2, 0x48(t0)
	sw	zero, 0x64(t0)
	li	t0, 0x60020000
	sw	t1, 0x64(t0)
	sw	t2, 0x48(t0)
	sw	zero, 0x64(t0)

	/* RTC watchdog, off */
	li	t0, 0x60008000
	sw	t1, 0xA8(t0)
	sw	zero, 0x90(t0)
	sw	zero, 0xA8(t0)

	/* Super watchdog: cannot be turned off, but feeds itself (bit 31) */
	li	t1, 0x8F1D312A
	sw	t1, 0xB0(t0)
	lw	t2, 0xAC(t0)
	li	t3, 0x80000000
	or	t2, t2, t3
	sw	t2, 0xAC(t0)
	sw	zero, 0xB0(t0)
	ret
	.size	__chip_early_init, . - __chip_early_init
