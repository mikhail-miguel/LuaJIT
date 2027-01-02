/*
** AEABI soft-float double comparison helpers for ARM EABI targets whose C
** runtime omits __aeabi_cdcmple/__aeabi_cdcmpeq (e.g. compiler-rt in Zig).
** The LuaJIT ARM VM calls them and branches on the APSR they leave behind
** (no msr after the bl), and it expects r0-r3 preserved.
** Dispatch: if the link provides the real helper (weak GOT entry != 0),
** tail-jump to it (flags and r0-r3 are left untouched by the jump).
** Otherwise compute NZCV from __aeabi_dcmpun/eq/lt and install it with msr.
** Copyright (C) 2005-2026 Mike Pall. See Copyright Notice in luajit.h
*/

#if defined(__arm__) && defined(__ARM_EABI__) && defined(__SOFTFP__)

	.text
	.p2align	2
	.syntax	unified
	.arm

	.weak	__aeabi_cdcmple
	.weak	__aeabi_cdcmpeq

/* lj_aeabi_cdcmple(a, b): APSR N=0 Z=(a==b) C=!(a<b) V=unordered. */
	.globl	lj_aeabi_cdcmple
	.hidden	lj_aeabi_cdcmple
	.type	lj_aeabi_cdcmple, %function
lj_aeabi_cdcmple:
	ldr	r12, .Lgot_cdcmple
.Lpc_cdcmple:
	add	r12, pc, r12
	ldr	r12, [r12]
	cmp	r12, #0
	bxne	r12
	push	{r0-r3, r4, lr}
	ldm	sp, {r0-r3}
	bl	__aeabi_dcmpun
	cmp	r0, #0
	movne	r4, #0x30000000		/* C=1 V=1: unordered */
	bne	.Lset_cdcmple
	ldm	sp, {r0-r3}
	bl	__aeabi_dcmpeq
	cmp	r0, #0
	movne	r4, #0x60000000		/* Z=1 C=1: a == b */
	bne	.Lset_cdcmple
	ldm	sp, {r0-r3}
	bl	__aeabi_dcmplt
	cmp	r0, #0
	moveq	r4, #0x20000000		/* C=1: a > b */
	movne	r4, #0			/* a < b */

.Lset_cdcmple:	ldm	sp, {r0-r3}
	msr	cpsr_f, r4
	add	sp, sp, #16
	pop	{r4, lr}
	bx	lr
	.align	2
.Lgot_cdcmple:
	.word	__aeabi_cdcmple(GOT_PREL) + (.Lgot_cdcmple - .Lpc_cdcmple - 8)
	.size	lj_aeabi_cdcmple, .-lj_aeabi_cdcmple

/* lj_aeabi_cdcmpeq(a, b): APSR Z=(a==b) N=0 C=0; unordered sets V. */
	.globl	lj_aeabi_cdcmpeq
	.hidden	lj_aeabi_cdcmpeq
	.type	lj_aeabi_cdcmpeq, %function
lj_aeabi_cdcmpeq:
	ldr	r12, .Lgot_cdcmpeq
.Lpc_cdcmpeq:
	add	r12, pc, r12
	ldr	r12, [r12]
	cmp	r12, #0
	bxne	r12
	push	{r0-r3, r4, lr}
	ldm	sp, {r0-r3}
	bl	__aeabi_dcmpun
	cmp	r0, #0
	movne	r4, #0x10000000		/* V=1: unordered */
	bne	.Lset_cdcmpeq
	ldm	sp, {r0-r3}
	bl	__aeabi_dcmpeq
	cmp	r0, #0
	moveq	r4, #0
	movne	r4, #0x40000000		/* Z=1: a == b */

.Lset_cdcmpeq:	ldm	sp, {r0-r3}
	msr	cpsr_f, r4
	add	sp, sp, #16
	pop	{r4, lr}
	bx	lr
	.align	2
.Lgot_cdcmpeq:
	.word	__aeabi_cdcmpeq(GOT_PREL) + (.Lgot_cdcmpeq - .Lpc_cdcmpeq - 8)
	.size	lj_aeabi_cdcmpeq, .-lj_aeabi_cdcmpeq

#endif
