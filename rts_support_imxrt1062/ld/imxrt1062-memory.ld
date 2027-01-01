/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Memory of the i.MX RT1062 on a Teensy. Sizes come from the runtime crate (--defsym).
 *
 * The 512 KB of the FlexRAM are divided into ITCM (code) and DTCM (data) in
 * banks of 32 KB; boot.S tells the hardware. The first 32 bytes of the ITCM
 * stay empty, so that an access through a null pointer faults.
 */
__flash_start = 0x60000000;
MEMORY
{
  itcm  (rx)  : ORIGIN = 0x00000020, LENGTH = __itcm_size - 0x20
  dtcm  (rwx) : ORIGIN = 0x20000000, LENGTH = 512K - __itcm_size
  ocram (rwx) : ORIGIN = 0x20200000, LENGTH = 512K
  flash (rx)  : ORIGIN = 0x60000000, LENGTH = __flash_usable_size
}
REGION_ALIAS("LOAD", flash)
REGION_ALIAS("DATA", dtcm)
