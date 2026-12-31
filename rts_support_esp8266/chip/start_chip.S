/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * What the ESP8266 needs before the common start code (start.S of
 * rts_core_xtensa) goes on: watchdog off, flash in the address space.
 *
 * Espressif does not document the control of the flash cache; what is written
 * and in which order is that of src/system/start.c in teatime-os (MIT), which
 * its author runs on the chip. Cache_Read_Enable (0, 0, 1) at 0x40004678 in
 * the boot ROM of the chip does the same.
 */
#include "chip_registers.h"

/* Which part of the flash, size of the cache */
#define CACHE_SET_UP	(DPORT_CACHE_CTRL_SEGMENT | DPORT_CACHE_CTRL_MAP_2M \
			| DPORT_CACHE_CTRL_MAP_1M_HIGH | DPORT_CACHE_CTRL_CACHE_32K)

#define TRIES		100000

	.macro	clear register, bits
	l32i	a5, \register, 0
	movi	a6, ~(\bits)
	and	a5, a5, a6
	s32i	a5, \register, 0
	memw
	.endm

	.macro	set register, bits
	l32i	a5, \register, 0
	movi	a6, \bits
	or	a5, a5, a6
	s32i	a5, \register, 0
	memw
	.endm

	/* Until (register and bit) = value, but not for ever */
	.macro	wait register, bit, branch
	movi	a7, TRIES
	movi	a6, \bit
1:	memw
	l32i	a5, \register, 0
	and	a5, a5, a6
	\branch	a5, 2f
	addi	a7, a7, -1
	bnez	a7, 1b
2:
	.endm

	.section .iram1.__chip_early_init,"ax",@progbits
	.literal_position
	.balign	4
	.globl	__chip_early_init
	.type	__chip_early_init, @function
__chip_early_init:
	movi	a2, WDT_CTL
	clear	a2, WDT_CTL_ENABLE

	movi	a2, __mapped_flash_size
	beqz	a2, 9f
	movi	a2, DPORT_CACHE_CTRL
	movi	a3, DPORT_CACHE_CTRL2
	movi	a4, SPI0_CTRL
	clear	a2, DPORT_CACHE_CTRL_CACHE_ENABLE
	wait	a2, DPORT_CACHE_CTRL_CACHE_ENABLE, beqz
	clear	a4, SPI0_CTRL_ENABLE_AHB
	clear	a2, DPORT_CACHE_CTRL_FLUSH
	set	a2, DPORT_CACHE_CTRL_FLUSH
	wait	a2, DPORT_CACHE_CTRL_FLUSHED, bnez
	clear	a2, DPORT_CACHE_CTRL_FLUSH
	set	a4, SPI0_CTRL_ENABLE_AHB
	clear	a2, CACHE_SET_UP
	set	a2, DPORT_CACHE_CTRL_CACHE_32K	/* the first MB of the flash */
	set	a3, DPORT_CACHE_CTRL2_CACHE_IRAM
	set	a2, DPORT_CACHE_CTRL_CACHE_ENABLE
	wait	a2, DPORT_CACHE_CTRL_CACHE_ENABLE, bnez
	isync
9:	ret
	.size	__chip_early_init, . - __chip_early_init

	/* For System.Esp_Clocks: writes a register of the analogue parts.
	 * (Block, Host, Register, Value) */
	.globl	rom_i2c_writeReg
	.set	rom_i2c_writeReg, 0x400072D8
