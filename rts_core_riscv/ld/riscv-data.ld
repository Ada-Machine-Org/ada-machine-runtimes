/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Variables and heap, in region DATA; the initial values are stored in region
 * LOAD. Used inside of SECTIONS, after the stacks. The runtime crate passes
 * with --defsym
 *   __stack_size        stack of the main program
 *   __heap_reserve      least memory that must be left for the heap
 * and the script of the chip defines __ram_start and __ram_end, what the
 * program may use of region DATA, and may define __clear_heap = 1: then the
 * start-up code writes zero to the heap as well (memory with error correction).
 */
  .data : ALIGN(16)
  {
    __data_start = .;
    *(.data .data.*)
    *(.ramfunc .ramfunc.*)
    __global_pointer$ = . + 0x800;
    *(.sdata .sdata.*)
    *(.got .got.*)
    . = ALIGN(16);
    __data_end = .;
  } > DATA AT> LOAD
  __data_load = LOADADDR(.data);

  .bss (NOLOAD) : ALIGN(16)
  {
    __bss_start = .;
    *(.sbss .sbss.*)
    *(.bss .bss.* COMMON)
    . = ALIGN(16);
    __bss_end = .;
  } > DATA

  /* Not cleared at start: survives a reset */
  .noinit (NOLOAD) : ALIGN(16) { *(.noinit .noinit.*) } > DATA

  __heap_start = ALIGN(16);
  __heap_end = __ram_end;
  _end = __heap_start;
  __clear_start = __heap_start;
  __clear_end = DEFINED(__clear_heap) ? __heap_end : __heap_start;
  ASSERT(__heap_start + __heap_reserve <= __heap_end, "not enough memory: reduce the stacks, the heap reserve or the variables")

  /DISCARD/ : { *(.comment) *(.note.*) *(.riscv.attributes) }
