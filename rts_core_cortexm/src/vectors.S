/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Vector table for every Cortex-M. The runtime crate defines
 *   RTS_IRQ_COUNT   number of interrupts of the chip
 *   RTS_TASKING     1 if the runtime has a kernel
 *
 * Without a kernel each interrupt goes to __irq<N>_handler, and SVCall,
 * PendSV and SysTick to __svc_handler, __pendsv_handler, __systick_handler.
 * They are weak: an application exports a parameterless procedure under that
 * name to handle the interrupt. With a kernel, handlers are attached with
 * Ada.Interrupts, and every interrupt goes through __gnat_irq_trap.
 */
#include "cortex_m.h"

	.syntax unified
	.thumb
	.altmacro

	.macro weak_irq number
	.weak	__irq\number\()_handler
	.word	__irq\number\()_handler
	.endm

	.macro default_irq number
	.weak	__irq\number\()_handler
	.thumb_set __irq\number\()_handler, __gnat_fault_entry
	.endm

	.section .vectors,"a",%progbits
#if RTS_IRQ_COUNT + 16 > 128
	.p2align 10
#elif RTS_IRQ_COUNT + 16 > 64
	.p2align 9
#else
	.p2align 8
#endif
	.globl	__vectors
	.type	__vectors, %object
__vectors:
	.word	__stack_end
	.word	_start_rom
	.rept	9			/* NMI, faults, reserved */
	.word	__gnat_fault_entry
	.endr
#if RTS_TASKING
	.word	__gnat_sv_call_trap
	.word	__gnat_fault_entry	/* debug monitor */
	.word	__gnat_fault_entry
	.word	__gnat_pend_sv_trap
	.word	__gnat_sys_tick_trap
	.rept	RTS_IRQ_COUNT
	.word	__gnat_irq_trap
	.endr
#else
	.word	__svc_handler
	.word	__gnat_fault_entry
	.word	__gnat_fault_entry
	.word	__pendsv_handler
	.word	__systick_handler
	.set	i, 0
	.rept	RTS_IRQ_COUNT
	weak_irq %i
	.set	i, i+1
	.endr
#endif
	.size	__vectors, . - __vectors

	.section .text.__gnat_fault_entry,"ax",%progbits
	.p2align 2
	.globl	__gnat_fault_entry
	.type	__gnat_fault_entry, %function
	.thumb_func
__gnat_fault_entry:
	cpsid	i
	movs	r0, #4			/* which stack was in use? */
	mov	r1, lr
	tst	r0, r1
	bne	1f
	mrs	r3, msp
#if defined(__ARM_ARCH_8M_MAIN__)
	mrs	r5, msplim
#endif
	b	2f
1:	mrs	r3, psp
#if defined(__ARM_ARCH_8M_MAIN__)
	mrs	r5, psplim
#endif
2:	mrs	r0, ipsr
	/* The stack is the lowest thing in memory. After an overflow the
	 * processor could not store the frame, and reading it would fault
	 * again. */
	movs	r1, #0
	movs	r2, #0
	ldr	r4, =__ram_start
	cmp	r3, r4
	blo	3f
#if defined(__ARM_ARCH_8M_MAIN__)
	cmp	r3, r5			/* so it is without room above the limit */
	beq	3f
#endif
	ldr	r1, [r3, #24]
	ldr	r2, [r3, #20]
	/* A second bus fault of a write that was buffered can come before this
	 * code has left the first fault. Then the frame is the one from below:
	 * go on with what it holds. */
	ldr	r4, =__gnat_fault
	subs	r4, #1
	cmp	r1, r4
	bne	3f
	ldr	r0, [r3, #0]
	ldr	r1, [r3, #4]
	ldr	r2, [r3, #8]
3:	ldr	r3, =__stack_end	/* nothing returns: use all of it again */
#if defined(__ARM_ARCH_8M_MAIN__)
	movs	r4, #0
	msr	msplim, r4
#endif
	msr	msp, r3
#if defined(__ARM_FP)
	/* The registers of the floating-point unit are not to be stored any more
	 * in the frame that was reserved for them: it may be outside of the
	 * stack */
	ldr	r3, =FPU_FPCCR
	ldr	r4, [r3]
	bic	r4, r4, #FPU_FPCCR_LSPACT
	str	r4, [r3]
#endif
	/* A fault in the handler of a HardFault would lock the processor up, and
	 * it could not even restart. So go back to Thread mode, with a frame that
	 * leads to __gnat_fault. PRIMASK stays set. If the fault came from an
	 * interrupt handler, Armv6-M cannot do that. */
#if __ARM_ARCH > 6
	ldr	r3, =SCB_CCR		/* with other */
	ldr	r6, [r3]		/* exceptions still active */
	orr	r6, r6, #SCB_CCR_NONBASETHRDENA
	str	r6, [r3]
#else
	mov	r4, lr
	movs	r5, #8			/* EXC_RETURN: to Thread mode */
	tst	r4, r5
	beq	4f
#endif
	movs	r5, #0
	ldr	r3, =SCB_SCR		/* with SLEEPONEXIT the processor */
	str	r5, [r3]		/* would sleep instead of going on */
	msr	control, r5		/* privileged, whatever it was before */
	dsb
	isb
	sub	sp, #32
	str	r0, [sp, #0]
	str	r1, [sp, #4]
	str	r2, [sp, #8]
	movs	r3, #0
	str	r3, [sp, #20]		/* LR */
	ldr	r3, =__gnat_fault
	movs	r5, #1
	bics	r3, r3, r5		/* the frame has the address without T */
	str	r3, [sp, #24]
	ldr	r3, =0x01000000		/* xPSR: T */
	str	r3, [sp, #28]
	/* EXC_RETURN 0xFFFFFFF9: Thread mode, main stack, a frame without
	 * floating point; on Armv8-M in the Secure state. Not made from LR, which
	 * is wrong itself if the fault was a return with a wrong value. */
	movs	r4, #6
	mvns	r4, r4
	bx	r4
#if __ARM_ARCH == 6
4:	ldr	r3, =__gnat_fault
	bx	r3
#endif
	.size	__gnat_fault_entry, . - __gnat_fault_entry
	.pool

#if RTS_TASKING
	/* Only an alarm on SysTick defines this one (System.BB.Alarm) */
	.weak	__gnat_sys_tick_trap
	.thumb_set __gnat_sys_tick_trap, __gnat_fault_entry
#else
	.weak	__svc_handler
	.thumb_set __svc_handler, __gnat_fault_entry
	.weak	__pendsv_handler
	.thumb_set __pendsv_handler, __gnat_fault_entry
	.weak	__systick_handler
	.thumb_set __systick_handler, __gnat_fault_entry
	.set	i, 0
	.rept	RTS_IRQ_COUNT
	default_irq %i
	.set	i, i+1
	.endr
#endif

#if !RTS_UNWIND
	/* Ada objects refer to it, but nothing is ever unwound */
	.section .text.__aeabi_unwind_cpp_pr0,"ax",%progbits
	.weak	__aeabi_unwind_cpp_pr0
	.weak	__aeabi_unwind_cpp_pr1
	.type	__aeabi_unwind_cpp_pr0, %function
	.type	__aeabi_unwind_cpp_pr1, %function
	.thumb_func
__aeabi_unwind_cpp_pr0:
	.thumb_func
__aeabi_unwind_cpp_pr1:
	bx	lr
#endif
