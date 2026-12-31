/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Part of startup.S in a tasking runtime: the entry of all interrupts, and the
 * switch between two threads.
 *
 * A thread that does not run has on its stack, from the top: the address to go
 * on at, r2 .. r17, r28 and r29. Its descriptor begins with its stack pointer.
 * If an interrupt has stopped it, __gnat_interrupt has saved the rest before.
 *
 * All handlers run on one stack of their own and cannot be interrupted.
 */
#if AVR_FLASH_SIZE > 131072
#  define PC_BYTES 3
#else
#  define PC_BYTES 2
#endif

	/* In the first 128 KB, where a pointer to a routine can reach it */
	.section .lowtext.__gnat_interrupts,"ax",@progbits

	/* Vector N comes here, to call number N - 1 */
	.global	__gnat_interrupts
	.type	__gnat_interrupts, @function
__gnat_interrupts:
	.rept	AVR_VECTORS - 1
	rcall	__gnat_interrupt
	.endr

	/* The stack has the address where the program was stopped, and the one
	 * after the rcall, which tells the number. Registers take its place. */
	.type	__gnat_interrupt, @function
__gnat_interrupt:
	push	r30
	in	r30, SREG
	cli				/* avrxmega3 leaves interrupts enabled */
	push	r31
	push	r30
	in	r30, SPL
	in	r31, SPH
	std	Z+4, r24		/* high byte of the address */
#if PC_BYTES == 3
	std	Z+5, r0
	ldd	r24, Z+6
	std	Z+6, r1
#else
	ldd	r24, Z+5
	std	Z+5, r0
	push	r1
#endif
	clr	r1
	.irp	r, 18, 19, 20, 21, 22, 23, 25, 26, 27, 28, 29
	push	r\r
	.endr
#if AVR_FLASH_SIZE > 65536
	in	r18, RAMPZ
	push	r18
	out	RAMPZ, r1
#endif

#ifdef __AVR_XMEGA__
	/* The interrupt controller lets no other interrupt through until it sees
	 * a RETI. The end of this routine may be far away, in another thread. RETI
	 * enables interrupts, but not before the next instruction. */
	rcall	1f
	cli
	rjmp	2f
1:	reti
2:
#endif

	subi	r24, pm_lo8(__gnat_interrupts)
	clr	r25
	in	r28, SPL
	in	r29, SPH
	lds	r18, interrupt_stack_table
	lds	r19, interrupt_stack_table + 1
	out	SPH, r19
	out	SPL, r18
	XCALL	__gnat_irq_handler
	out	SPH, r29
	out	SPL, r28

	lds	r30, __gnat_running_thread_table
	lds	r31, __gnat_running_thread_table + 1
	lds	r26, first_thread_table
	lds	r27, first_thread_table + 1
	cp	r30, r26
	cpc	r31, r27
	breq	1f
	XCALL	__gnat_context_switch
1:
#if AVR_FLASH_SIZE > 65536
	pop	r18
	out	RAMPZ, r18
#endif
	.irp	r, 29, 28, 27, 26, 25, 23, 22, 21, 20, 19, 18
	pop	r\r
	.endr
#if PC_BYTES == 2
	pop	r1
#endif
	pop	r30
	cbr	r30, 0x80		/* no interrupt before the last instruction */
	out	SREG, r30
	pop	r31
	pop	r30
	pop	r24
	pop	r0
#if PC_BYTES == 3
	pop	r1
#endif
#ifdef __AVR_XMEGA__
	sei
	ret
#else
	reti
#endif
	.size	__gnat_interrupts, . - __gnat_interrupts

	/* From the running thread to the first one that is ready; interrupts are
	 * disabled */
	.section .text.__gnat_context_switch,"ax",@progbits
	.global	__gnat_context_switch
	.type	__gnat_context_switch, @function
__gnat_context_switch:
	.irp	r, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 28, 29
	push	r\r
	.endr
	lds	r30, __gnat_running_thread_table
	lds	r31, __gnat_running_thread_table + 1
	lds	r26, first_thread_table
	lds	r27, first_thread_table + 1
	in	r18, SPL
	in	r19, SPH
	st	Z, r18
	std	Z+1, r19
	sts	__gnat_running_thread_table, r26
	sts	__gnat_running_thread_table + 1, r27
	ld	r18, X+
	ld	r19, X
	out	SPH, r19
	out	SPL, r18
	.irp	r, 29, 28, 17, 16, 15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2
	pop	r\r
	.endr
	ret
	.size	__gnat_context_switch, . - __gnat_context_switch

	/* __gnat_initial_frame (Top, Code, Argument, Buffer) */
	.section .text.__gnat_initial_frame,"ax",@progbits
	.global	__gnat_initial_frame
	.type	__gnat_initial_frame, @function
__gnat_initial_frame:
	movw	r26, r24
	ldi	r24, pm_lo8(__gnat_thread_start)
	ldi	r25, pm_hi8(__gnat_thread_start)
	st	-X, r24
	st	-X, r25
#if PC_BYTES == 3
	st	-X, r1
#endif
	st	-X, r22			/* r2, r3 */
	st	-X, r23
	st	-X, r20			/* r4, r5 */
	st	-X, r21
	ldi	r24, 14
1:	st	-X, r1
	dec	r24
	brne	1b
	sbiw	r26, 1			/* the next free byte */
	movw	r30, r18
	st	Z, r26
	std	Z+1, r27
	ret
	.size	__gnat_initial_frame, . - __gnat_initial_frame

	.section .lowtext.__gnat_thread_start,"ax",@progbits
	.type	__gnat_thread_start, @function
__gnat_thread_start:
	clr	r1
	XCALL	__gnat_thread_begins
	movw	r24, r4
	movw	r30, r2
	icall
	XJMP	__gnat_fault		/* a task does not return */
	.size	__gnat_thread_start, . - __gnat_thread_start
