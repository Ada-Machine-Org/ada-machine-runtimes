/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Read-modify-write operations for the LX106, which has no instruction for
 * them: the functions that LLVM calls with +forced-atomics. They mask
 * interrupts for a few cycles, which is enough with one core. The address must
 * be in data memory for operands of one or two bytes, because the instruction
 * memory of the ESP8266 only allows accesses to whole words.
 */
	/* a2 address, a3 operand; returns the old value */
	.macro	fetch_and name, size, load, store, op:vararg
	.section .text.__sync_\name\()_\size,"ax",@progbits
	.balign	4
	.globl	__sync_\name\()_\size
	.type	__sync_\name\()_\size, @function
__sync_\name\()_\size:
	rsil	a5, 1
	\load	a4, a2, 0
	\op
	\store	a6, a2, 0
	wsr	a5, ps
	rsync
	mov	a2, a4
	ret
	.size	__sync_\name\()_\size, . - __sync_\name\()_\size
	.endm

	/* The larger or smaller one of a4 and a3 in a6 */
	.macro	select branch
	mov	a6, a4
	\branch	a4, a3, 1f
	mov	a6, a3
1:
	.endm

	/* The same for small operands without sign. The compiler leaves any value
	 * in the upper bits of a3. */
	.macro	select_unsigned branch, bits
	extui	a8, a3, 0, \bits
	mov	a6, a4
	\branch	a4, a8, 1f
	mov	a6, a8
1:
	.endm

	/* Sign extension of the operands to 32 bits */
	.macro	select_signed branch, shift
	slli	a7, a4, \shift
	slli	a8, a3, \shift
	mov	a6, a4
	\branch	a7, a8, 1f
	mov	a6, a3
1:
	.endm

	.macro	nand
	and	a6, a4, a3
	movi	a7, -1
	xor	a6, a6, a7
	.endm

	/* a2 address, a3 expected, a4 new value; returns the old value */
	.macro	compare_and_swap size, load, store
	.section .text.__sync_val_compare_and_swap_\size,"ax",@progbits
	.balign	4
	.globl	__sync_val_compare_and_swap_\size
	.type	__sync_val_compare_and_swap_\size, @function
__sync_val_compare_and_swap_\size:
	.if	\size < 4
	extui	a3, a3, 0, 8 * \size
	.endif
	rsil	a5, 1
	\load	a6, a2, 0
	bne	a6, a3, 1f
	\store	a4, a2, 0
1:	wsr	a5, ps
	rsync
	mov	a2, a6
	ret
	.size	__sync_val_compare_and_swap_\size, . - __sync_val_compare_and_swap_\size
	.endm

	.macro	all_operations size, load, store
	fetch_and lock_test_and_set, \size, \load, \store, mov a6, a3
	fetch_and fetch_and_add, \size, \load, \store, add a6, a4, a3
	fetch_and fetch_and_sub, \size, \load, \store, sub a6, a4, a3
	fetch_and fetch_and_and, \size, \load, \store, and a6, a4, a3
	fetch_and fetch_and_or, \size, \load, \store, or a6, a4, a3
	fetch_and fetch_and_xor, \size, \load, \store, xor a6, a4, a3
	fetch_and fetch_and_nand, \size, \load, \store, nand
	compare_and_swap \size, \load, \store
	.endm

	.macro	all_selections size, load, store, shift
	fetch_and fetch_and_max, \size, \load, \store, select_signed bge, \shift
	fetch_and fetch_and_min, \size, \load, \store, select_signed blt, \shift
	.endm

	all_operations 1, l8ui, s8i
	all_operations 2, l16ui, s16i
	all_operations 4, l32i, s32i

	all_selections 1, l8ui, s8i, 24
	all_selections 2, l16ui, s16i, 16
	fetch_and fetch_and_max, 4, l32i, s32i, select bge
	fetch_and fetch_and_min, 4, l32i, s32i, select blt

	fetch_and fetch_and_umax, 1, l8ui, s8i, select_unsigned bgeu, 8
	fetch_and fetch_and_umin, 1, l8ui, s8i, select_unsigned bltu, 8
	fetch_and fetch_and_umax, 2, l16ui, s16i, select_unsigned bgeu, 16
	fetch_and fetch_and_umin, 2, l16ui, s16i, select_unsigned bltu, 16
	fetch_and fetch_and_umax, 4, l32i, s32i, select bgeu
	fetch_and fetch_and_umin, 4, l32i, s32i, select bltu
