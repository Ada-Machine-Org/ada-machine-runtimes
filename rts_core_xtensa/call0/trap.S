/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Interrupts and faults of the ESP8266 (LX106: call0 ABI, one interrupt
 * level, no floating point)
 *
 * An interrupt stores the registers in a frame on the stack of the task,
 * changes to the interrupt stack and calls __gnat_irq_handler (1) with
 * interrupts masked. In a tasking runtime that is a procedure of
 * System.BB.Board_Support, and __gnat_irq_epilogue then runs on the stack of
 * the task, because it may switch to another one. In the light profile the
 * program supplies __gnat_irq_handler; without it, an interrupt is a fault.
 *
 * The code has to be in internal memory: it may run while the flash cannot be
 * read.
 */
#define PS_EXCM		0x10		/* exception mode: masks interrupts */
#define PS_UM		0x20		/* use the user vector */

	/* The functions of the ABI keep a12 to a15, but this code needs two */
#define F_A(n)		(4 * (n))	/* a0 to a13 */
#define F_PC		56
#define F_PS		60
#define F_SAR		64
#define FRAME_SIZE	80

	.section .iram1.trap,"ax",@progbits
	.literal_position

	.balign	4
	.globl	__gnat_user_exception
	.type	__gnat_user_exception, @function
__gnat_user_exception:
	rsr	a0, exccause
	beqi	a0, 4, 1f		/* interrupt */
	j	__gnat_fault_9
1:	addi	a0, a1, -FRAME_SIZE
	s32i	a1, a0, F_A (1)
	mov	a1, a0
	.irp	n, 2,3,4,5,6,7,8,9,10,11,12,13
	s32i	a\n, a1, F_A (\n)
	.endr
	rsr	a2, excsave1
	s32i	a2, a1, F_A (0)
	rsr	a2, epc1
	s32i	a2, a1, F_PC
	rsr	a2, ps
	s32i	a2, a1, F_PS
	rsr	a2, sar
	s32i	a2, a1, F_SAR

	/* Leave exception mode with interrupts masked */
	movi	a2, PS_UM | 1
	wsr	a2, ps
	rsync
	mov	a12, a1
#if RTS_TASKING
	/* Level 1 is masked until the end, so this never nests */
	movi	a1, interrupt_stack_table
	l32i	a1, a1, 0
#endif
	movi	a2, 1
	movi	a0, __gnat_irq_handler
	callx0	a0
	mov	a1, a12
#if RTS_TASKING
	movi	a0, __gnat_irq_epilogue
	callx0	a0
#endif

	movi	a2, PS_EXCM | PS_UM | 1
	wsr	a2, ps
	rsync
	l32i	a2, a1, F_SAR
	wsr	a2, sar
	l32i	a2, a1, F_PC
	wsr	a2, epc1
	l32i	a2, a1, F_PS		/* has exception mode on */
	wsr	a2, ps
	.irp	n, 2,3,4,5,6,7,8,9,10,11,12,13,0
	l32i	a\n, a1, F_A (\n)
	.endr
	l32i	a1, a1, F_A (1)
	rsync
	rfe
	.size	__gnat_user_exception, . - __gnat_user_exception

	/* A fault. Nothing returns, so the whole stack of the main program can
	 * be used again. The original a0 is in EXCSAVE_level.
	 *
	 *   __gnat_fault (Vector, Cause, PC, Address, PS, LR)
	 *
	 * Vector is 2 for debug, 3 NMI, 8 kernel, 9 user, 10 double. */
	.macro	fault vector, level, pc, ps
	.balign	4
	.globl	__gnat_fault_\vector
	.type	__gnat_fault_\vector, @function
__gnat_fault_\vector:
	movi	a1, __stack_end
	movi	a2, \vector
	rsr	a3, exccause
	rsr	a4, \pc
	rsr	a5, excvaddr
	rsr	a6, \ps
	rsr	a7, excsave\level
	j	fault_common
	.size	__gnat_fault_\vector, . - __gnat_fault_\vector
	.endm

	fault	2, 2, epc2, eps2
	fault	3, 3, epc3, eps3
	fault	8, 1, epc1, ps
	fault	9, 1, epc1, ps
	fault	10, 1, depc, ps

	.balign	4
fault_common:
	movi	a0, PS_UM | 15
	wsr	a0, ps
	rsync
	movi	a0, __gnat_fault
	callx0	a0
1:	j	1b

#if !RTS_TASKING
	/* An interrupt that the program enabled without a handler */
	.section .iram1.__gnat_irq_handler,"ax",@progbits
	.balign	4
	.weak	__gnat_irq_handler
	.type	__gnat_irq_handler, @function
__gnat_irq_handler:
	movi	a3, 4
	movi	a4, 0
	rsr	a5, interrupt		/* instead of an address: which line */
	rsr	a0, intenable
	and	a5, a5, a0
	rsr	a6, ps
	movi	a7, 0
	movi	a0, __gnat_fault
	jx	a0
	.size	__gnat_irq_handler, . - __gnat_irq_handler
#endif
