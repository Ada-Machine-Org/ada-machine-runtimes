/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * The stacks, in region DATA. A script places them first in that region if it
 * can: an overflow then leaves the memory and faults instead of changing
 * variables. Used inside of SECTIONS.
 */
  .stacks (NOLOAD) : ALIGN(16)
  {
    __stacks_start = .;
    __interrupt_stack_start = .;
    *(.noinit.interrupt_stacks)
    . = ALIGN(16);
    __interrupt_stack_end = .;
    __stack_start = .;
    . += __stack_size;
    . = ALIGN(16);
    __stack_end = .;
  } > DATA
