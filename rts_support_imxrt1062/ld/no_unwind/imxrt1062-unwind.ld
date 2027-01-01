/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Nothing is unwound in these profiles, and an entry of the table cannot reach
 * from the flash to a routine in the ITCM.
 */
  /DISCARD/ : { *(.ARM.exidx .ARM.exidx.* .ARM.extab .ARM.extab.*) }
