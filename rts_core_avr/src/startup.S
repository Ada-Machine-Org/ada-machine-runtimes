/* SPDX-License-Identifier: GPL-3.0-or-later WITH GCC-exception-3.1
 *
 * Vector table and start of every AVR.
 *
 * Sizes and registers come from devices/<device>/device.inc. The sizes go on
 * to the linker script as symbols, so nothing has to name them twice.
 */
#include "registers.inc"

	.global	__flash_size, __flash_window, __ram_start, __ram_size
	.set	__flash_size, AVR_FLASH_SIZE
	.set	__flash_window, AVR_FLASH_WINDOW
	.set	__ram_start, AVR_RAM_START
	.set	__ram_size, AVR_RAM_SIZE

	/* The vectors are named as in avr-libc: a handler for number 5 is a
	 * routine __vector_5. All others go to __gnat_no_handler, or in a
	 * tasking runtime to the kernel (interrupts.inc). */
	.section .vectors,"ax",@progbits
	.global	__vectors
	.type	__vectors, @object
	.macro	vector number
	.weak	__vector_\number
#if RTS_TASKING
	.set	__vector_\number, __gnat_interrupts + 2 * (\number - 1)
#else
	.set	__vector_\number, __gnat_no_handler
#endif
#if AVR_VECTOR_SIZE == 4
	jmp	__vector_\number
#else
	rjmp	__vector_\number
#endif
	.endm

__vectors:
#if AVR_VECTOR_SIZE == 4
	jmp	_start_rom
#else
	rjmp	_start_rom
#endif
	.set	number, 1
	.rept	AVR_VECTORS - 1
	.altmacro
	vector	%number
	.noaltmacro
	.set	number, number + 1
	.endr
	.size	__vectors, . - __vectors

	.section .text._start_rom,"ax",@progbits
	.global	_start_rom
	.type	_start_rom, @function
_start_rom:
	clr	zero
	out	SREG, zero
	ldi	r28, lo8(__stack_end - 1)
#ifdef AVR_SPH
	ldi	r29, hi8(__stack_end - 1)
	out	SPH, r29
#endif
	out	SPL, r28
#ifdef __AVR_HAVE_EIJMP_EICALL__
	out	EIND, zero
#endif

	/* Why the chip started, for the application. The register is cleared,
	 * so that it does not tell about older resets too. */
	load	r24, AVR_RESET_FLAGS
#ifdef __AVR_XMEGA__
	store	AVR_RESET_FLAGS, r24
#else
	store	AVR_RESET_FLAGS, zero
#endif
	ldi	r30, lo8(__gnat_reset_flags)
	ldi	r31, hi8(__gnat_reset_flags)
	st	Z, r24

#ifdef AVR_WDT_SURVIVES
	/* After it has restarted the chip the watchdog goes on, with its
	 * shortest time: stop it before the memory is set up */
	wdr
#  ifdef AVR_CCP
	ldi	r24, AVR_CCP_KEY
	store	AVR_CCP, r24
#  else
	load	r24, AVR_WDT
	ori	r24, AVR_WDT_CHANGE | AVR_WDT_ENABLE
	store	AVR_WDT, r24
#  endif
	store	AVR_WDT, zero
#endif

	/* Initial values of .data (and constants, where the flash cannot be
	 * read like memory) */
	ldi	r26, lo8(__data_start)
	ldi	r27, hi8(__data_start)
	ldi	r20, hi8(__data_end)
#if AVR_FLASH_WINDOW
	ldi	r30, lo8(__data_load + AVR_FLASH_WINDOW)
	ldi	r31, hi8(__data_load + AVR_FLASH_WINDOW)
#else
	ldi	r30, lo8(__data_load)
	ldi	r31, hi8(__data_load)
#endif
#if AVR_FLASH_SIZE > 65536
	ldi	r24, hh8(__data_load)
	out	RAMPZ, r24
#endif
	rjmp	2f
1:
#if AVR_FLASH_WINDOW
	ld	r24, Z+
#elif AVR_FLASH_SIZE > 65536 && defined __AVR_HAVE_ELPMX__
	elpm	r24, Z+
#elif AVR_FLASH_SIZE > 65536
	elpm
	mov	r24, r0
	adiw	r30, 1
	brne	3f			/* over the end of 64 KB */
	in	r25, RAMPZ
	inc	r25
	out	RAMPZ, r25
3:
#elif defined __AVR_HAVE_LPMX__
	lpm	r24, Z+
#else
	lpm
	mov	r24, r0
	adiw	r30, 1
#endif
	st	X+, r24
2:	cpi	r26, lo8(__data_end)
	cpc	r27, r20
	brne	1b
#if AVR_FLASH_SIZE > 65536
	out	RAMPZ, zero
#endif

	ldi	r26, lo8(__bss_start)
	ldi	r27, hi8(__bss_start)
	ldi	r20, hi8(__bss_end)
	rjmp	2f
1:	st	X+, zero
2:	cpi	r26, lo8(__bss_end)
	cpc	r27, r20
	brne	1b

#ifdef AVR_USB_CONTROL
	/* The boot loader of a Leonardo starts the program without a reset and
	 * leaves the interrupts of the USB controller on. Switch it off. */
	store	AVR_USB_ENABLE, zero
	ldi	r24, AVR_USB_FROZEN	/* as after a reset */
	store	AVR_USB_CONTROL, r24
#endif

#if RTS_TASKING
	ldi	r24, AVR_SLEEP_ENABLE		/* for the idle task; mode 0 */
	store	AVR_SLEEP, r24
#endif
	/* No interrupt can come before the program asks for one. The kernel does
	 * the same, but a program without tasks has no kernel. */
	sei
	XCALL	main
	XJMP	__gnat_main_done
	.size	_start_rom, . - _start_rom

	/* Objects of both compilers ask for these two routines of libgcc */
	.global	__do_copy_data, __do_clear_bss
	.set	__do_copy_data, _start_rom
	.set	__do_clear_bss, _start_rom

#if !RTS_TASKING
	/* The main program has returned; handlers of interrupts still run. On
	 * older chips the register also says which edge of a pin interrupts, and
	 * the program may have chosen a deeper sleep. */
	.section .text.__gnat_main_done,"ax",@progbits
	.weak	__gnat_main_done
	.type	__gnat_main_done, @function
__gnat_main_done:
	load	r24, AVR_SLEEP
	ori	r24, AVR_SLEEP_ENABLE
	store	AVR_SLEEP, r24
1:	sleep
	rjmp	1b
	.size	__gnat_main_done, . - __gnat_main_done

	.section .text.__gnat_no_handler,"ax",@progbits
	.global	__gnat_no_handler
	.type	__gnat_no_handler, @function
__gnat_no_handler:
#ifdef __AVR_XMEGA__
	cli				/* it leaves interrupts enabled */
#endif
	clr	zero
	XJMP	__gnat_fault
	.size	__gnat_no_handler, . - __gnat_no_handler
#else
#include "../tasking/interrupts.inc"
#endif

	/* Resets the chip: by software or, where that is not possible, by the
	 * watchdog after its shortest time */
	.section .text.__gnat_restart,"ax",@progbits
	.global	__gnat_restart
	.type	__gnat_restart, @function
__gnat_restart:
	cli
#ifdef AVR_SOFTWARE_RESET
	ldi	r24, AVR_CCP_KEY
	ldi	r25, AVR_SOFTWARE_RESET_ENABLE
	store	AVR_CCP, r24
	store	AVR_SOFTWARE_RESET, r25
#else
	ldi	r25, AVR_WDT_ENABLE	/* after 16 ms */
	wdr
#  ifdef AVR_CCP
	ldi	r24, AVR_CCP_KEY
	store	AVR_CCP, r24
#  else
	ldi	r24, AVR_WDT_CHANGE | AVR_WDT_ENABLE
	store	AVR_WDT, r24
#  endif
	store	AVR_WDT, r25
#endif
1:	rjmp	1b
	.size	__gnat_restart, . - __gnat_restart

	.section .noinit.__gnat_reset_flags,"aw",@nobits
	.global	__gnat_reset_flags
	.type	__gnat_reset_flags, @object
__gnat_reset_flags:
	.skip	1
	.size	__gnat_reset_flags, 1
