/* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception */
#pragma once
/* libunwind writes messages only if NDEBUG is not defined */
#define stderr 0
#define fprintf(...) ((void)0)
#define fflush(f) ((void)0)
