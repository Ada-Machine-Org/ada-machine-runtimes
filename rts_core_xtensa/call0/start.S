/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Start with the call0 ABI. The boot loader in the ROM has loaded the code of
 * this section and .data, and calls _start with its own stack and vectors.
 *
 * The chip adds two routines:
 *   __chip_early_init   assembler, called before .bss is cleared: watchdog,
 *                       access to the flash. Must be in internal memory.
 *   __gnat_clock_init   System.Esp_Clocks
 */
#define PS_UM		0x20

	.section .iram1.start,"ax",@progbits
	.literal_position
	.balign	4
	.globl	_start
	.type	_start, @function
_start:
	movi	a0, PS_UM | 15
	wsr	a0, ps
	rsync
	movi	a0, 0
	wsr	a0, intenable
	wsr	a0, icountlevel
	movi	a2, -1
	wsr	a2, intclear
	movi	a2, __vectors
	wsr	a2, vecbase
	rsync
	movi	a1, __stack_end

	movi	a0, __chip_early_init
	callx0	a0

	movi	a2, __bss_start
	movi	a3, __bss_end
	movi	a4, 0
	j	2f
1:	s32i	a4, a2, 0
	addi	a2, a2, 4
2:	bltu	a2, a3, 1b

	movi	a0, __gnat_clock_init
	callx0	a0
	rsil	a2, 0
	movi	a0, main
	callx0	a0
	movi	a0, __gnat_main_done
	callx0	a0
1:	j	1b
	.size	_start, . - _start


#if !RTS_TASKING
	/* The main program has returned. In a tasking runtime the environment
	 * task then waits for ever and lets the others run; see s-maidon.adb. */
	.section .text.__gnat_main_done,"ax",@progbits
	.balign	4
	.weak	__gnat_main_done
	.type	__gnat_main_done, @function
__gnat_main_done:
	waiti	0
	j	__gnat_main_done
	.size	__gnat_main_done, . - __gnat_main_done
#endif
