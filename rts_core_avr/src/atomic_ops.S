/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Variables with the aspect Atomic, and locks. LLVM uses plain instructions
 * for objects of 1 and 2 bytes, and these routines to exchange or compare them
 * and for all objects of 4 bytes. GCC calls __atomic_*, which are made of these
 * (rts_sources/gcc_atomics).
 *
 *   T __sync_lock_test_and_set_N     (T *object, T value)
 *   T __sync_val_compare_and_swap_N  (T *object, T expected, T value)
 *
 *   T __sync_fetch_and_OP_N          (T *object, T value)
 *
 * All return what the object held before. OP is nand for 1 and 2 bytes, where
 * LLVM has instructions for the others, and add, sub, and, or, xor and nand for
 * 4. No interrupt comes between; an AVR
 * has only one processor. There is nothing for 8 bytes, and no comparison of 4
 * bytes for processors with 16 registers.
 */
#include "registers.inc"

#ifdef __AVR_TINY__
#  define saved r16
#else
#  define saved r0
#endif

	.macro	begin name
	.section .text.\name,"ax",@progbits
	.global	\name
	.type	\name, @function
\name:
	mov	r30, r24
	mov	r31, r25
	in	saved, SREG
	cli
	.endm

	.macro	end name
	.size	\name, . - \name
	.endm

	begin	__sync_lock_test_and_set_1
	ld	r24, Z
	st	Z, r22
	out	SREG, saved
	ret
	end	__sync_lock_test_and_set_1

	begin	__sync_lock_test_and_set_2
	ld	r24, Z+
	ld	r25, Z
	st	Z, r23
	st	-Z, r22
	out	SREG, saved
	ret
	end	__sync_lock_test_and_set_2

	begin	__sync_lock_test_and_set_4
	ld	r26, Z
	st	Z+, r20
	ld	r27, Z
	st	Z+, r21
	ld	r24, Z
	st	Z+, r22
	ld	r25, Z
	st	Z, r23
	out	SREG, saved
	mov	r22, r26
	mov	r23, r27
	ret
	end	__sync_lock_test_and_set_4

	begin	__sync_val_compare_and_swap_1
	ld	r24, Z
	cp	r24, r22
	brne	1f
	st	Z, r20
1:	out	SREG, saved
	ret
	end	__sync_val_compare_and_swap_1

	begin	__sync_val_compare_and_swap_2
	ld	r24, Z+
	ld	r25, Z
	cp	r24, r22
	cpc	r25, r23
	brne	1f
	st	Z, r21
	st	-Z, r20
1:	out	SREG, saved
	ret
	end	__sync_val_compare_and_swap_2

#ifndef __AVR_TINY__
	begin	__sync_val_compare_and_swap_4
	ld	r26, Z
	ldd	r27, Z+1
	ldd	r24, Z+2
	ldd	r25, Z+3
	cp	r26, r20
	cpc	r27, r21
	cpc	r24, r22
	cpc	r25, r23
	brne	1f
	st	Z, r16
	std	Z+1, r17
	std	Z+2, r18
	std	Z+3, r19
1:	out	SREG, saved
	mov	r22, r26
	mov	r23, r27
	ret
	end	__sync_val_compare_and_swap_4
#endif

	begin	__sync_fetch_and_nand_1
	ld	r24, Z
	and	r22, r24
	com	r22
	st	Z, r22
	out	SREG, saved
	ret
	end	__sync_fetch_and_nand_1

	begin	__sync_fetch_and_nand_2
	ld	r24, Z+
	ld	r25, Z
	and	r22, r24
	and	r23, r25
	com	r22
	com	r23
	st	Z, r23
	st	-Z, r22
	out	SREG, saved
	ret
	end	__sync_fetch_and_nand_2

/* What is there goes to r27:r26 and r25:r24, the result to r23 to r20. The
   operations are the first for the lowest byte and the one for the others. */
	.macro	fetch_4 name, first, others, before=0, after=0
	begin	\name
	ld	r26, Z+
	ld	r27, Z+
	ld	r24, Z+
	ld	r25, Z
	.if	\before
	com	r20			/* old - value = old + not value + 1 */
	com	r21
	com	r22
	com	r23
	sec
	.endif
	\first	r20, r26
	\others	r21, r27
	\others	r22, r24
	\others	r23, r25
	.if	\after
	com	r20
	com	r21
	com	r22
	com	r23
	.endif
	st	Z, r23
	st	-Z, r22
	st	-Z, r21
	st	-Z, r20
	out	SREG, saved
	mov	r22, r26
	mov	r23, r27
	ret
	end	\name
	.endm

	fetch_4	__sync_fetch_and_add_4, add, adc
	fetch_4	__sync_fetch_and_sub_4, adc, adc, before=1
	fetch_4	__sync_fetch_and_and_4, and, and
	fetch_4	__sync_fetch_and_or_4, or, or
	fetch_4	__sync_fetch_and_xor_4, eor, eor
	fetch_4	__sync_fetch_and_nand_4, and, and, after=1
