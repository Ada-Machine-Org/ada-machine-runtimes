/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * For processors without atomic instructions, compiled by GCC: it calls
 * __atomic_*, which libatomic has on larger systems. LLVM calls __sync_*. The
 * runtime of each of these processors has the routines __sync_*, and here the
 * others call them. The memory order does not matter with one core.
 *
 * GCC calls functions also for __sync_* that LLVM makes of others: those that
 * return the new value, and __sync_bool_compare_and_swap.
 *
 * 8 bytes are not supported, except where the runtime of the processor does.
 */
#include <stdbool.h>
#include <stdint.h>

/* The routines of RISC-V return a whole register */
#ifdef __riscv
typedef uint32_t sync_1, sync_2, sync_4;
#else
typedef uint8_t sync_1;
typedef uint16_t sync_2;
typedef uint32_t sync_4;
#endif
typedef uint8_t cell_1;
typedef uint16_t cell_2;
typedef uint32_t cell_4;

/* The compiler knows these names as its own, with other types. So the
 * functions have different names in C. */
#define TWO(OLD, NEW, N)                                                      \
  extern sync_##N sync_##NEW##_##N (volatile void *, sync_##N)                \
    __asm__ ("__sync_" #OLD "_" #N);                                          \
  cell_##N atomic_##NEW##_##N (volatile void *object, cell_##N value, int)    \
    __asm__ ("__atomic_" #NEW "_" #N);                                        \
  cell_##N atomic_##NEW##_##N (volatile void *object, cell_##N value,         \
                               int order)                                     \
  {                                                                           \
    (void) order;                                                             \
    return (cell_##N) sync_##NEW##_##N (object, value);                       \
  }

#define COMPARE(N)                                                            \
  extern sync_##N sync_compare_##N (volatile void *, sync_##N, sync_##N)      \
    __asm__ ("__sync_val_compare_and_swap_" #N);                              \
  bool atomic_compare_exchange_##N (volatile void *, void *, cell_##N, int,   \
                                    int)                                      \
    __asm__ ("__atomic_compare_exchange_" #N);                                \
  bool atomic_compare_exchange_##N (volatile void *object, void *expected,    \
                                    cell_##N desired, int success,            \
                                    int failure)                              \
  {                                                                           \
    cell_##N wanted = *(cell_##N *) expected;                                 \
    cell_##N before = (cell_##N) sync_compare_##N (object, wanted, desired);  \
    (void) success;                                                           \
    (void) failure;                                                           \
    if (before == wanted)                                                     \
      return true;                                                            \
    *(cell_##N *) expected = before;                                          \
    return false;                                                             \
  }

#define SIZE(N)                                                               \
  TWO (lock_test_and_set, exchange, N)                                        \
  TWO (fetch_and_add, fetch_add, N)                                           \
  TWO (fetch_and_sub, fetch_sub, N)                                           \
  TWO (fetch_and_and, fetch_and, N)                                           \
  TWO (fetch_and_or, fetch_or, N)                                             \
  TWO (fetch_and_xor, fetch_xor, N)                                           \
  TWO (fetch_and_nand, fetch_nand, N)

/* What the older names __sync_* return, made of the functions above */
#define AND_FETCH(OP, N, NEW)                                                 \
  cell_##N sync_##OP##_and_fetch_##N (volatile void *object, cell_##N value)  \
    __asm__ ("__sync_" #OP "_and_fetch_" #N);                                 \
  cell_##N sync_##OP##_and_fetch_##N (volatile void *object, cell_##N value)  \
  {                                                                           \
    cell_##N before = atomic_fetch_##OP##_##N (object, value, 0);             \
    return (cell_##N) (NEW);                                                  \
  }

#define AFTER(N)                                                              \
  AND_FETCH (add, N, before + value)                                          \
  AND_FETCH (sub, N, before - value)                                          \
  AND_FETCH (and, N, before & value)                                          \
  AND_FETCH (or, N, before | value)                                           \
  AND_FETCH (xor, N, before ^ value)                                          \
  AND_FETCH (nand, N, ~(before & value))

#define BOOL_COMPARE(N)                                                       \
  bool sync_bool_compare_##N (volatile void *, cell_##N, cell_##N)            \
    __asm__ ("__sync_bool_compare_and_swap_" #N);                             \
  bool sync_bool_compare_##N (volatile void *object, cell_##N expected,       \
                              cell_##N desired)                               \
  {                                                                           \
    return (cell_##N) sync_compare_##N (object, expected, desired)            \
           == expected;                                                       \
  }

SIZE (4)
COMPARE (1)
COMPARE (2)
BOOL_COMPARE (1)
BOOL_COMPARE (2)
#ifndef __AVR_TINY__
COMPARE (4)
BOOL_COMPARE (4)
#endif

#ifndef __AVR__
SIZE (1)
SIZE (2)
#else
TWO (lock_test_and_set, exchange, 1)
TWO (lock_test_and_set, exchange, 2)
TWO (fetch_and_nand, fetch_nand, 1)
TWO (fetch_and_nand, fetch_nand, 2)

/* The core of AVR has no others for 1 and 2 bytes: LLVM needs none */
#define LOOP(OP, N, OPERATOR)                                                 \
  cell_##N atomic_fetch_##OP##_##N (volatile void *object, cell_##N value,    \
                                    int)                                      \
    __asm__ ("__atomic_fetch_" #OP "_" #N);                                   \
  cell_##N atomic_fetch_##OP##_##N (volatile void *object, cell_##N value,    \
                                    int order)                                \
  {                                                                           \
    cell_##N before = 0, now;                                                 \
    (void) order;                                                             \
    while ((now = sync_compare_##N (object, before,                           \
                                    (cell_##N) (before OPERATOR value)))      \
           != before)                                                         \
      before = now;                                                           \
    return before;                                                            \
  }                                                                           \
  cell_##N sync_fetch_and_##OP##_##N (volatile void *object, cell_##N value)  \
    __asm__ ("__sync_fetch_and_" #OP "_" #N);                                 \
  cell_##N sync_fetch_and_##OP##_##N (volatile void *object, cell_##N value)  \
  {                                                                           \
    return atomic_fetch_##OP##_##N (object, value, 0);                        \
  }

#define LOOPS(N)                                                              \
  LOOP (add, N, +)                                                            \
  LOOP (sub, N, -)                                                            \
  LOOP (and, N, &)                                                            \
  LOOP (or, N, |)                                                             \
  LOOP (xor, N, ^)

LOOPS (1)
LOOPS (2)

/* GCC has no loads and stores of more than 1 byte that no interrupt divides */
#define LOAD_STORE(N)                                                         \
  void atomic_store_##N (volatile void *, cell_##N, int)                      \
    __asm__ ("__atomic_store_" #N);                                           \
  void atomic_store_##N (volatile void *object, cell_##N value, int order)    \
  {                                                                           \
    (void) order;                                                             \
    sync_exchange_##N (object, value);                                        \
  }                                                                           \
  cell_##N atomic_load_##N (const volatile void *, int)                       \
    __asm__ ("__atomic_load_" #N);                                            \
  cell_##N atomic_load_##N (const volatile void *object, int order)           \
  {                                                                           \
    return atomic_fetch_or_##N ((volatile void *) object, 0, order);          \
  }                                                                           \
  void sync_lock_release_##N (volatile void *)                                \
    __asm__ ("__sync_lock_release_" #N);                                      \
  void sync_lock_release_##N (volatile void *object)                          \
  {                                                                           \
    sync_exchange_##N (object, 0);                                            \
  }

LOAD_STORE (2)
LOAD_STORE (4)
#endif

AFTER (1)
AFTER (2)
AFTER (4)

bool atomic_test_and_set (volatile void *, int)
  __asm__ ("__atomic_test_and_set");
bool
atomic_test_and_set (volatile void *object, int order)
{
  (void) order;
  return (uint8_t) sync_exchange_1 (object, 1) != 0;
}
