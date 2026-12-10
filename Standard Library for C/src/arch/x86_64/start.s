.global _start
.weak main
.weak __stellalib_c_init_env
.text
_start:
	# pop argc off the stack into %rdi
	pop %rdi

	# %rsp now points to argv[0]
	mov %rsp, %rsi

	# envp = argv + argc + 1
	lea 8(%rsi,%rdi,8), %rdx

	# find auxv right after envp NULL terminator
	mov %rdx, %r8
.Lfind_auxv:
	cmpq $0, (%r8)
	lea 8(%r8), %r8
	jne .Lfind_auxv

	push %rdx
	push %rsi
	push %rdi

	# parse auxv for AT_PHDR (3), AT_PHENT (4), AT_PHNUM (5)
	xor %r9d, %r9d
	xor %r10d, %r10d
	xor %r11d, %r11d
.Lauxv_loop:
	mov (%r8), %rax
	test %rax, %rax
	jz .Lauxv_done
	cmp $3, %rax
	je .Laux_phdr
	cmp $4, %rax
	je .Laux_phent
	cmp $5, %rax
	je .Laux_phnum
	jmp .Lauxv_next
.Laux_phdr:
	mov 8(%r8), %r9
	jmp .Lauxv_next
.Laux_phent:
	mov 8(%r8), %r10
	jmp .Lauxv_next
.Laux_phnum:
	mov 8(%r8), %r11
.Lauxv_next:
	add $16, %r8
	jmp .Lauxv_loop
.Lauxv_done:

	# scan program headers for PT_PHDR (6) and PT_TLS (7)
	xor %r12d, %r12d
	xor %r13d, %r13d
	test %r9, %r9
	jz .Ltls_done
	test %r10, %r10
	jz .Ltls_done
	test %r11, %r11
	jz .Ltls_done
	mov %r9, %rax
	mov %r11, %rcx
.Lphdr_loop:
	mov (%rax), %edx
	cmp $6, %edx
	je .Lfound_phdr
	cmp $7, %edx
	je .Lfound_tls
	jmp .Lphdr_next
.Lfound_phdr:
	mov %r9, %r12
	sub 16(%rax), %r12
	jmp .Lphdr_next
.Lfound_tls:
	mov %rax, %r13
.Lphdr_next:
	add %r10, %rax
	dec %rcx
	jnz .Lphdr_loop

	test %r13, %r13
	jz .Ltls_done
	mov 40(%r13), %r14
	test %r14, %r14
	jz .Ltls_done

	# align = max(16, p_align)
	mov 48(%r13), %rcx
	cmp $16, %rcx
	jae .Lalign_ok
	mov $16, %rcx
.Lalign_ok:
	# tls_size = align_up(p_memsz, align)
	lea -1(%r14,%rcx), %r15
	neg %rcx
	and %rcx, %r15

	# mmap(NULL, tls_size + 16, PROT_READ|PROT_WRITE, MAP_PRIVATE|MAP_ANONYMOUS, -1, 0)
	xor %edi, %edi
	lea 16(%r15), %rsi
	mov $3, %edx
	mov $0x22, %r10d
	mov $-1, %r8
	xor %r9d, %r9d
	mov $9, %eax
	syscall
	cmp $-4095, %rax
	jae .Ltls_done

	# tcb = base + tls_size; *tcb = tcb
	lea (%rax,%r15), %rbx
	mov %rbx, (%rbx)

	# copy p_filesz bytes from (p_vaddr + load_bias) to base
	mov 32(%r13), %rcx
	test %rcx, %rcx
	jz .Lskip_copy
	mov %rax, %rdi
	mov 16(%r13), %rsi
	add %r12, %rsi
	rep movsb
.Lskip_copy:

	# arch_prctl(ARCH_SET_FS = 0x1002, tcb)
	mov $0x1002, %edi
	mov %rbx, %rsi
	mov $158, %eax
	syscall
.Ltls_done:

	pop %rdi
	pop %rsi
	pop %rdx

	# align %rsp to 16 bytes before call
	and $-16, %rsp

	mov __stellalib_c_init_env@GOTPCREL(%rip), %rax
	test %rax, %rax
	jz .Lskip_init_env
	push %rdi
	push %rsi
	push %rdx
	sub $8, %rsp
	mov %rdx, %rdi
	call *%rax
	add $8, %rsp
	pop %rdx
	pop %rsi
	pop %rdi
.Lskip_init_env:

	xor %eax, %eax
	call main

	# pass main's int return code in %edi to exit_group (231)
	mov %eax, %edi
	mov $231, %eax
	syscall
