/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Interrupts and faults with the windowed ABI
 *
 * An interrupt stores the registers in a frame on the stack of the task,
 * empties the register windows, changes to the interrupt stack and calls
 *
 *     __gnat_irq_handler (Level)
 *
 * with levels 1 to 3 masked. In a tasking runtime that is a procedure of
 * System.BB.Board_Support, and __gnat_irq_epilogue then runs on the stack of
 * the task, because it may switch to another one. In the light profile the
 * program supplies __gnat_irq_handler; without it, an interrupt is a fault.
 *
 * The code has to be in internal memory: it may run while the flash cannot be
 * read.
 */
#include "xtensa_windowed.inc"

/* The frame begins 256 bytes below the stack pointer. The highest 16 bytes
 * stay free: the caller of the interrupted code has its registers there. */
#define F_A(n)		(4 * (n))
#define F_PC		64
#define F_PS		68
#define F_SAR		72
#define F_LBEG		76
#define F_LEND		80
#define F_LCOUNT	84
#define F_SCOMPARE1	88
#define F_BR		92
#define F_ACCLO		96
#define F_ACCHI		100
#define F_MR(n)		(104 + 4 * (n))
#define F_FCR		120
#define F_FSR		124
#define F_FR(n)		(128 + 4 * (n))
#define F_F64R_LO	192
#define F_F64R_HI	196
#define F_F64S		200
#define FRAME_STEP	256

	.section .iram1.trap,"ax",@progbits
	.literal_position

	/* The original a0 is in EXCSAVE_level, and exception mode is on. With
	 * it, a4 to a15 can be read although they may belong to callers, but
	 * must not be changed yet. */
	.macro	begin_frame level, ps
	addmi	a0, a1, -FRAME_STEP
	s32i	a1, a0, F_A (1)
	s32i	a2, a0, F_A (2)
	s32i	a3, a0, F_A (3)
	rsr	a2, excsave\level
	s32i	a2, a0, F_A (0)
	rsr	a2, epc\level
	s32i	a2, a0, F_PC
	rsr	a2, \ps
	s32i	a2, a0, F_PS
	movi	a3, \level
	.endm

	.balign	4
	.globl	__gnat_user_exception
	.type	__gnat_user_exception, @function
__gnat_user_exception:
	rsr	a0, exccause
	beqi	a0, 4, 1f		/* interrupt of level 1 */
	beqi	a0, 5, 2f		/* movsp needs the caller's registers */
	j	__gnat_fault_9
2:	j	_xt_alloca_exc
1:	begin_frame 1, ps
	j	irq_common
	.size	__gnat_user_exception, . - __gnat_user_exception

	.balign	4
	.globl	__gnat_irq_level_2
	.type	__gnat_irq_level_2, @function
__gnat_irq_level_2:
	begin_frame 2, eps2
	j	irq_common
	.size	__gnat_irq_level_2, . - __gnat_irq_level_2

	.balign	4
	.globl	__gnat_irq_level_3
	.type	__gnat_irq_level_3, @function
__gnat_irq_level_3:
	begin_frame 3, eps3
	/* fall through */
irq_common:
	.irp	n, 4,5,6,7,8,9,10,11,12,13,14,15
	s32i	a\n, a0, F_A (\n)
	.endr
	rsr	a2, sar
	s32i	a2, a0, F_SAR
	rsr	a2, lbeg
	s32i	a2, a0, F_LBEG
	rsr	a2, lend
	s32i	a2, a0, F_LEND
	rsr	a2, lcount
	s32i	a2, a0, F_LCOUNT
	movi	a2, 0			/* or the handler could jump to LBEG */
	wsr	a2, lcount
	rsr	a2, scompare1
	s32i	a2, a0, F_SCOMPARE1
	rsr	a2, br
	s32i	a2, a0, F_BR
	rsr	a2, acclo
	s32i	a2, a0, F_ACCLO
	rsr	a2, acchi
	s32i	a2, a0, F_ACCHI
	.irp	n, 0,1,2,3
	rsr	a2, m\n
	s32i	a2, a0, F_MR (\n)
	.endr
	rur	a2, fcr
	s32i	a2, a0, F_FCR
	rur	a2, fsr
	s32i	a2, a0, F_FSR
	.irp	n, 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15
	ssi	f\n, a0, F_FR (\n)
	.endr
#if __XCHAL_HAVE_DFP_ACCEL
	rur	a2, f64r_lo
	s32i	a2, a0, F_F64R_LO
	rur	a2, f64r_hi
	s32i	a2, a0, F_F64R_HI
	rur	a2, f64s
	s32i	a2, a0, F_F64S
#endif

	/* Leave exception mode, so that windows can be saved. EXCSAVE1 and
	 * EPC1 are free again for the exceptions that this causes. */
	mov	a2, a0
	movi	a0, PS_MASKED
	wsr	a0, ps
	rsync
	movi	a0, 0
	spill_all_windows

	movi	a4, __gnat_irq_nesting
	l32i	a5, a4, 0
	addi	a6, a5, 1
	s32i	a6, a4, 0
	mov	a7, a2
#if RTS_TASKING
	bnez	a5, 1f
	movi	a7, interrupt_stack_table
	l32i	a7, a7, 0
1:
#endif
	open_frame a7, a6
	mov	a10, a3
	movi	a8, __gnat_irq_handler
	callx8	a8

	/* a2 to a7 are as before the call */
	rsil	a8, 3
	s32i	a5, a4, 0
#if RTS_TASKING
	bnez	a5, 1f
	open_frame a2, a6
	movi	a8, __gnat_irq_epilogue
	callx8	a8
	rsil	a8, 3
1:
#endif

	/* Exception mode again: no window exception from here on, because it
	 * would change EPC1 */
	movi	a4, PS_MASKED | PS_EXCM
	wsr	a4, ps
	rsync
	l32i	a4, a2, F_SAR
	wsr	a4, sar
	l32i	a4, a2, F_LBEG
	wsr	a4, lbeg
	l32i	a4, a2, F_LEND
	wsr	a4, lend
	l32i	a4, a2, F_LCOUNT
	wsr	a4, lcount
	l32i	a4, a2, F_SCOMPARE1
	wsr	a4, scompare1
	l32i	a4, a2, F_BR
	wsr	a4, br
	l32i	a4, a2, F_ACCLO
	wsr	a4, acclo
	l32i	a4, a2, F_ACCHI
	wsr	a4, acchi
	.irp	n, 0,1,2,3
	l32i	a4, a2, F_MR (\n)
	wsr	a4, m\n
	.endr
	l32i	a4, a2, F_FCR
	wur	a4, fcr
	l32i	a4, a2, F_FSR
	wur	a4, fsr
	.irp	n, 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15
	lsi	f\n, a2, F_FR (\n)
	.endr
#if __XCHAL_HAVE_DFP_ACCEL
	l32i	a4, a2, F_F64R_LO
	wur	a4, f64r_lo
	l32i	a4, a2, F_F64R_HI
	wur	a4, f64r_hi
	l32i	a4, a2, F_F64S
	wur	a4, f64s
#endif
	mov	a0, a2
	.irp	n, 4,5,6,7,8,9,10,11,12,13,14,15
	l32i	a\n, a0, F_A (\n)
	.endr
	beqi	a3, 3, exit_3
	beqi	a3, 2, exit_2

	.macro	end_frame level, ps, return:vararg
	l32i	a2, a0, F_PS
	wsr	a2, \ps
	l32i	a2, a0, F_PC
	wsr	a2, epc\level
	l32i	a3, a0, F_A (3)
	l32i	a2, a0, F_A (2)
	l32i	a1, a0, F_A (1)
	l32i	a0, a0, F_A (0)
	rsync
	\return
	.endm

	end_frame 1, ps, rfe		/* the stored PS has exception mode on */
exit_2:	end_frame 2, eps2, rfi 2
exit_3:	end_frame 3, eps3, rfi 3
	.size	__gnat_irq_level_3, . - __gnat_irq_level_3

	.section .bss.__gnat_irq_nesting,"aw",@nobits
	.balign	4
__gnat_irq_nesting:
	.space	4			/* interrupts that are being handled */

	/* A fault. Nothing returns, so all windows and the whole stack of the
	 * main program can be used again. a0 is in EXCSAVE_level.
	 *
	 *   __gnat_fault (Vector, Cause, PC, Address, PS, LR)
	 *
	 * Vector is the level, or 8 kernel, 9 user, 10 double. For an interrupt
	 * (level 4, 5 and 7; 6 is the debugger), Cause is 4 and Address has the
	 * lines that wait. */
	.section .iram1.fault,"ax",@progbits
	.literal_position

	.macro	fault vector, level, pc, ps, interrupt=0
	.balign	4
	.globl	__gnat_fault_\vector
	.type	__gnat_fault_\vector, @function
__gnat_fault_\vector:
	mov	a0, a1			/* the original a0 is in EXCSAVE */
	movi	a1, fault_area
	s32i	a0, a1, 24
	movi	a0, \vector
	s32i	a0, a1, 0
	.if	\interrupt
	movi	a0, 4
	.else
	rsr	a0, exccause
	.endif
	s32i	a0, a1, 4
	rsr	a0, \pc
	s32i	a0, a1, 8
	.if	\interrupt
	rsr	a0, interrupt
	rsr	a2, intenable
	and	a0, a0, a2
	.else
	rsr	a0, excvaddr
	.endif
	s32i	a0, a1, 12
	rsr	a0, \ps
	s32i	a0, a1, 16
	rsr	a0, excsave\level
	s32i	a0, a1, 20
	j	fault_common
	.size	__gnat_fault_\vector, . - __gnat_fault_\vector
	.endm

	fault	4, 4, epc4, eps4, 1
	fault	5, 5, epc5, eps5, 1
	fault	6, 6, epc6, eps6
	fault	7, 7, epc7, eps7, 1
	fault	8, 1, epc1, ps
	fault	9, 1, epc1, ps
	fault	10, 1, depc, ps

	.balign	4
fault_common:
	/* System.Interrupt_Lock sets level 3, which would let an interrupt of a
	 * higher level in again */
	movi	a0, 0
	wsr	a0, intenable
	movi	a0, PS_UM | PS_INTLEVEL (15)
	wsr	a0, ps
	rsync
	movi	a0, 0
	wsr	a0, windowbase
	rsync				/* now the registers have changed */
	movi	a0, 1
	wsr	a0, windowstart
	rsync
	movi	a0, PS_WOE | PS_UM | PS_INTLEVEL (15)
	wsr	a0, ps
	rsync
	movi	a0, 0
	wsr	a0, lcount
	movi	a2, __stack_end
	open_frame a2, a3
	movi	a3, fault_area
	l32i	a10, a3, 0
	l32i	a11, a3, 4
	l32i	a12, a3, 8
	l32i	a13, a3, 12
	l32i	a14, a3, 16
	l32i	a15, a3, 20
	movi	a8, __gnat_fault
	callx8	a8
1:	j	1b

	.section .noinit.fault_area,"aw",@nobits
	.balign	4
	.globl	__fault_area
__fault_area:
fault_area:
	.space	28			/* as above, then the stack pointer */

#if !RTS_TASKING
	/* An interrupt that the program enabled without a handler */
	.section .iram1.__gnat_irq_handler,"ax",@progbits
	.balign	4
	.weak	__gnat_irq_handler
	.type	__gnat_irq_handler, @function
__gnat_irq_handler:
	entry	a1, 32
	mov	a10, a2
	movi	a11, 4
	movi	a12, 0
	rsr	a13, interrupt		/* instead of an address: which line */
	rsr	a8, intenable
	and	a13, a13, a8
	movi	a8, 0
	wsr	a8, intenable
	rsr	a14, ps
	movi	a15, 0
	movi	a8, __gnat_fault
	callx8	a8
	.size	__gnat_irq_handler, . - __gnat_irq_handler
#endif
