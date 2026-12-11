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
		"ecall
	bnez a0, 1f
	li fp, 0
	li ra, 0
	ld t0, 0(sp)
	ld a0, 8(sp)
	addi sp, sp, 16
	jalr t0
	li a0, 0
	li a7, 93
	ecall
1:"
		: "=a0" (result)
		: "{a7}" (std.os.sys.syscall.nr.CLONE), "{a0}" (flags), "{a1}" (sp),
		"{a2}" (parent_tid), "{a3}" (tls), "{a4}" (child_tid)
		: "t0", "memory"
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
		"li a0, 0
	li a7, 96
	ecall
	mv a0, t0
	li a7, 215
	ecall
	li a0, 0
	li a7, 93
	ecall
	unimp"
		:
		: "{t0}" (stack_base), "{a1}" (stack_size)
		: "a0", "a7", "memory"
	};
	for {}
}
