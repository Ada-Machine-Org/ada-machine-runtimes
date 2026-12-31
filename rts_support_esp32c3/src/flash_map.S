/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * ESP32-C3: processor clock, then the program in flash becomes visible.
 *
 * The boot ROM loads only the segments for RAM. The rest of the image lies in
 * flash without a header, and its place follows from its address: page n of
 * the windows 0x42000000 (code) and 0x3C000000 (constants) is page n of the
 * flash, 64 KB each. The linker script gives the pages in use:
 *   __flash_first_page, __flash_pages    0 pages: all of the program is in RAM
 *
 * Both windows share one table of 128 entries (EXTMEM, 0x600C5000).
 */
	.section .vectors.clock,"ax",@progbits
	.globl	__gnat_clock_init
	.type	__gnat_clock_init, @function
__gnat_clock_init:
	addi	sp, sp, -16
	sw	ra, 12(sp)
	sw	s0, 8(sp)
	call	__gnat_set_cpu_clock

	lui	t0, %hi(__flash_pages)
	addi	t0, t0, %lo(__flash_pages)
	beqz	t0, 2f

	call	Cache_Disable_ICache		/* returns the state of autoload */
	mv	s0, a0
	call	Cache_MMU_Init			/* all entries invalid */

	lui	t2, %hi(__flash_first_page)
	addi	t2, t2, %lo(__flash_first_page)
	lui	t3, %hi(__flash_pages)
	addi	t3, t3, %lo(__flash_pages)
	li	t0, 0x600C5000
	slli	t1, t2, 2
	add	t0, t0, t1
1:	sw	t2, 0(t0)
	addi	t0, t0, 4
	addi	t2, t2, 1
	addi	t3, t3, -1
	bnez	t3, 1b

	li	t0, 0x600C4000			/* EXTMEM_ICACHE_CTRL1: */
	lw	t1, 4(t0)
	andi	t1, t1, -4			/* both windows open */
	sw	t1, 4(t0)
	call	Cache_Invalidate_ICache_All
	mv	a0, s0
	call	Cache_Enable_ICache

2:	lw	ra, 12(sp)
	lw	s0, 8(sp)
	addi	sp, sp, 16
	ret
	.size	__gnat_clock_init, . - __gnat_clock_init
