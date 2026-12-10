mod std.arch.thread;

mod syscall_number {
	pub export const let MUNMAP u64 = 11;
	pub export const let SCHED_YIELD u64 = 24;
	pub export const let CLONE u64 = 56;
	pub export const let EXIT u64 = 60;
	pub export const let GETTID u64 = 186;
}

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
	let sp usize = ((stack_top cast usize) & ~15) - 16;
	let frame ?[*]mut usize = sp cast ?[*]mut usize;
	if frame == null {
		return -1;
	}
	frame[0] = (entry cast *u8) cast usize;
	frame[1] = arg cast usize;

	let mut result isize = 0;
	asm volatile {
		"syscall\n\ttest %rax, %rax\n\tjnz 1f\n\tpop %rax\n\tpop %rdi\n\tcall *%rax\n\txor %edi, %edi\n\tmov $$60, %eax\n\tsyscall\n1:"
		: "=rax" (result)
		: "{rax}" (std.arch.thread.syscall_number.CLONE), "{rdi}" (flags), "{rsi}" (sp),
		"{rdx}" (parent_tid), "{r10}" (child_tid), "{r8}" (tls)
		: "rcx", "r11", "memory"
	};
	result
}

/// Terminates only the calling thread with `code`.
pub export fn exit(code u32) never {
	asm volatile {
		"syscall"
		:
		: "{rax}" (std.arch.thread.syscall_number.EXIT), "{rdi}" (code)
		: "rcx", "r11", "memory"
	};
	for {}
}

/// Unmaps `stack_base..stack_base+stack_size` and terminates the calling thread.
pub export fn exit_unmap(stack_base *u8, stack_size usize) never {
	asm volatile {
		"xor %edi, %edi\n\tmov $$218, %eax\n\tsyscall\n\tmov %r8, %rdi\n\tmov $$11, %eax\n\tsyscall\n\txor %edi, %edi\n\tmov $$60, %eax\n\tsyscall"
		:
		: "{r8}" (stack_base), "{rsi}" (stack_size)
		: "rax", "rcx", "rdi", "r11", "memory"
	};
	for {}
}

/// Yields the processor to another runnable thread.
pub export fn yield_now() {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (std.arch.thread.syscall_number.SCHED_YIELD)
		: "rcx", "r11", "memory"
	};
}

/// Returns the kernel thread ID (TID) of the calling thread.
pub export fn current_id() usize {
	let mut tid usize = 0;
	asm volatile {
		"syscall"
		: "=rax" (tid)
		: "{rax}" (std.arch.thread.syscall_number.GETTID)
		: "rcx", "r11", "memory"
	};
	tid
}
