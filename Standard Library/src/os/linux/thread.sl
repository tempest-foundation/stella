mod std.os.thread;
import "std/os/sys/syscall.sl";
import "std/os/sys/thread.sl";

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
	std.os.sys.thread.clone(flags, stack_top, parent_tid, child_tid, tls, entry, arg)
}

/// Terminates only the calling thread with `code`.
pub export fn exit(code u32) never {
	let _ = std.os.sys.syscall.call1(std.os.sys.syscall.nr.EXIT, code cast usize);
	@rt.trap();
}

/// Blocks signals, unmaps `stack_base..stack_base+stack_size`, and exits the thread.
pub export fn exit_unmap(stack_base *u8, stack_size usize) never {
	std.os.sys.thread.exit_unmap(stack_base, stack_size);
}

/// Yields the processor to another runnable thread.
$opt.inline
pub export fn yield_now() {
	let _ = std.os.sys.syscall.call0(std.os.sys.syscall.nr.SCHED_YIELD);
}

/// Returns the kernel thread ID (TID) of the calling thread.
$opt.inline
pub export fn current_id() usize {
	std.os.sys.syscall.call0(std.os.sys.syscall.nr.GETTID)
}
