/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * int fpu_spin (long pattern, long rounding, long turns)
 *
 * Sets f0 .. f31 to pattern .. pattern + 31 and frm to rounding, waits, and
 * returns 0 if all are still the same.
 */
	.option	arch, +d
	.text
	.globl	fpu_spin
fpu_spin:
	addi	sp, sp, -112
	.irp	n, 0,1,2,3,4,5,6,7,8,9,10,11
	fsd	fs\n, 8*\n(sp)
	.endr
	frcsr	t2
	fsrm	a1
	mv	t0, a0
	.irp	n, 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31
	fmv.d.x	f\n, t0
	addi	t0, t0, 1
	.endr
1:	addi	a2, a2, -1
	bnez	a2, 1b
	frrm	t1
	xor	t1, t1, a1
	.irp	n, 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31
	fmv.x.d	t0, f\n
	addi	t3, a0, \n
	xor	t0, t0, t3
	or	t1, t1, t0
	.endr
	fscsr	t2
	.irp	n, 0,1,2,3,4,5,6,7,8,9,10,11
	fld	fs\n, 8*\n(sp)
	.endr
	addi	sp, sp, 112
	snez	a0, t1
	ret

/* void fpu_set (long pattern, long rounding): fs0 .. fs11 and frm. The caller
 * knows nothing of it, so it must not use floating point itself.
 * int fpu_changed (long pattern, long rounding): 0 if they are the same */

	.globl	fpu_set
fpu_set:
	fsrm	a1
	.irp	n, 0,1,2,3,4,5,6,7,8,9,10,11
	addi	t0, a0, \n
	fmv.d.x	fs\n, t0
	.endr
	ret

	.globl	fpu_changed
fpu_changed:
	frrm	t1
	xor	t1, t1, a1
	.irp	n, 0,1,2,3,4,5,6,7,8,9,10,11
	fmv.x.d	t0, fs\n
	addi	t3, a0, \n
	xor	t0, t0, t3
	or	t1, t1, t0
	.endr
	fsrm	zero
	snez	a0, t1
	ret

/* void fpu_scribble (void): what a handler may do, changes frm, ft0 .. ft11
 * and fa0 .. fa7 */

	.globl	fpu_scribble
fpu_scribble:
	fsrmi	3
	li	t0, -1
	.irp	n, 0,1,2,3,4,5,6,7,10,11,12,13,14,15,16,17,28,29,30,31
	fmv.d.x	f\n, t0
	.endr
	ret
