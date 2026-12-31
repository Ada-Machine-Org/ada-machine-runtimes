/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Constants and macros for the assembler files of this directory
 *
 * PS: bits 0-3 INTLEVEL, 4 EXCM (exception mode), 5 UM (use the user vector),
 * 18 WOE (window overflow exceptions). Exception mode masks levels 1 to 3 and
 * switches the window check off.
 */
#define PS_INTLEVEL(n)	(n)
#define PS_EXCM		0x10
#define PS_UM		0x20
#define PS_WOE		0x40000
#define PS_MASKED	(PS_WOE | PS_UM | PS_INTLEVEL (3))

	/* Stores the registers of all callers in their stack frames. PS must
	 * have WOE set and EXCM clear, a1 must be the stack pointer that the
	 * callers know, and interrupts must be masked. Each "and" makes the
	 * processor save the frames whose registers it finds in a4 to a15;
	 * after five of them, and 16 steps of four registers, all 64 registers
	 * have been visited. Only a12 to a15 of this window are touched. */
	.macro	spill_all_windows
	and	a12, a12, a12
	rotw	3
	and	a12, a12, a12
	rotw	3
	and	a12, a12, a12
	rotw	3
	and	a12, a12, a12
	rotw	3
	and	a12, a12, a12
	rotw	4
	.endm

	/* Makes sp a stack pointer from which a callx8 is allowed: 16 bytes
	 * for a4 to a7, 16 below them for the caller's caller, and the link
	 * that the window overflow handler follows. top is the first address
	 * above, a multiple of 16. */
	.macro	open_frame top, scratch
	addi	\scratch, \top, -44
	s32i	\top, \scratch, 0
	addi	a1, \top, -32
	.endm
