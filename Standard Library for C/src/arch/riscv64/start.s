.global _start
.weak main
.weak __stellalib_c_init_env
.text
_start:
	ld a0, 0(sp)
	addi a1, sp, 8
	addi t0, a0, 1
	slli t0, t0, 3
	add a2, a1, t0

	# find auxv after envp NULL terminator
	mv t1, a2
.Lfind_auxv:
	ld t2, 0(t1)
	addi t1, t1, 8
	bnez t2, .Lfind_auxv

	# parse auxv for AT_PHDR (3), AT_PHENT (4), AT_PHNUM (5)
	li s1, 0
	li s2, 0
	li s3, 0
.Lauxv_loop:
	ld t2, 0(t1)
	beqz t2, .Lauxv_done
	ld t3, 8(t1)
	addi t1, t1, 16
	li t4, 3
	bne t2, t4, 1f
	mv s1, t3
	j .Lauxv_loop
1:
	li t4, 4
	bne t2, t4, 2f
	mv s2, t3
	j .Lauxv_loop
2:
	li t4, 5
	bne t2, t4, .Lauxv_loop
	mv s3, t3
	j .Lauxv_loop
.Lauxv_done:

	li s4, 0
	li s5, 0
	beqz s1, .Ltls_done
	beqz s2, .Ltls_done
	beqz s3, .Ltls_done
	mv t1, s1
	mv t2, s3
.Lphdr_loop:
	lwu t3, 0(t1)
	li t4, 6
	bne t3, t4, 1f
	ld t5, 16(t1)
	sub s4, s1, t5
	j .Lphdr_next
1:
	li t4, 7
	bne t3, t4, .Lphdr_next
	mv s5, t1
.Lphdr_next:
	add t1, t1, s2
	addi t2, t2, -1
	bnez t2, .Lphdr_loop

	beqz s5, .Ltls_done
	ld s6, 40(s5)
	beqz s6, .Ltls_done

	addi sp, sp, -32
	sd a0, 0(sp)
	sd a1, 8(sp)
	sd a2, 16(sp)

	li a0, 0
	mv a1, s6
	li a2, 3
	li a3, 0x22
	li a4, -1
	li a5, 0
	li a7, 222
	ecall

	li t0, -4095
	bgeu a0, t0, .Ltls_restore

	ld t1, 32(s5)
	beqz t1, .Lskip_copy
	mv t2, a0
	ld t3, 16(s5)
	add t3, t3, s4
.Lcopy_loop:
	lbu t4, 0(t3)
	sb t4, 0(t2)
	addi t3, t3, 1
	addi t2, t2, 1
	addi t1, t1, -1
	bnez t1, .Lcopy_loop
.Lskip_copy:
	mv tp, a0

.Ltls_restore:
	ld a0, 0(sp)
	ld a1, 8(sp)
	ld a2, 16(sp)
	addi sp, sp, 32
.Ltls_done:
	andi sp, sp, -16

	la t0, __stellalib_c_init_env
	beqz t0, .Lskip_init_env
	addi sp, sp, -32
	sd a0, 0(sp)
	sd a1, 8(sp)
	sd a2, 16(sp)
	mv a0, a2
	jalr t0
	ld a0, 0(sp)
	ld a1, 8(sp)
	ld a2, 16(sp)
	addi sp, sp, 32
.Lskip_init_env:

	call main

	li a7, 94
	ecall
