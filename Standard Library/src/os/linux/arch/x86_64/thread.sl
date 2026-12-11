mod std.os.sys.thread;
import "./syscall.sl";

const let SIG_SETMASK usize = 2;

const let SIGSET_SIZE usize = 8;

/// Spawns an OS thread via Linux `clone` and runs `entry(arg)` on `stack_top`.
pub export fn clone(
	flags usize,
	stack_top *mut u8,
	parent_tid *mut u32,
	child_tid *mut u32,
	tls usize,
	entry fn(*mut u8),
	arg *mut u8
) isize {
	let raw_top = stack_top cast usize;
	if raw_top < 32 {
		return -22;
	}
	let sp = (raw_top & ~15) - 16;
	let frame ?[*]mut usize = sp cast ?[*]mut usize;
	if frame == null {
		return -22;
	}
	frame[0] = (entry cast *u8) cast usize;
	frame[1] = arg cast usize;

	let mut result isize = 0;
	asm volatile {
		"syscall
	test %rax, %rax
	jnz 1f
	xor %ebp, %ebp
	pop %rax
	pop %rdi
	call *%rax
	xor %edi, %edi
	mov $$60, %eax
	syscall
1:"
		: "=rax" (result)
		: "{rax}" (std.os.sys.syscall.nr.CLONE), "{rdi}" (flags), "{rsi}" (sp),
		"{rdx}" (parent_tid), "{r10}" (child_tid), "{r8}" (tls)
		: "rcx", "r11", "memory"
	};
	result
}

/// Blocks signals, unmaps `stack_base..stack_base+stack_size`, and exits the thread.
pub export fn exit_unmap(stack_base *u8, stack_size usize) never {
	let all_sigs u64 = ~(0 cast u64);
	let _ = std.os.sys.syscall.call4(
		std.os.sys.syscall.nr.RT_SIGPROCMASK,
		SIG_SETMASK,
		(&all_sigs) cast usize,
		0,
		SIGSET_SIZE
	);
	asm volatile {
		"xor %edi, %edi
	mov $$218, %eax
	syscall
	mov %r8, %rdi
	mov $$11, %eax
	syscall
	xor %edi, %edi
	mov $$60, %eax
	syscall
	ud2"
		:
		: "{r8}" (stack_base), "{rsi}" (stack_size)
		: "rax", "rcx", "rdi", "r11", "memory"
	};
	for {}
}
