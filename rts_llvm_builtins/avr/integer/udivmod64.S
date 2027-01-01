/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1 */
#include "avr_macros.h"
#if !defined __AVR_TINY__
#define L_udivmod64 1
#include "lib1funcs.S"
#endif
