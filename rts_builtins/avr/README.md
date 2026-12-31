# Support routines for AVR

LLVM calls the routines of libgcc and avr-libc on AVR, with their own calling conventions: `__udivmodqi4`, for example, returns the quotient in r24 and the remainder in r25. The generic C routines of compiler-rt would link and return wrong values. So:

- `integer/lib1funcs.S` is libgcc's file for multiplication and division (GCC 16.1). The other files of that directory include it, each for one routine.
- `integer/tiny_divmodsi4.c` divides 32 bits on the processors with 16 registers (ATtiny4 to 40, 102, 104), where LLVM expects an ordinary C function.
- `__mulsi3` does not exist for those processors: LLVM 21 passes half of its second operand in registers and half on the stack when an Ada program checks a 16-bit multiplication for overflow. Such a program is not linked; `pragma Suppress (Overflow_Check)` or `-gnatp` avoids the call.
- `fplib/` is the arithmetic for `Float` of avr-libc 2.3.2, `string/` its `memcpy` and relatives. On the processors with 16 registers there is no floating point.
- `Long_Long_Float` has 64 bits; its routines are those of `../compiler-rt`, compiled with `-mdouble=64`.
- `include/avr_macros.h` defines what GCC predefines and clang does not. Without these macros the files are assembled without a message into wrong code.

Changes for LLVM's assembler, which does not accept a minus sign after `lo8(`: `lo8(-N)` is written `lo8(0-N)`, `(-N) & 0xFF` or as a plain number. A second label for `__muldi3_6` and the fixed-point part are left out.

`exp.S` does not read the high byte of the stack pointer on chips that have none.

A file for processors that do not need it becomes an empty object.

`LICENSE.avr-libc` is the licence of `fplib/`, `string/` and `include/` without `avr_macros.h`; the files name their authors.
