mod std.os.sync;
import "std/os/sys/syscall.sl";

mod futex_op {
	pub const let WAIT usize = 0;
	pub const let WAKE usize = 1;
	pub const let WAIT_PRIVATE usize = 128;
	pub const let WAKE_PRIVATE usize = 129;
}

/// Kernel `struct timespec` layout for timed futex waits.
$[mem.repr(c), mem.layout(16, 8)]
pub struct Timespec {
	pub sec i64,
	pub nsec i64
}

/// Low-level Linux futex operations.
pub mod futex {
	/// Waits on a private futex word if `*addr == expected`.
	$opt.inline
	pub export fn wait(addr *u32, expected u32) isize {
		std.os.sys.syscall.call6(
			std.os.sys.syscall.nr.FUTEX,
			addr cast usize,
			std.os.sync.futex_op.WAIT_PRIVATE,
			expected cast usize,
			0,
			0,
			0
		) cast isize
	}

	/// Waits on a private futex word with a relative `timeout` if `*addr == expected`.
	$opt.inline
	pub export fn wait_timeout(addr *u32, expected u32, timeout *Timespec) isize {
		std.os.sys.syscall.call6(
			std.os.sys.syscall.nr.FUTEX,
			addr cast usize,
			std.os.sync.futex_op.WAIT_PRIVATE,
			expected cast usize,
			timeout cast usize,
			0,
			0
		) cast isize
	}

	/// Waits on a shared futex word if `*addr == expected` (e.g. `CLONE_CHILD_CLEARTID`).
	$opt.inline
	pub export fn wait_shared(addr *u32, expected u32) isize {
		std.os.sys.syscall.call6(
			std.os.sys.syscall.nr.FUTEX,
			addr cast usize,
			std.os.sync.futex_op.WAIT,
			expected cast usize,
			0,
			0,
			0
		) cast isize
	}

	/// Wakes up to `count` threads waiting on a private futex word at `addr`.
	$opt.inline
	pub export fn wake(addr *u32, count u32) isize {
		std.os.sys.syscall.call6(
			std.os.sys.syscall.nr.FUTEX,
			addr cast usize,
			std.os.sync.futex_op.WAKE_PRIVATE,
			count cast usize,
			0,
			0,
			0
		) cast isize
	}

	/// Wakes up to `count` threads waiting on a shared futex word at `addr`.
	$opt.inline
	pub export fn wake_shared(addr *u32, count u32) isize {
		std.os.sys.syscall.call6(
			std.os.sys.syscall.nr.FUTEX,
			addr cast usize,
			std.os.sync.futex_op.WAKE,
			count cast usize,
			0,
			0,
			0
		) cast isize
	}
}
