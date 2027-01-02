/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Second part of every image: data and constants; see xtensa-code.ld. The
 * runtime crate passes with --defsym
 *   __stack_size        stack of the main program
 *   __heap_reserve      least memory that must be left for the heap
 */
SECTIONS
{
  /* The stacks come first in the memory. On the ESP8266 an overflow then
   * leaves the memory and faults. On the ESP32 it does so after 8 KB, where the
   * ROM keeps variables; on the ESP32-S3 it runs into the code. */
  .stacks (NOLOAD) : ALIGN(16)
  {
    *(.noinit.interrupt_stacks)
    . = ALIGN(16);
    __stack_start = .;
    . += __stack_size;
    . = ALIGN(16);
    __stack_end = .;
  } > DATA

  /* The ROM loads .data as well */
  .data : ALIGN(16)
  {
    __data_start = .;
    *(.data .data.*)
    *s-espclo.o(.rodata .rodata.*)
    . = ALIGN(4);
    __data_end = .;
  } > DATA

  .rodata : ALIGN(16)
  {
    __rodata_start = .;
    *(.rodata .rodata.*)
    . = ALIGN(4);
  } > RODATA

  /* The tables for exceptions, if this runtime propagates them */
  INCLUDE xtensa-unwind.ld
  .rodata_end : ALIGN(16) { __rodata_end = .; } > RODATA

  .bss (NOLOAD) : ALIGN(16)
  {
    __bss_start = .;
    *(.bss .bss.* COMMON)
    . = ALIGN(4);
    __bss_end = .;
  } > DATA

  /* Not cleared at start: survives a restart of the processor */
  .noinit (NOLOAD) : ALIGN(16) { *(.noinit .noinit.*) } > DATA

  .heap_start (NOLOAD) : ALIGN(16) { __heap_start = .; } > DATA
  __heap_end = __ram_end;
  _end = __heap_start;
  ASSERT(__heap_start + __heap_reserve <= __heap_end, "not enough memory: reduce the stacks, the heap reserve or the variables")

  /DISCARD/ : { *(.comment) *(.xt.* .xtensa.info) }
}
