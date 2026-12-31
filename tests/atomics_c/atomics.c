/* The neighbours of the object must keep their values. */

#ifdef __clang__
#pragma clang diagnostic ignored "-Watomic-alignment"   /* a call, as meant */
#endif

#include <stdint.h>

#define A 0x80000081ul   /* negative in 8 and 32 bits, below also in 16 */
#define B 0x01230005ul

#define TEST(NAME, S, U)                                                      \
  static volatile S s_##NAME[3];                                              \
  static volatile U u_##NAME[3];                                              \
  unsigned NAME(void)                                                         \
  {                                                                           \
    static const uint32_t values[] = {A | 0x8000u, B, 0u, ~0ul};              \
    for (unsigned i = 0; i < 16; i++) {                                       \
      U a = (U)values[i / 4], b = (U)values[i % 4];                           \
      volatile U *u = &u_##NAME[1];                                           \
      volatile S *s = &s_##NAME[1];                                           \
      u[-1] = u[1] = (U)0x5A5A5A5Aul;                                          \
      s[-1] = s[1] = (S)0x5A5A5A5Aul;                                          \
      CHECK(1, u, U, __atomic_exchange_n(u, b, __ATOMIC_SEQ_CST), b)          \
      CHECK(2, u, U, __atomic_fetch_add(u, b, __ATOMIC_SEQ_CST), (U)(a + b))  \
      CHECK(3, u, U, __atomic_fetch_sub(u, b, __ATOMIC_SEQ_CST), (U)(a - b))  \
      CHECK(4, u, U, __atomic_fetch_and(u, b, __ATOMIC_SEQ_CST), (U)(a & b))  \
      CHECK(5, u, U, __atomic_fetch_or(u, b, __ATOMIC_SEQ_CST), (U)(a | b))   \
      CHECK(6, u, U, __atomic_fetch_xor(u, b, __ATOMIC_SEQ_CST), (U)(a ^ b))  \
      CHECK(7, u, U, __atomic_fetch_nand(u, b, __ATOMIC_SEQ_CST),             \
            (U)~(a & b))                                                      \
      MIN_MAX(U, S)                                                           \
      CHECK(12, u, U, __sync_val_compare_and_swap(u, a, b), b)                \
      CHECK(13, u, U, __sync_val_compare_and_swap(u, (U)(a + 1), b), a)       \
      CHECK(14, s, S, __sync_val_compare_and_swap(s, (S)a, (S)b), b)          \
      CHECK(15, u, U, __sync_lock_test_and_set(u, b), b)                      \
      CHECK(16, u, U, __sync_fetch_and_add(u, b), (U)(a + b))                 \
      CHECK(17, u, U, __sync_fetch_and_sub(u, b), (U)(a - b))                 \
      CHECK(18, u, U, __sync_fetch_and_and(u, b), (U)(a & b))                 \
      CHECK(19, u, U, __sync_fetch_and_or(u, b), (U)(a | b))                  \
      CHECK(20, u, U, __sync_fetch_and_xor(u, b), (U)(a ^ b))                 \
      CHECK(21, u, U, __sync_fetch_and_nand(u, b), (U)~(a & b))               \
      CHECK(22, s, S, __sync_fetch_and_add(s, (S)b), (S)(U)(a + b))           \
      AFTER(23, u, U, __sync_add_and_fetch(u, b), (U)(a + b))                 \
      AFTER(24, u, U, __sync_sub_and_fetch(u, b), (U)(a - b))                 \
      AFTER(25, u, U, __sync_and_and_fetch(u, b), (U)(a & b))                 \
      AFTER(26, u, U, __sync_or_and_fetch(u, b), (U)(a | b))                  \
      AFTER(27, u, U, __sync_xor_and_fetch(u, b), (U)(a ^ b))                 \
      AFTER(28, u, U, __sync_nand_and_fetch(u, b), (U)~(a & b))               \
      AFTER(29, s, S, __sync_add_and_fetch(s, (S)b), (S)(U)(a + b))           \
      CHECK(30, u, U, (__sync_bool_compare_and_swap(u, a, b) ? a : (U)~a), b) \
      CHECK(31, u, U,                                                         \
            (__sync_bool_compare_and_swap(u, (U)(a + 1), b) ? (U)~a : a), a)  \
      CHECK(32, u, U, (__sync_lock_release(u), a), 0)                         \
      CHECK(33, u, U, __atomic_load_n(u, __ATOMIC_SEQ_CST), a)                \
      CHECK(34, u, U, (__atomic_store_n(u, b, __ATOMIC_SEQ_CST), a), b)       \
    }                                                                         \
    return 0;                                                                 \
  }

/* GCC 16 has no functions for them, and AVR and RISC-V no routines */
#if __has_builtin(__atomic_fetch_max) && !defined(__AVR__) && !defined(__riscv)
#define MIN_MAX(U, S)                                                         \
      CHECK(8, u, U, __atomic_fetch_max(u, b, __ATOMIC_SEQ_CST),              \
            a > b ? a : b)                                                    \
      CHECK(9, u, U, __atomic_fetch_min(u, b, __ATOMIC_SEQ_CST),              \
            a < b ? a : b)                                                    \
      CHECK(10, s, S, __atomic_fetch_max(s, (S)b, __ATOMIC_SEQ_CST),          \
            (S)a > (S)b ? (S)a : (S)b)                                        \
      CHECK(11, s, S, __atomic_fetch_min(s, (S)b, __ATOMIC_SEQ_CST),          \
            (S)a < (S)b ? (S)a : (S)b)
#else
#define MIN_MAX(U, S)
#endif

/* CALL returns what was there before */
#define CHECK(N, P, T, CALL, NEW) RESULT(N, P, T, CALL, (T)a, NEW)

/* CALL returns what is there now */
#define AFTER(N, P, T, CALL, NEW) RESULT(N, P, T, CALL, (T)(NEW), NEW)

#define RESULT(N, P, T, CALL, RETURNED, NEW)                                  \
  *P = (T)a;                                                                  \
  if (CALL != RETURNED || *P != (T)(NEW) || P[-1] != (T)0x5A5A5A5Aul          \
      || P[1] != (T)0x5A5A5A5Aul)                                             \
    return N;

TEST(test_8, int8_t, uint8_t)
TEST(test_16, int16_t, uint16_t)
TEST(test_32, int32_t, uint32_t)

#ifdef __xtensa__
#define MASK(M) __asm__ volatile("rsr %0, ps\n\textui %0, %0, 0, 4" : "=r"(M))
#define DISABLE __asm__ volatile("rsil a8, 3" : : : "a8")
#define ENABLE  __asm__ volatile("rsil a8, 0" : : : "a8")
#elif defined(__riscv)
#define MASK(M) __asm__ volatile("csrr %0, mstatus" : "=r"(M)); M = ~M & 8
#define DISABLE __asm__ volatile("csrci mstatus, 8")
#define ENABLE  __asm__ volatile("csrsi mstatus, 8")
#elif defined(__AVR__)
#define MASK(M) __asm__ volatile("in %0, 0x3f" : "=r"(M)); M = ~M & 0x80
#define DISABLE __asm__ volatile("cli")
#define ENABLE  __asm__ volatile("sei")
#else
#define MASK(M) __asm__ volatile("mrs %0, PRIMASK" : "=r"(M))
#define DISABLE __asm__ volatile("cpsid i")
#define ENABLE  __asm__ volatile("cpsie i")
#endif

static unsigned mask(void)
{
  unsigned m;
  MASK(m);
  return m;
}

unsigned test_mask(void)
{
  static volatile unsigned x;
  unsigned before = mask();
  __atomic_fetch_add(&x, 1, __ATOMIC_SEQ_CST);
  unsigned after = mask();
  DISABLE;
  __atomic_fetch_add(&x, 1, __ATOMIC_SEQ_CST);
  __sync_val_compare_and_swap(&x, 2, 7);
  unsigned masked = mask();
  if (!before)
    ENABLE;
  return before != after || !masked || x != 7;
}
