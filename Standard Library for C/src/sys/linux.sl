mod sys.linux;
import "errno.sl";
import "types.sl";

/// Invokes a 0-argument Linux syscall.
pub fn syscall0(num u64) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num)
		: "rcx", "r11", "memory"
	};
	res
}

/// Invokes a 1-argument Linux syscall.
pub fn syscall1(num u64, a1 u64) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num), "{rdi}" (a1)
		: "rcx", "r11", "memory"
	};
	res
}

/// Invokes a 2-argument Linux syscall.
pub fn syscall2(num u64, a1 u64, a2 u64) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num), "{rdi}" (a1), "{rsi}" (a2)
		: "rcx", "r11", "memory"
	};
	res
}

/// Invokes a 3-argument Linux syscall.
pub fn syscall3(num u64, a1 u64, a2 u64, a3 u64) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num), "{rdi}" (a1), "{rsi}" (a2), "{rdx}" (a3)
		: "rcx", "r11", "memory"
	};
	res
}

/// Invokes a 4-argument Linux syscall.
pub fn syscall4(num u64, a1 u64, a2 u64, a3 u64, a4 u64) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num), "{rdi}" (a1), "{rsi}" (a2), "{rdx}" (a3), "{r10}" (a4)
		: "rcx", "r11", "memory"
	};
	res
}

/// Invokes a 5-argument Linux syscall.
pub fn syscall5(num u64, a1 u64, a2 u64, a3 u64, a4 u64, a5 u64) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num), "{rdi}" (a1), "{rsi}" (a2), "{rdx}" (a3),
		"{r10}" (a4), "{r8}" (a5)
		: "rcx", "r11", "memory"
	};
	res
}

/// Invokes a 6-argument Linux syscall.
pub fn syscall6(num u64, a1 u64, a2 u64, a3 u64, a4 u64, a5 u64, a6 u64) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num), "{rdi}" (a1), "{rsi}" (a2), "{rdx}" (a3),
		"{r10}" (a4), "{r8}" (a5), "{r9}" (a6)
		: "rcx", "r11", "memory"
	};
	res
}

/// Syscall return-value conversion helpers that update `errno`.
pub mod ret {
	/// Converts a raw Linux syscall return value into a C `int` result, updating `errno`.
	pub fn signed(res isize) types.int {
		if res < 0 {
			*errno.__errno_location() = (-res) cast _;
			return -1;
		}
		res cast _
	}

	/// Converts a raw Linux syscall return value into a C `isize` result, updating `errno`.
	pub fn word(res isize) isize {
		if res < 0 {
			*errno.__errno_location() = (-res) cast _;
			return -1;
		}
		res
	}
}
