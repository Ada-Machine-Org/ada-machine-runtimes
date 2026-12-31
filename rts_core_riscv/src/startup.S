/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Start of every RISC-V: trap vector, stack, floating-point unit, memory,
 * clocks, main. Runs in machine mode, for RV32 and RV64.
 *
 * The chip has to supply
 *   __chip_early_init   assembler, may use no memory: stops watchdogs, turns
 *                       interrupt sources off, sends other harts to __park
 *   __gnat_clock_init   after .data and .bss are ready
 *
 * Interrupts stay masked (mstatus.MIE = 0). The tasking kernel opens them; a
 * program of the light profile has to do so itself.
 */
#if __riscv_xlen == 64
# define LREG ld
# define SREG sd
# define REGBYTES 8
#else
# define LREG lw
# define SREG sw
# define REGBYTES 4
#endif

/* Sets the words from the symbol FIRST up to LAST to zero */
.macro CLEAR first, last
	la	t0, \first
	la	t1, \last
	bgeu	t0, t1, 2f
1:	SREG	zero, 0(t0)
	addi	t0, t0, REGBYTES
	bltu	t0, t1, 1b
2:
.endm

	.section .start,"ax",@progbits
	.globl	_start
	.type	_start, @function
_start:
	csrci	mstatus, 8		/* MIE; a boot loader may have set it */
	.option push
	.option norelax
	la	gp, __global_pointer$
	.option pop

	/* Any fault from here on is reported or at least stops. Vectored mode is
	 * the only one that every chip has. */
	la	t0, __trap_table
	addi	t0, t0, 1
	csrw	mtvec, t0
	csrw	mscratch, zero		/* no fault yet */

	call	__chip_early_init
	la	sp, __stack_end

#ifdef __riscv_flen
	li	t0, 0x6000		/* mstatus.FS */
	csrs	mstatus, t0
	csrw	fcsr, zero
#endif

	/* Memory with error correction must be written before it is read, and a
	 * narrow write is a read as well: so the stacks too. */
	CLEAR	__stacks_start, __stack_end
	CLEAR	__bss_start, __bss_end
	CLEAR	__clear_start, __clear_end

	/* .data; nothing to do if it is already in place */
	la	t0, __data_start
	la	t1, __data_end
	la	t2, __data_load
	beq	t0, t2, 2f
	bgeu	t0, t1, 2f
1:	LREG	t3, 0(t2)
	SREG	t3, 0(t0)
	addi	t2, t2, REGBYTES
	addi	t0, t0, REGBYTES
	bltu	t0, t1, 1b
2:
#ifdef __riscv_zifencei
	fence.i				/* .data may hold code (.ramfunc) */
#endif

	call	__gnat_clock_init
	call	main
	call	__gnat_main_done

	.globl	__park
__park:	wfi
	j	__park
	.size	_start, . - _start

#if !RTS_TASKING
	/* The main program has returned. In a tasking runtime the environment
	 * task then waits for ever and lets the others run; see s-maidon.adb. */
	.section .text.__gnat_main_done,"ax",@progbits
	.weak	__gnat_main_done
	.type	__gnat_main_done, @function
__gnat_main_done:
	wfi
	j	__gnat_main_done
	.size	__gnat_main_done, . - __gnat_main_done
#endif
