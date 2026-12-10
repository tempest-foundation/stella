.global _start
.weak main
.weak __stellalib_c_init_env
.text
_start:
	ldr x0, [sp]
	add x1, sp, #8
	add x3, x0, #1
	add x2, x1, x3, lsl #3

	// find auxv after envp NULL terminator
	mov x4, x2
.Lfind_auxv:
	ldr x5, [x4], #8
	cbnz x5, .Lfind_auxv

	// parse auxv for AT_PHDR (3), AT_PHENT (4), AT_PHNUM (5)
	mov x5, #0
	mov x6, #0
	mov x7, #0
.Lauxv_loop:
	ldr x9, [x4]
	cbz x9, .Lauxv_done
	ldr x10, [x4, #8]
	add x4, x4, #16
	cmp x9, #3
	csel x5, x10, x5, eq
	cmp x9, #4
	csel x6, x10, x6, eq
	cmp x9, #5
	csel x7, x10, x7, eq
	b .Lauxv_loop
.Lauxv_done:

	mov x11, #0
	mov x12, #0
	cbz x5, .Ltls_done
	cbz x6, .Ltls_done
	cbz x7, .Ltls_done
	mov x9, x5
	mov x10, x7
.Lphdr_loop:
	ldr w13, [x9]
	cmp w13, #6
	b.ne .Lnot_phdr
	ldr x14, [x9, #16]
	sub x11, x5, x14
	b .Lphdr_next
.Lnot_phdr:
	cmp w13, #7
	csel x12, x9, x12, eq
.Lphdr_next:
	add x9, x9, x6
	subs x10, x10, #1
	b.ne .Lphdr_loop

	cbz x12, .Ltls_done
	ldr x13, [x12, #40]
	cbz x13, .Ltls_done

	// Variant I TCB at base: tcb_size = max(16, p_align)
	ldr x14, [x12, #48]
	cmp x14, #16
	mov x15, #16
	csel x14, x15, x14, lo

	// save argc/argv/envp across syscall
	stp x0, x1, [sp, #-32]!
	str x2, [sp, #16]
	stp x11, x12, [sp, #-16]!
	stp x13, x14, [sp, #-16]!

	add x1, x13, x14
	mov x0, #0
	mov x2, #3
	mov x3, #0x22
	mov x4, #-1
	mov x5, #0
	mov x8, #222
	svc #0

	ldp x13, x14, [sp], #16
	ldp x11, x12, [sp], #16
	cmn x0, #4095
	b.hi .Ltls_restore

	// copy p_filesz bytes to base + tcb_size
	add x9, x0, x14
	ldr x10, [x12, #32]
	cbz x10, .Lskip_copy
	ldr x15, [x12, #16]
	add x15, x15, x11
.Lcopy_loop:
	ldrb w16, [x15], #1
	strb w16, [x9], #1
	subs x10, x10, #1
	b.ne .Lcopy_loop
.Lskip_copy:
	msr tpidr_el0, x0

.Ltls_restore:
	ldr x2, [sp, #16]
	ldp x0, x1, [sp], #32
.Ltls_done:
	mov x3, sp
	and x3, x3, #-16
	mov sp, x3

	adrp x9, :got:__stellalib_c_init_env
	ldr x9, [x9, :got_lo12:__stellalib_c_init_env]
	cbz x9, .Lskip_init_env
	stp x0, x1, [sp, #-32]!
	str x2, [sp, #16]
	mov x0, x2
	blr x9
	ldr x2, [sp, #16]
	ldp x0, x1, [sp], #32
.Lskip_init_env:

	bl main

	mov x8, #94
	svc #0
