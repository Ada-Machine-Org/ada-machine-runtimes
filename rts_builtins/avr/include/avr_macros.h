/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * What GCC predefines for AVR and clang does not. Without it the files of
 * libgcc and avr-libc assemble as well, but into wrong code. device.inc comes
 * from the directory of the device (rts_support_avr/devices).
 */
#ifndef AVR_MACROS_H
#define AVR_MACROS_H

#include "device.inc"

#if defined __AVR_TINY__
#  define __AVR_SFR_OFFSET__            0x0
#  define __AVR_PM_BASE_ADDRESS__       AVR_FLASH_WINDOW
#  define __AVR_TINY_PM_BASE_ADDRESS__  AVR_FLASH_WINDOW
#elif __AVR_ARCH__ > 100
#  define __AVR_SFR_OFFSET__            0x0
#  define __AVR_PM_BASE_ADDRESS__       AVR_FLASH_WINDOW
#  define __AVR_XMEGA__                 1
#else
#  define __AVR_SFR_OFFSET__            0x20
#endif

#if AVR_HAS_SPH
#  define __AVR_HAVE_SPH__              1
#  define __AVR_HAVE_16BIT_SP__         1
#else
#  define __AVR_SP8__                   1
#endif

#ifndef __AVR_TINY__
#  define __AVR_HAVE_ADIW__             1
#endif

#ifdef __AVR_HAVE_MUL__
#  define __AVR_ENHANCED__              1
#endif

#ifdef __AVR_HAVE_JMP_CALL__
#  define __AVR_MEGA__                  1
#endif

/* Skipping an instruction of two words fails on some chips */
#if __AVR_ARCH__ == 2 || __AVR_ARCH__ == 31
#  define __AVR_ERRATA_SKIP__           1
#endif
#if __AVR_ARCH__ == 31
#  define __AVR_ERRATA_SKIP_JMP_CALL__  1
#endif

/* All the program memory cannot be reached with 16 bits */
#if __AVR_ARCH__ == 31 || __AVR_ARCH__ == 51 || __AVR_ARCH__ == 6
#  define __AVR_HAVE_RAMPZ__            1
#  define RAMPZ_IO_ADDR                 0x3b
#endif

/* Directives of the GNU assembler for its old debug format */
#ifdef __ASSEMBLER__
.macro .func name
.endm
.macro .endfunc
.endm
#endif

#endif
