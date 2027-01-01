/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1 */
#include "avr_macros.h"

/* Not on ATtiny4 to 40, 102 and 104: if the Ada compiler checks a 16-bit
 * multiplication for overflow, LLVM 21 calls this routine with half of the
 * second operand in registers and half on the stack. The result would be wrong.
 * It is better that such a program cannot be linked. */
#ifndef __AVR_TINY__
#define L_mulsi3 1
#include "lib1funcs.S"
#endif
