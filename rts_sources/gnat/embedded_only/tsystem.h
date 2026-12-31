/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1 */
/* What raise-gcc.c expects of GCC's header of this name */
#include <stdlib.h>
#include <string.h>

#define ATTRIBUTE_UNUSED __attribute__ ((unused))
#define HAVE_GETIPINFO 1
