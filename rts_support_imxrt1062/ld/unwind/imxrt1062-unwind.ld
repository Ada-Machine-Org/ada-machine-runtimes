/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * For the profile that propagates exceptions. An entry of the table cannot
 * reach from the flash to a routine in the ITCM (.itcm, .ramfunc), so these
 * have none: an exception must not leave them.
 */
  /DISCARD/ : { *(.ARM.exidx.itcm* .ARM.exidx.ramfunc* .ARM.exidx.boot*
                  .ARM.extab.itcm* .ARM.extab.ramfunc* .ARM.extab.boot*) }
