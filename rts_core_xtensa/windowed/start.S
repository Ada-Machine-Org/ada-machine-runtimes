/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Start with the windowed ABI. The boot loader in the ROM has loaded the code
 * of this section and .data, and calls _start with its own stack, vectors and
 * register windows.
 *
 * The chip adds two routines:
 *   __chip_early_init   assembler, called before .bss is cleared: watchdogs,
 *                       second core, access to the flash. Must be in internal
 *                       memory.
 *   __gnat_clock_init   System.Esp_Clocks
 */
#include "xtensa_windowed.inc"

#ifdef __XTENSA_EB__
#error "GCC needs its plug-in for the ESP32: set XTENSA_GNU_CONFIG, see docs/chips/esp32.md"
#endif

	.section .iram1.start,"ax",@progbits
	.literal_position
	.balign	4
	.globl	_start
	.type	_start, @function
_start:
	movi	a0, PS_UM | PS_INTLEVEL (15)
	wsr	a0, ps
	rsync
	movi	a0, 0
	wsr	a0, windowbase
	rsync				/* now the registers have changed */
	movi	a0, 1
	wsr	a0, windowstart
	rsync
	movi	a0, 0
	wsr	a0, intenable
	wsr	a0, lcount
	wsr	a0, icountlevel
#if RTS_NO_LOOP_BUFFER
	/* Erratum 572: a loop instruction can fail while its body is in the
	 * loop buffer (XCHAL_ERRATUM_572 of ESP-IDF) */
	wsr	a0, memctl
#endif
	movi	a2, -1
	wsr	a2, intclear
	movi	a2, RTS_CPENABLE	/* coprocessors: floating point */
	wsr	a2, cpenable
	movi	a2, __vectors
	wsr	a2, vecbase
	movi	a2, PS_WOE | PS_UM | PS_INTLEVEL (15)
	wsr	a2, ps
	rsync

	movi	a2, __stack_end
	open_frame a2, a3

	movi	a8, __chip_early_init
	callx8	a8

	movi	a2, __bss_start
	movi	a3, __bss_end
	movi	a4, 0
	j	2f
1:	s32i	a4, a2, 0
	addi	a2, a2, 4
2:	bltu	a2, a3, 1b

	movi	a8, __gnat_clock_init
	callx8	a8
	rsil	a2, 0
	movi	a8, main
	callx8	a8
	movi	a8, __gnat_main_done
	callx8	a8
1:	j	1b
	.size	_start, . - _start

	/* Nothing calls the exception vectors, so name them here: that is what
	 * makes the linker take vectors.o out of the library. */
	.globl	__exception_vectors

#if !RTS_TASKING
	/* The main program has returned. In a tasking runtime the environment
	 * task then waits for ever and lets the others run; see s-maidon.adb. */
	.section .text.__gnat_main_done,"ax",@progbits
	.balign	4
	.weak	__gnat_main_done
	.type	__gnat_main_done, @function
__gnat_main_done:
	entry	a1, 32
1:	waiti	0
	j	1b
	.size	__gnat_main_done, . - __gnat_main_done
#endif
