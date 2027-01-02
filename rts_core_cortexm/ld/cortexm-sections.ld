/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Sections of every Cortex-M image. The script of the chip includes this
 * after it has defined
 *   REGION_ALIAS CODE   where the program runs
 *   REGION_ALIAS DATA   main memory
 *   REGION_ALIAS LOAD   where the program and the initial values of .data are
 *                       stored: the same as CODE, unless the chip copies the
 *                       program into a faster memory first
 * and the runtime crate passes with --defsym
 *   __stack_size        stack of the main program
 *   __heap_reserve      least memory that must be left for the heap
 */
ENTRY(_start_rom)

/* Optional routines of the chip. The weak references of the start-up code alone
 * would not take them out of the library. Zero means that there is none. */
EXTERN(__chip_early_init __gnat_clock_init)
PROVIDE(__chip_early_init = 0);
PROVIDE(__gnat_clock_init = 0);

__ram_start = ORIGIN(DATA);
__ram_end = ORIGIN(DATA) + LENGTH(DATA);

SECTIONS
{
  .text :
  {
    KEEP(*(.vectors))
    KEEP(*(.chip_header .chip_header.*))
    *(.text .text.*)
    *(.rodata .rodata.*)
    . = ALIGN(4);
  } > CODE AT> LOAD

  /* Unwind tables of the embedded profile */
  .ARM.extab : { *(.ARM.extab .ARM.extab.*) } > CODE AT> LOAD
  .ARM.exidx :
  {
    __exidx_start = .;
    *(.ARM.exidx .ARM.exidx.*)
    __exidx_end = .;
  } > CODE AT> LOAD

  /* The stacks come first in memory: an overflow then leaves the memory and
   * faults instead of changing variables. */
  .stacks (NOLOAD) : ALIGN(8)
  {
    *(.noinit.interrupt_stacks)
    . = ALIGN(8);
    __stack_start = .;
    . += __stack_size;
    . = ALIGN(8);
    __stack_end = .;
  } > DATA

  .data : ALIGN(8)
  {
    __data_start = .;
    *(.data .data.*)
    *(.ramfunc .ramfunc.*)
    . = ALIGN(4);
    __data_end = .;
  } > DATA AT> LOAD
  __data_load = LOADADDR(.data);

  .bss (NOLOAD) : ALIGN(8)
  {
    __bss_start = .;
    *(.bss .bss.* COMMON)
    . = ALIGN(4);
    __bss_end = .;
  } > DATA

  /* Not cleared at start: survives a reset */
  .noinit (NOLOAD) : ALIGN(8) { *(.noinit .noinit.*) } > DATA

  __heap_start = ALIGN(8);
  __heap_end = __ram_end;
  _end = __heap_start;
  ASSERT(__heap_start + __heap_reserve <= __heap_end, "not enough memory: reduce the stacks, the heap reserve or the variables")

  __image_start = ORIGIN(CODE);
  __image_end = __data_load + SIZEOF(.data);

  /DISCARD/ : { *(.eh_frame .eh_frame.*) *(.comment) }
}
