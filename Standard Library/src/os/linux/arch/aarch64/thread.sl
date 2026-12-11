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
	let frame ?[*]mut usize = sp cast _;
	if frame == null {
		return -22;
	}
	frame[0] = (entry cast *u8) cast usize;
	frame[1] = arg cast usize;

	let mut result isize = 0;
	asm volatile {
		"svc #0
	cbnz x0, 1f
	mov x29, #0
	mov x30, #0
	ldp x1, x0, [sp], #16
	blr x1
	mov x0, #0
	mov w8, #93
	svc #0
1:"
		: "=x0" (result)
		: "{x8}" (std.os.sys.syscall.nr.CLONE), "{x0}" (flags), "{x1}" (sp),
		"{x2}" (parent_tid), "{x3}" (tls), "{x4}" (child_tid)
		: "memory"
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
		"mov x0, #0
	mov w8, #96
	svc #0
	mov x0, x9
	mov w8, #215
	svc #0
	mov x0, #0
	mov w8, #93
	svc #0
	brk #0"
		:
		: "{x9}" (stack_base), "{x1}" (stack_size)
		: "x0", "x8", "memory"
	};
	for {}
}
