/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * __gnat_context_switch (Running, First) with the windowed ABI
 *
 * Both parameters are the address of a pointer to a thread, and a thread
 * begins with its context buffer: a0, a1, FCR, FSR. The other registers of
 * the callers go to their stack frames. The new thread gets them back from
 * its own ones, one frame at a time, when functions return. All registers of
 * the floating-point unit belong to the caller of a function, so the compiler
 * has stored those that it needs.
 *
 * Interrupts of level 1 to 3 are masked. An interrupted thread has its other
 * registers in the frame of trap.S.
 */
#include "../windowed/xtensa_windowed.inc"

	.section .iram1.__gnat_context_switch,"ax",@progbits
	.literal_position
	.balign	4
	.globl	__gnat_context_switch
	.type	__gnat_context_switch, @function
__gnat_context_switch:
	entry	a1, 32
	spill_all_windows
	l32i	a4, a2, 0
	l32i	a5, a3, 0
	s32i	a0, a4, 0
	s32i	a1, a4, 4
	rur	a6, fcr
	s32i	a6, a4, 8
	rur	a6, fsr
	s32i	a6, a4, 12
	s32i	a5, a2, 0		/* running := first */
	l32i	a6, a5, 8
	wur	a6, fcr
	l32i	a6, a5, 12
	wur	a6, fsr
	l32i	a0, a5, 0
	l32i	a1, a5, 4
	retw				/* finds the caller's window empty */
	.size	__gnat_context_switch, . - __gnat_context_switch

	/* Where a new thread begins: Initialize_Context has prepared a frame
	 * as if this code had called __gnat_context_switch with call4.
	 * a2 is the entry point, a3 its argument. */
	.section .iram1.__gnat_thread_start,"ax",@progbits
	.literal_position
	.balign	4
	.globl	__gnat_thread_start
	.type	__gnat_thread_start, @function
__gnat_thread_start:
	movi	a8, __gnat_thread_unmask
	callx8	a8
	mov	a10, a3
	callx8	a2
1:	j	1b			/* a thread does not return */
	.size	__gnat_thread_start, . - __gnat_thread_start
