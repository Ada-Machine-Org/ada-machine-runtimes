/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Differences between the AVR architectures, for our assembler files.
 * Addresses of registers are those of the data space (device.inc).
 */
#include "avr_macros.h"

#ifdef __AVR_HAVE_JMP_CALL__
#  define XCALL call
#  define XJMP  jmp
#else
#  define XCALL rcall
#  define XJMP  rjmp
#endif

/* The register that the compiler expects to be zero */
#ifdef __AVR_TINY__
#  define zero r17
#else
#  define zero r1
#endif

#define SREG 0x3f	/* I/O addresses, the same everywhere */
#define SPH  0x3e
#define SPL  0x3d
#define EIND 0x3c
#define RAMPZ 0x3b

	/* The short instructions where they reach the register */
	.macro	load register, address
	.if	\address >= __AVR_SFR_OFFSET__ && \address < __AVR_SFR_OFFSET__ + 0x40
	in	\register, \address - __AVR_SFR_OFFSET__
	.else
	lds	\register, \address
	.endif
	.endm

	.macro	store address, register
	.if	\address >= __AVR_SFR_OFFSET__ && \address < __AVR_SFR_OFFSET__ + 0x40
	out	\address - __AVR_SFR_OFFSET__, \register
	.else
	sts	\address, \register
	.endif
	.endm
