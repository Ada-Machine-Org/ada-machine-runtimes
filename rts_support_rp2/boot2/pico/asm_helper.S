/* SPDX-License-Identifier: BSD-3-Clause
 *
 * What the second boot stages need of this file of the pico-sdk */
	.macro pico_default_asm_setup
	.syntax unified
	.cpu cortex-m0plus
	.thumb
	.endm

	.macro regular_func name
	.globl	\name
	.type	\name, %function
	.thumb_func
\name:
	.endm
