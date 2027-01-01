/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Every ATmega and ATtiny. From startup.S (device.inc of the device):
 *   __flash_size, __ram_start, __ram_size
 *   __flash_window      where the flash appears in data space, or 0
 * and from the runtime, with --defsym:
 *   __stack_size        least stack of the main program; 0 = a quarter of the
 *                       memory
 *   __heap_reserve      least memory that must be left for the heap
 *
 * Addresses from 0x800000 on are those of the data space. Constants stay in
 * the flash if it can be read there; otherwise they are part of .data.
 * SUBALIGN: an AVR needs no alignment, but LLVM asks for 16 for long strings.
 */
ENTRY(__vectors)

MEMORY
{
  flash     (rx) : ORIGIN = 0, LENGTH = __flash_size
  data      (rw) : ORIGIN = 0x800000, LENGTH = 0x10000
  constants (r)  : ORIGIN = 0x800000, LENGTH = 0x10000
}

SECTIONS
{
  .text :
  {
    KEEP(*(.vectors))
    /* Tables for LPM, which reaches the first 64 KB; then ELPM */
    *(.progmem .progmem.*)
    . = ALIGN(2);
    /* Jumps to code above 128 KB, for pointers of 16 bits (from GNU ld) */
    *(.trampolines)
    *(.lowtext .lowtext.*)
    *(.text .text.*)
    *(.progmemx .progmemx.*)
    . = ALIGN(2);
    /* Tables of avr-gcc for "case" */
    *(.jumptables .jumptables.*)
    __text_end = .;
  } > flash

  /* .data is the first in memory: avr-gcc puts it there with a switch of its
   * own (-Tdata), whatever this script says. */
  .data (0x800000 + __ram_start) : AT(__flash_window != 0 ? __text_end + SIZEOF(.rodata) : __text_end) SUBALIGN(1)
  {
    *(.data .data.*)
  } > data

  .rodata (__flash_window != 0 ? 0x800000 + __flash_window + __text_end : ADDR(.data) + SIZEOF(.data)) : AT(__flash_window != 0 ? __text_end : __text_end + SIZEOF(.data)) SUBALIGN(1)
  {
    __rodata_start = .;
    *(.rodata .rodata.*)
    __rodata_end = .;
  } > constants

  /* What the start-up code copies from the flash to the memory */
  __data_start = ADDR(.data);
  __data_load = LOADADDR(.data);
  __data_end = ADDR(.data) + SIZEOF(.data) + (__flash_window != 0 ? 0 : SIZEOF(.rodata));

  /* Their own load addresses: GNU ld would give them some in the flash, where
   * a simulator then clears the bytes. */
  .bss __data_end (NOLOAD) : AT(ADDR(.bss)) SUBALIGN(1)
  {
    __bss_start = .;
    *(.bss .bss.* COMMON)
    __bss_end = .;
  } > data

  /* Not cleared at start: survives a reset */
  .noinit (NOLOAD) : AT(ADDR(.noinit)) { *(.noinit .noinit.*) } > data

  /* The stack of the main program begins at the end of the memory and may use
   * what the heap leaves. An overflow is not detected: below the memory are
   * the registers of the chip, so it would not be safer at the other end. */
  __heap_start = .;
  __ram_end = 0x800000 + __ram_start + __ram_size;
  __stack_end = __ram_end;
  __stack_start = __stack_end - (__stack_size != 0 ? __stack_size : __ram_size / 4);
  __heap_end = __stack_start;
  _end = __heap_start;
  ASSERT(__heap_start + __heap_reserve <= __heap_end, "not enough memory: reduce the stacks, the heap reserve or the variables")
  __image_start = 0;
  __image_end = __text_end + SIZEOF(.data) + SIZEOF(.rodata);
  ASSERT(__image_end <= __flash_size, "the program is larger than the flash")
  ASSERT(__flash_window == 0 || __image_end <= 0x10000 - __flash_window, "the program is larger than the part of the flash that can be read as data")

  /DISCARD/ : { *(.eh_frame .eh_frame.*) *(.comment) *(.note.GNU-stack) }
}
