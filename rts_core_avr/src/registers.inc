/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Differences between the AVR architectures, for our assembler files.
 * Addresses of registers are those of the data space (device.inc).
 */
#include "device.inc"
#ifdef __clang__
#include "avr_macros.h"	/* what GCC predefines */
#endif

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

/* Registers of the processor, for "in" and "out" */
#define SREG  (AVR_SREG - __AVR_SFR_OFFSET__)
#define SPL   (AVR_SPL - __AVR_SFR_OFFSET__)
#ifdef AVR_SPH
#  define SPH   (AVR_SPH - __AVR_SFR_OFFSET__)
#endif
#ifdef AVR_EIND
#  define EIND  (AVR_EIND - __AVR_SFR_OFFSET__)
#endif
#ifdef AVR_RAMPZ
#  define RAMPZ (AVR_RAMPZ - __AVR_SFR_OFFSET__)
#endif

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
