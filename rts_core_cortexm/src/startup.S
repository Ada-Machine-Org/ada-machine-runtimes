/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Start of every Cortex-M: stack, vector table, floating-point unit, memory,
 * clocks, main. Only instructions of Armv6-M outside of #if.
 *
 * A chip adds two routines, both optional:
 *   __chip_early_init   assembler, may use no RAM and no stack
 *   __gnat_clock_init   Ada, after .data and .bss are ready
 */
#include "cortex_m.h"

	.syntax unified
	.thumb

	.section .text._start_rom,"ax",%progbits
	.p2align 2
	.globl	_start_rom
	.type	_start_rom, %function
	.thumb_func
_start_rom:
	cpsid	i
	ldr	r0, =__chip_early_init
	cmp	r0, #0
	beq	1f
	blx	r0
1:	/* A boot loader, or a debugger that starts the program again without a
	 * reset, may have left other values here: the stack of a task, its limit,
	 * a raised priority */
	movs	r1, #0
#if __ARM_ARCH > 6
	msr	basepri, r1
#endif
#if defined(__ARM_ARCH_8M_MAIN__)
	msr	psplim, r1
	msr	msplim, r1
#endif
	msr	control, r1
	msr	psp, r1			/* unknown after a reset; 0 is no stack */
	isb
	ldr	r0, =__stack_end
#if defined(__ARM_ARCH_8M_MAIN__)
	msr	msp, r0
	ldr	r1, =__stack_start	/* an overflow becomes a fault */
	msr	msplim, r1
#else
	msr	msp, r0
#endif
#if __ARM_ARCH > 6
	/* Memory and usage faults have their own exceptions: the number says
	 * more, and a stack overflow on Armv8-M is taken even without room for a
	 * frame. Bus faults stay with HardFault. The one of a write comes late,
	 * and as an exception of its own it would wait until an interrupt handler
	 * has returned: it would blame the code after that. */
	ldr	r0, =SCB_SHCSR
	ldr	r1, [r0]
	orr	r1, r1, #(SCB_SHCSR_MEMFAULTENA | SCB_SHCSR_USGFAULTENA)
	str	r1, [r0]
#endif
	ldr	r0, =__vectors
	ldr	r1, =SCB_VTOR		/* reads as zero where missing */
	str	r0, [r1]
#if defined(__ARM_FP)
	ldr	r0, =SCB_CPACR
	ldr	r1, [r0]
	orr	r1, r1, #(SCB_CPACR_CP10 | SCB_CPACR_CP11)
	str	r1, [r0]
	dsb
	isb
#endif

	/* .data, a word at a time; nothing to do if it is already in place */
	ldr	r0, =__data_start
	ldr	r1, =__data_end
	ldr	r2, =__data_load
	cmp	r0, r2
	beq	3f
	b	2f
1:	ldr	r3, [r2]
	str	r3, [r0]
	adds	r2, r2, #4
	adds	r0, r0, #4
2:	cmp	r0, r1
	blo	1b

3:	ldr	r0, =__bss_start
	ldr	r1, =__bss_end
	movs	r2, #0
	b	2f
1:	str	r2, [r0]
	adds	r0, r0, #4
2:	cmp	r0, r1
	blo	1b

	ldr	r0, =__gnat_clock_init
	cmp	r0, #0
	beq	1f
	blx	r0
1:	cpsie	i
	bl	main
	bl	__gnat_main_done
	.size	_start_rom, . - _start_rom
	.pool

	.weak	__chip_early_init
	.weak	__gnat_clock_init

#if !RTS_TASKING
	/* The main program has returned. In a tasking runtime the environment
	 * task then waits for ever and lets the others run; see s-maidon.adb. */
	.section .text.__gnat_main_done,"ax",%progbits
	.weak	__gnat_main_done
	.type	__gnat_main_done, %function
	.thumb_func
__gnat_main_done:
	cpsid	i			/* see Power_Down in s-bbbosu.adb */
	dsb
	wfi
	.rept	12
	nop
	.endr
	cpsie	i
	isb
	b	__gnat_main_done
	.size	__gnat_main_done, . - __gnat_main_done
#endif
