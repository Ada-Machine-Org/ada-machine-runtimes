/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * 32-bit division for ATtiny4, 5, 9, 10, 20, 40, 102, 104. The routines of
 * libgcc cannot be used there: LLVM returns these eight bytes through a hidden
 * pointer and passes the divisor on the stack, as for any other C function.
 */
#ifdef __AVR_TINY__

#include <stdint.h>

typedef struct { uint32_t quotient, remainder; } unsigned_result;
typedef struct { int32_t quotient, remainder; } signed_result;

__attribute__((noinline))
unsigned_result __udivmodsi4(uint32_t a, uint32_t b)
{
  uint32_t rest = 0;
  uint8_t bits = 32;
  do {
    rest = rest << 1 | (uint8_t)(a >> 31);
    a <<= 1;
    if (rest >= b) {
      rest -= b;
      a |= 1;
    }
  } while (--bits);
  return (unsigned_result){a, rest};
}

signed_result __divmodsi4(int32_t a, int32_t b)
{
  uint32_t ua = a < 0 ? 0u - (uint32_t)a : (uint32_t)a;
  uint32_t ub = b < 0 ? 0u - (uint32_t)b : (uint32_t)b;
  unsigned_result u = __udivmodsi4(ua, ub);
  return (signed_result){
    (int32_t)((a < 0) != (b < 0) ? 0u - u.quotient : u.quotient),
    (int32_t)(a < 0 ? 0u - u.remainder : u.remainder)};
}

#endif
