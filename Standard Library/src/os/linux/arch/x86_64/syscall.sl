mod std.os.sys.syscall;

/// Linux x86_64 system call numbers.
pub mod nr {
	pub export const let READ usize = 0;
	pub export const let WRITE usize = 1;
	pub export const let CLOSE usize = 3;
	pub export const let FSTAT usize = 5;
	pub export const let LSEEK usize = 8;
	pub export const let MMAP usize = 9;
	pub export const let MPROTECT usize = 10;
	pub export const let MUNMAP usize = 11;
	pub export const let RT_SIGACTION usize = 13;
	pub export const let RT_SIGPROCMASK usize = 14;
	pub export const let IOCTL usize = 16;
	pub export const let SCHED_YIELD usize = 24;
	pub export const let MREMAP usize = 25;
	pub export const let MADVISE usize = 28;
	pub export const let GETPID usize = 39;
	pub export const let SOCKET usize = 41;
	pub export const let CONNECT usize = 42;
	pub export const let SENDTO usize = 44;
	pub export const let RECVFROM usize = 45;
	pub export const let SHUTDOWN usize = 48;
	pub export const let BIND usize = 49;
	pub export const let LISTEN usize = 50;
	pub export const let GETSOCKNAME usize = 51;
	pub export const let GETPEERNAME usize = 52;
	pub export const let SETSOCKOPT usize = 54;
	pub export const let GETSOCKOPT usize = 55;
	pub export const let CLONE usize = 56;
	pub export const let FORK usize = 57;
	pub export const let EXECVE usize = 59;
	pub export const let EXIT usize = 60;
	pub export const let WAIT4 usize = 61;
	pub export const let FLOCK usize = 73;
	pub export const let FSYNC usize = 74;
	pub export const let GETCWD usize = 79;
	pub export const let ARCH_PRCTL usize = 158;
	pub export const let GETTID usize = 186;
	pub export const let FUTEX usize = 202;
	pub export const let GETDENTS64 usize = 217;
	pub export const let SET_TID_ADDRESS usize = 218;
	pub export const let EXIT_GROUP usize = 231;
	pub export const let TGKILL usize = 234;
	pub export const let OPENAT usize = 257;
	pub export const let MKDIRAT usize = 258;
	pub export const let NEWFSTATAT usize = 262;
	pub export const let UNLINKAT usize = 263;
	pub export const let SYMLINKAT usize = 266;
	pub export const let READLINKAT usize = 267;
	pub export const let FACCESSAT usize = 269;
	pub export const let ACCEPT4 usize = 288;
	pub export const let PIPE2 usize = 293;
	pub export const let RENAMEAT2 usize = 316;
	pub export const let GETRANDOM usize = 318;
	pub export const let OPENAT2 usize = 437;
}

/// Architecture-specific Linux `openat` flag values on x86_64.
pub mod fcntl {
	pub export const let O_DIRECTORY u32 = 0x10000;
	pub export const let O_NOFOLLOW u32 = 0x20000;
}

/// Kernel `struct stat` layout for Linux x86_64.
$[mem.repr(c), mem.layout(144, 8)]
pub struct StatBuf {
	pub st_dev u64,
	pub st_ino u64,
	pub st_nlink u64,
	pub st_mode u32,
	pub st_uid u32,
	pub st_gid u32,
	_pad0 u32,
	pub st_rdev u64,
	pub st_size i64,
	pub st_blksize i64,
	pub st_blocks i64,
	pub st_atime i64,
	pub st_atime_nsec u64,
	pub st_mtime i64,
	pub st_mtime_nsec u64,
	pub st_ctime i64,
	pub st_ctime_nsec u64,
	_unused [3]i64
}

/// Invokes a 0-argument Linux x86_64 syscall.
$opt.inline
pub export fn call0(num usize) usize {
	let mut res usize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num)
		: "rcx", "r11", "memory"
	};
	res
}

/// Invokes a 1-argument Linux x86_64 syscall.
$opt.inline
pub export fn call1(num usize, a0 usize) usize {
	let mut res usize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num), "{rdi}" (a0)
		: "rcx", "r11", "memory"
	};
	res
}

/// Invokes a 2-argument Linux x86_64 syscall.
$opt.inline
pub export fn call2(num usize, a0 usize, a1 usize) usize {
	let mut res usize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num), "{rdi}" (a0), "{rsi}" (a1)
		: "rcx", "r11", "memory"
	};
	res
}

/// Invokes a 3-argument Linux x86_64 syscall.
$opt.inline
pub export fn call3(num usize, a0 usize, a1 usize, a2 usize) usize {
	let mut res usize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num), "{rdi}" (a0), "{rsi}" (a1), "{rdx}" (a2)
		: "rcx", "r11", "memory"
	};
	res
}

/// Invokes a 4-argument Linux x86_64 syscall.
$opt.inline
pub export fn call4(num usize, a0 usize, a1 usize, a2 usize, a3 usize) usize {
	let mut res usize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num), "{rdi}" (a0), "{rsi}" (a1), "{rdx}" (a2), "{r10}" (a3)
		: "rcx", "r11", "memory"
	};
	res
}

/// Invokes a 5-argument Linux x86_64 syscall.
$opt.inline
pub export fn call5(num usize, a0 usize, a1 usize, a2 usize, a3 usize, a4 usize) usize {
	let mut res usize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num), "{rdi}" (a0), "{rsi}" (a1), "{rdx}" (a2), "{r10}" (a3), "{r8}" (a4)
		: "rcx", "r11", "memory"
	};
	res
}

/// Invokes a 6-argument Linux x86_64 syscall.
$opt.inline
pub export fn call6(
	num usize,
	a0 usize,
	a1 usize,
	a2 usize,
	a3 usize,
	a4 usize,
	a5 usize
) usize {
	let mut res usize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num), "{rdi}" (a0), "{rsi}" (a1), "{rdx}" (a2), "{r10}" (a3),
		"{r8}" (a4), "{r9}" (a5)
		: "rcx", "r11", "memory"
	};
	res
}

/// Forks the current process using the x86_64 `fork` syscall.
$opt.inline
pub export fn fork_raw() usize {
	call0(nr.FORK)
}
