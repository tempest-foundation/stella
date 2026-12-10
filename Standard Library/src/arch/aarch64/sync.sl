mod std.arch.sync;

mod syscall_number {
	pub export const let FUTEX u64 = 98;
}

mod futex_op {
	pub export const let WAIT u32 = 0;
	pub mod private {
		pub export const let WAIT u32 = 128;
		pub export const let WAKE u32 = 129;
	}
}

/// Signals to the CPU that the current thread is in a spin-wait loop.
pub export fn relax() {
	asm volatile {
		"yield"
		:
		:
		: "memory"
	};
}

/// Low-level Linux futex operations.
pub mod futex {
	/// Waits on a futex word if `*addr == expected`.
	pub export fn wait(addr *u32, expected u32) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.sync.syscall_number.FUTEX), "{x0}" (addr),
			"{x1}" (std.arch.sync.futex_op.private.WAIT), "{x2}" (expected),
			"{x3}" (0), "{x4}" (0), "{x5}" (0)
			: "memory"
		};
		result
	}

	/// Waits on a shared futex word if `*addr == expected` (e.g. `CLONE_CHILD_CLEARTID`).
	pub export fn wait_shared(addr *u32, expected u32) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.sync.syscall_number.FUTEX), "{x0}" (addr),
			"{x1}" (std.arch.sync.futex_op.WAIT), "{x2}" (expected),
			"{x3}" (0), "{x4}" (0), "{x5}" (0)
			: "memory"
		};
		result
	}

	/// Wakes up to `count` threads waiting on `addr`.
	pub export fn wake(addr *u32, count u32) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.sync.syscall_number.FUTEX), "{x0}" (addr),
			"{x1}" (std.arch.sync.futex_op.private.WAKE), "{x2}" (count),
			"{x3}" (0), "{x4}" (0), "{x5}" (0)
			: "memory"
		};
		result
	}
}
