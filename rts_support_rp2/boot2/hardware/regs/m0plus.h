/* SPDX-License-Identifier: BSD-3-Clause
 *
 * What the second boot stages need of this header of the pico-sdk */
#include "cortex_m0plus_registers.h"

#define M0PLUS_VTOR_OFFSET (SCB_VTOR - PPB_BASE)
