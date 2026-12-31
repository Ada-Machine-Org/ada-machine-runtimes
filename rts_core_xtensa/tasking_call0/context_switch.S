/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * __gnat_context_switch (Running, First) with the call0 ABI
 *
 * Both parameters are the address of a pointer to a thread, and a thread
 * begins with its context buffer: a0, a1 and a12 to a15, the registers that a
 * function has to keep. Interrupts are masked. An interrupted thread has its
 * other registers in the frame of trap.S.
 */
	.section .iram1.__gnat_context_switch,"ax",@progbits
	.balign	4
	.globl	__gnat_context_switch
	.type	__gnat_context_switch, @function
__gnat_context_switch:
	l32i	a4, a2, 0
	l32i	a5, a3, 0
	s32i	a0, a4, 0
	s32i	a1, a4, 4
	s32i	a12, a4, 8
	s32i	a13, a4, 12
	s32i	a14, a4, 16
	s32i	a15, a4, 20
	s32i	a5, a2, 0		/* running := first */
	l32i	a0, a5, 0
	l32i	a1, a5, 4
	l32i	a12, a5, 8
	l32i	a13, a5, 12
	l32i	a14, a5, 16
	l32i	a15, a5, 20
	ret
	.size	__gnat_context_switch, . - __gnat_context_switch

	/* Where a new thread begins (Initialize_Context): a12 is the entry
	 * point, a13 its argument */
	.section .iram1.__gnat_thread_start,"ax",@progbits
	.literal_position
	.balign	4
	.globl	__gnat_thread_start
	.type	__gnat_thread_start, @function
__gnat_thread_start:
	movi	a0, __gnat_thread_unmask
	callx0	a0
	mov	a2, a13
	callx0	a12
1:	j	1b			/* a thread does not return */
	.size	__gnat_thread_start, . - __gnat_thread_start
