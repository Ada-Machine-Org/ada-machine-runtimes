/* The neighbours of the object must keep their values. */

#pragma clang diagnostic ignored "-Watomic-alignment"   /* a call, as meant */

#define A 0x80000081u   /* negative in 8, 16 and 32 bits */
#define B 0x01230005u

#define TEST(NAME, S, U)                                                      \
  static volatile S s_##NAME[3];                                              \
  static volatile U u_##NAME[3];                                              \
  unsigned NAME(void)                                                         \
  {                                                                           \
    static const unsigned values[] = {A | 0x8000u, B, 0u, ~0u};               \
    for (unsigned i = 0; i < 16; i++) {                                       \
      U a = (U)values[i / 4], b = (U)values[i % 4];                           \
      volatile U *u = &u_##NAME[1];                                           \
      volatile S *s = &s_##NAME[1];                                           \
      u[-1] = u[1] = (U)0x5A5A5A5Au;                                          \
      s[-1] = s[1] = (S)0x5A5A5A5Au;                                          \
      CHECK(1, u, U, __atomic_exchange_n(u, b, __ATOMIC_SEQ_CST), b)          \
      CHECK(2, u, U, __atomic_fetch_add(u, b, __ATOMIC_SEQ_CST), (U)(a + b))  \
      CHECK(3, u, U, __atomic_fetch_sub(u, b, __ATOMIC_SEQ_CST), (U)(a - b))  \
      CHECK(4, u, U, __atomic_fetch_and(u, b, __ATOMIC_SEQ_CST), (U)(a & b))  \
      CHECK(5, u, U, __atomic_fetch_or(u, b, __ATOMIC_SEQ_CST), (U)(a | b))   \
      CHECK(6, u, U, __atomic_fetch_xor(u, b, __ATOMIC_SEQ_CST), (U)(a ^ b))  \
      CHECK(7, u, U, __atomic_fetch_nand(u, b, __ATOMIC_SEQ_CST),             \
            (U)~(a & b))                                                      \
      CHECK(8, u, U, __atomic_fetch_max(u, b, __ATOMIC_SEQ_CST),              \
            a > b ? a : b)                                                    \
      CHECK(9, u, U, __atomic_fetch_min(u, b, __ATOMIC_SEQ_CST),              \
            a < b ? a : b)                                                    \
      CHECK(10, s, S, __atomic_fetch_max(s, (S)b, __ATOMIC_SEQ_CST),          \
            (S)a > (S)b ? (S)a : (S)b)                                        \
      CHECK(11, s, S, __atomic_fetch_min(s, (S)b, __ATOMIC_SEQ_CST),          \
            (S)a < (S)b ? (S)a : (S)b)                                        \
      CHECK(12, u, U, __sync_val_compare_and_swap(u, a, b), b)                \
      CHECK(13, u, U, __sync_val_compare_and_swap(u, (U)(a + 1), b), a)       \
    }                                                                         \
    return 0;                                                                 \
  }

#define CHECK(N, P, T, CALL, AFTER)                                           \
  *P = (T)a;                                                                  \
  if (CALL != (T)a || *P != (T)(AFTER) || P[-1] != (T)0x5A5A5A5Au             \
      || P[1] != (T)0x5A5A5A5Au)                                              \
    return N;

TEST(test_8, signed char, unsigned char)
TEST(test_16, short, unsigned short)
TEST(test_32, int, unsigned)

#ifdef __xtensa__
#define MASK(M) __asm__ volatile("rsr %0, ps\n\textui %0, %0, 0, 4" : "=r"(M))
#define DISABLE __asm__ volatile("rsil a8, 3" : : : "a8")
#define ENABLE  __asm__ volatile("rsil a8, 0" : : : "a8")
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
