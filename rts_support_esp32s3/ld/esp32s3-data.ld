/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * iram and dram are the same memory at two addresses, 0x6F0000 apart, so the
 * data begins where the code ends. The first 32 KB, 0x40370000, are left to
 * the instruction cache. The end belongs to the ROM: its variables from
 * 0x3FCED710, and its stack below 0x3FCEB710 while it loads the program.
 * Source: components/bootloader/subproject/main/ld/esp32s3/bootloader.ld of
 * ESP-IDF, commit 30aaf64.
 */
SECTIONS
{
  .iram_skip (NOLOAD) : { . += MAX(__iram_end, __code_end < 0x42000000 ? __code_end : 0) - 0x40378000; } > dram
}
INCLUDE xtensa-data.ld
ASSERT(__data_end <= 0x3FCE9700 && (__rodata_end <= 0x3FCE9700), "code and data are too large for the boot loader in the ROM")
