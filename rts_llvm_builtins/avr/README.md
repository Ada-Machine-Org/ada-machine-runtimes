# Support routines for AVR

On AVR, LLVM calls the routines of libgcc and avr-libc. These routines have their own calling conventions. For example, `__udivmodqi4` returns the quotient in r24 and the remainder in r25. The generic C routines of compiler-rt would link, but they would return wrong values. So this directory has:

- `integer/lib1funcs.S`: the file of libgcc for multiplication and division (GCC 16.1). The other `.S` files of that directory include it, each for one routine.
- `integer/tiny_divmodsi4.c`: division of 32 bits for the processors with 16 registers (ATtiny4 to 40, 102, 104). There LLVM expects an ordinary C function.
- `fplib/`: the arithmetic for `Float` from avr-libc 2.3.2. There is no floating point on the processors with 16 registers.
- `string/`: `memcpy` and similar routines from avr-libc 2.3.2.
- `include/avr_macros.h`: macros that GCC defines and clang does not. Without them, the assembler gives no message but makes wrong code.

`Long_Long_Float` has 64 bits. Its routines are those of `../compiler-rt`, compiled with `-mdouble=64`.

## Limit: overflow checks on processors with 16 registers

LLVM 21 calls `__mulsi3` when an Ada program checks a 16-bit multiplication for overflow. On these processors, it passes half of the second operand in registers and half on the stack. So we leave `__mulsi3` out for them, and such a program does not link. To avoid the call, use `pragma Suppress (Overflow_Check)` or `-gnatp`.

## Changes to the files

- The assembler of LLVM does not accept a minus sign after `lo8(`. So `lo8(-N)` is written as `lo8(0-N)`, as `(-N) & 0xFF` or as a plain number.
- A second label for `__muldi3_6` and the fixed-point part are left out.
- `exp.S` does not read the high byte of the stack pointer on chips that have none.

If a processor does not need a file, the file becomes an empty object.

`LICENSE.avr-libc` is the licence of `fplib/`, `string/` and `include/`, but not of `avr_macros.h`. The files name their authors.
