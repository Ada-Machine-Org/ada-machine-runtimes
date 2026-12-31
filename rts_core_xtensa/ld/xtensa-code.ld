/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * First part of every image for ESP32, ESP32-S3 and ESP8266: the code. The
 * script of the chip defines, before it includes this file,
 *   REGION_ALIAS IRAM     internal memory for instructions
 *   REGION_ALIAS CODE     where the rest of the program runs: flash or IRAM
 *   REGION_ALIAS RODATA   constants: flash or DATA
 *   REGION_ALIAS DATA     internal memory for data
 * then includes this file and xtensa-data.ld.
 *
 * An instruction can load a constant only from addresses below its own, at
 * most 256 KB away. So each .literal section has to stay with its .text
 * section: always name both in the same list.
 */
ENTRY(_start)
__ram_start = ORIGIN(DATA);
__ram_end = ORIGIN(DATA) + LENGTH(DATA);

SECTIONS
{
  /* The ROM loads this: vectors, start-up, interrupt entry, and what must not
   * run from flash. Put your own functions into .iram1.<name>. */
  .iram0 : ALIGN(1024)
  {
    KEEP(*(.vectors.0windows))
    KEEP(*(.vectors.1exceptions))
    KEEP(*(.vectors))
    *(.iram1 .iram1.*)
    *s-espclo.o(.literal .literal.* .text .text.*)
    . = ALIGN(16);
    __iram_end = .;
  } > IRAM

  .flash_text : ALIGN(16)
  {
    __code_start = .;
    *(.literal .literal.* .text .text.*)
    . = ALIGN(16);
    __code_end = .;
  } > CODE
}
