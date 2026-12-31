/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * The exception vectors of the ESP8266 (LX106). Offsets: XCHAL_*_VECOFS of
 * core-lx106/core-isa.h in QEMU, which is Tensilica's description of the core.
 */
	.section .vectors,"ax",@progbits
	.balign	256
	.globl	__vectors
__vectors:
	.org	0x10
	wsr	a0, excsave2
	j	__gnat_fault_2			/* debug: "break" */
	.org	0x20
	wsr	a0, excsave3
	j	__gnat_fault_3			/* NMI */
	.org	0x30
	wsr	a0, excsave1
	j	__gnat_fault_8			/* kernel: PS.UM was 0 */
	.org	0x50
	wsr	a0, excsave1
	j	__gnat_user_exception
	.org	0x70
	wsr	a0, excsave1
	j	__gnat_fault_10			/* exception in an exception */
	.balign	128
