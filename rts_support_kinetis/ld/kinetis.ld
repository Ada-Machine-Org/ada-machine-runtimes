/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Teensy LC, 3.1, 3.2, 3.5, 3.6: sizes come from the runtime crate (--defsym). The
 * lower part of the RAM is on the code bus, the rest starts at 0x20000000; a
 * misaligned access must not cross that address, and the compiler makes none.
 */
MEMORY
{
  flash (rx)  : ORIGIN = 0x00000000, LENGTH = __flash_size
  sram  (rwx) : ORIGIN = __ram_origin, LENGTH = __ram_size
}
REGION_ALIAS("CODE", flash)
REGION_ALIAS("LOAD", flash)
REGION_ALIAS("DATA", sram)

SECTIONS
{
  .vectors 0 : { KEEP(*(.vectors)) } > flash

  /* The flash configuration field. The chip reads it at every reset. Byte 12
   * is FSEC: another value than 0xDE could lock the chip for good. The script
   * writes the field itself, so that no program can lose or change it. */
  .flashconfig 0x400 :
  {
    __flash_config = .;
    LONG(0xFFFFFFFF)            /* key of the back door: none */
    LONG(0xFFFFFFFF)
    LONG(0xFFFFFFFF)            /* FPROT: nothing is protected */
    LONG(0xFFFF00DE | __flash_option << 8)
  } > flash
  __flash_config_size = SIZEOF(.flashconfig);
}

ASSERT(__flash_config == 0x400 && __flash_config_size == 16, "the flash configuration field must be the 16 bytes at 0x400")
ASSERT(__flash_option == 0xF9, "wrong FOPT")
ASSERT(ADDR(.vectors) == 0 && SIZEOF(.vectors) >= 64 && SIZEOF(.vectors) <= 0x400, "the vector table must be at 0")
ASSERT(ADDR(.text) >= 0x410, "code in the flash configuration field")

INCLUDE cortexm-sections.ld
