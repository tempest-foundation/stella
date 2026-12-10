mod std.arch.thread;

mod syscall_number {
	pub export const let EXIT u64 = 93;
	pub export const let SCHED_YIELD u64 = 124;
	pub export const let GETTID u64 = 178;
	pub export const let MUNMAP u64 = 215;
	pub export const let CLONE u64 = 220;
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
	let frame ?[*]mut usize = sp cast _;
	if frame == null {
		return -1;
	}
	frame[0] = (entry cast *u8) cast usize;
	frame[1] = arg cast usize;

	let mut result isize = 0;
	asm volatile {
		"ecall\n\tbnez a0, 1f\n\tld t0, 0(sp)\n\tld a0, 8(sp)\n\taddi sp, sp, 16\n\tjalr t0\n\tli a0, 0\n\tli a7, 93\n\tecall\n1:"
		: "=a0" (result)
		: "{a7}" (std.arch.thread.syscall_number.CLONE), "{a0}" (flags), "{a1}" (sp),
		"{a2}" (parent_tid), "{a3}" (tls), "{a4}" (child_tid)
		: "t0", "memory"
	};
	result
}

/// Terminates only the calling thread with `code`.
pub export fn exit(code u32) never {
	asm volatile {
		"ecall"
		:
		: "{a7}" (std.arch.thread.syscall_number.EXIT), "{a0}" (code)
		: "memory"
	};
	for {}
}

/// Unmaps `stack_base..stack_base+stack_size` and terminates the calling thread.
pub export fn exit_unmap(stack_base *u8, stack_size usize) never {
	asm volatile {
		"li a0, 0\n\tli a7, 96\n\tecall\n\tmv a0, t0\n\tli a7, 215\n\tecall\n\tli a0, 0\n\tli a7, 93\n\tecall"
		:
		: "{t0}" (stack_base), "{a1}" (stack_size)
		: "a0", "a7", "memory"
	};
	for {}
}

/// Yields the processor to another runnable thread.
pub export fn yield_now() {
	let mut res isize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (std.arch.thread.syscall_number.SCHED_YIELD)
		: "memory"
	};
}

/// Returns the kernel thread ID (TID) of the calling thread.
pub export fn current_id() usize {
	let mut tid usize = 0;
	asm volatile {
		"ecall"
		: "=a0" (tid)
		: "{a7}" (std.arch.thread.syscall_number.GETTID)
		: "memory"
	};
	tid
}
