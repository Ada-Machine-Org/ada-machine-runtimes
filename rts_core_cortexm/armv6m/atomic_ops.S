/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Atomic read-modify-write for Armv6-M, which has no exclusive instructions.
 * LLVM, with the switch +atomics-32, uses plain loads and stores for objects up
 * to 4 bytes and calls the routines below for the rest. GCC calls __atomic_*,
 * which are made of these (rts_sources/gcc_atomics):
 *
 *   T __sync_lock_test_and_set_N     (T *object, T value)
 *   T __sync_val_compare_and_swap_N  (T *object, T expected, T value)
 *   T __sync_fetch_and_OP_N          (T *object, T value)
 *
 * All return what the object held before, for N = 1, 2 and 4.
 *
 * The interrupts of this core are masked meanwhile. That is enough for one
 * core only: another one would need a hardware lock, which the plain stores of
 * the compiler do not take.
 *
 * 8 bytes are not supported (__atomic_*_8), as on every other Cortex-M.
 */
	.syntax unified
	.thumb

	.macro begin name
	.section .text.\name,"ax",%progbits
	.p2align 1
	.globl	\name
	.type	\name, %function
	.thumb_func
\name:
	.endm

	/* r0 object, r1 value, r2 old value, r3 PRIMASK, r12 scratch */

	.macro exchange size, load, store
	begin	__sync_lock_test_and_set_\size
	mrs	r3, PRIMASK
	cpsid	i
	\load	r2, [r0]
	\store	r1, [r0]
	msr	PRIMASK, r3
	mov	r0, r2
	bx	lr
	.size	__sync_lock_test_and_set_\size, . - __sync_lock_test_and_set_\size
	.endm

	.macro compare_exchange size, load, store, extend
	begin	__sync_val_compare_and_swap_\size
	push	{r4, lr}
	.ifnb	\extend
	\extend	r1, r1			/* the caller may leave high bits */
	.endif
	mrs	r3, PRIMASK
	cpsid	i
	\load	r4, [r0]
	cmp	r4, r1
	bne	1f
	\store	r2, [r0]
1:	msr	PRIMASK, r3
	mov	r0, r4
	pop	{r4, pc}
	.size	__sync_val_compare_and_swap_\size, . - __sync_val_compare_and_swap_\size
	.endm

	.macro nand
	ands	r1, r2
	mvns	r1, r1
	.endm

	/* The operation computes r1 from r2 (old) and r1 (value) */

	.macro fetch op, size, load, store, operation:vararg
	begin	__sync_fetch_and_\op\()_\size
	mrs	r3, PRIMASK
	cpsid	i
	\load	r2, [r0]
	\operation
	\store	r1, [r0]
	msr	PRIMASK, r3
	mov	r0, r2
	bx	lr
	.size	__sync_fetch_and_\op\()_\size, . - __sync_fetch_and_\op\()_\size
	.endm

	/* Stores the value, but not if "skip" is true for "value ? old" */

	.macro select op, size, load, store, extend, skip
	begin	__sync_fetch_and_\op\()_\size
	push	{r4, r5, r6, lr}
	mrs	r3, PRIMASK
	cpsid	i
	\load	r2, [r0]
	.ifnb	\extend
	\extend	r4, r1
	\extend	r5, r2
	.else
	mov	r4, r1
	mov	r5, r2
	.endif
	cmp	r4, r5
	\skip	1f
	\store	r1, [r0]
1:	msr	PRIMASK, r3
	mov	r0, r2
	pop	{r4, r5, r6, pc}
	.size	__sync_fetch_and_\op\()_\size, . - __sync_fetch_and_\op\()_\size
	.endm

	.macro all size, load, store, signed, unsigned
	exchange \size, \load, \store
	compare_exchange \size, \load, \store, \unsigned
	fetch	add, \size, \load, \store, adds r1, r2, r1
	fetch	sub, \size, \load, \store, subs r1, r2, r1
	fetch	and, \size, \load, \store, ands r1, r2
	fetch	or, \size, \load, \store, orrs r1, r2
	fetch	xor, \size, \load, \store, eors r1, r2
	fetch	nand, \size, \load, \store, nand
	select	max, \size, \load, \store, \signed, ble
	select	min, \size, \load, \store, \signed, bge
	select	umax, \size, \load, \store, \unsigned, bls
	select	umin, \size, \load, \store, \unsigned, bhs
	.endm

	all	1, ldrb, strb, sxtb, uxtb
	all	2, ldrh, strh, sxth, uxth
	all	4, ldr, str
