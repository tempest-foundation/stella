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
		"svc #0\n\tcbnz x0, 1f\n\tldp x1, x0, [sp], #16\n\tblr x1\n\tmov x0, #0\n\tmov w8, #93\n\tsvc #0\n1:"
		: "=x0" (result)
		: "{w8}" (std.arch.thread.syscall_number.CLONE), "{x0}" (flags), "{x1}" (sp),
		"{x2}" (parent_tid), "{x3}" (tls), "{x4}" (child_tid)
		: "memory"
	};
	result
}

/// Terminates only the calling thread with `code`.
pub export fn exit(code u32) never {
	asm volatile {
		"svc #0"
		:
		: "{w8}" (std.arch.thread.syscall_number.EXIT), "{x0}" (code)
		: "memory"
	};
	for {}
}

/// Unmaps `stack_base..stack_base+stack_size` and terminates the calling thread.
pub export fn exit_unmap(stack_base *u8, stack_size usize) never {
	asm volatile {
		"mov x0, #0\n\tmov w8, #96\n\tsvc #0\n\tmov x0, x9\n\tmov w8, #215\n\tsvc #0\n\tmov x0, #0\n\tmov w8, #93\n\tsvc #0"
		:
		: "{x9}" (stack_base), "{x1}" (stack_size)
		: "x0", "x8", "memory"
	};
	for {}
}

/// Yields the processor to another runnable thread.
pub export fn yield_now() {
	let mut res isize = 0;
	asm volatile {
		"svc #0"
		: "=x0" (res)
		: "{w8}" (std.arch.thread.syscall_number.SCHED_YIELD)
		: "memory"
	};
}

/// Returns the kernel thread ID (TID) of the calling thread.
pub export fn current_id() usize {
	let mut tid usize = 0;
	asm volatile {
		"svc #0"
		: "=x0" (tid)
		: "{w8}" (std.arch.thread.syscall_number.GETTID)
		: "memory"
	};
	tid
}
