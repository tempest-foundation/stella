mod std.os.sys.syscall;

/// Linux RISC-V 64 (`asm-generic`) system call numbers.
pub mod nr {
	pub export const let GETCWD usize = 17;
	pub export const let IOCTL usize = 29;
	pub export const let FLOCK usize = 32;
	pub export const let MKDIRAT usize = 34;
	pub export const let UNLINKAT usize = 35;
	pub export const let SYMLINKAT usize = 36;
	pub export const let FACCESSAT usize = 48;
	pub export const let OPENAT usize = 56;
	pub export const let CLOSE usize = 57;
	pub export const let PIPE2 usize = 59;
	pub export const let GETDENTS64 usize = 61;
	pub export const let LSEEK usize = 62;
	pub export const let READ usize = 63;
	pub export const let WRITE usize = 64;
	pub export const let READLINKAT usize = 78;
	pub export const let NEWFSTATAT usize = 79;
	pub export const let FSTAT usize = 80;
	pub export const let FSYNC usize = 82;
	pub export const let EXIT usize = 93;
	pub export const let EXIT_GROUP usize = 94;
	pub export const let SET_TID_ADDRESS usize = 96;
	pub export const let FUTEX usize = 98;
	pub export const let SCHED_YIELD usize = 124;
	pub export const let TGKILL usize = 131;
	pub export const let RT_SIGACTION usize = 134;
	pub export const let RT_SIGPROCMASK usize = 135;
	pub export const let GETPID usize = 172;
	pub export const let GETTID usize = 178;
	pub export const let SOCKET usize = 198;
	pub export const let BIND usize = 200;
	pub export const let LISTEN usize = 201;
	pub export const let CONNECT usize = 203;
	pub export const let GETSOCKNAME usize = 204;
	pub export const let GETPEERNAME usize = 205;
	pub export const let SENDTO usize = 206;
	pub export const let RECVFROM usize = 207;
	pub export const let SETSOCKOPT usize = 208;
	pub export const let GETSOCKOPT usize = 209;
	pub export const let SHUTDOWN usize = 210;
	pub export const let MUNMAP usize = 215;
	pub export const let MREMAP usize = 216;
	pub export const let CLONE usize = 220;
	pub export const let EXECVE usize = 221;
	pub export const let MMAP usize = 222;
	pub export const let MPROTECT usize = 226;
	pub export const let MADVISE usize = 233;
	pub export const let ACCEPT4 usize = 242;
	pub export const let WAIT4 usize = 260;
	pub export const let RENAMEAT2 usize = 276;
	pub export const let GETRANDOM usize = 278;
	pub export const let OPENAT2 usize = 437;
}

/// Architecture-specific Linux `openat` flag values on RISC-V 64.
pub mod fcntl {
	pub export const let O_DIRECTORY u32 = 0x10000;
	pub export const let O_NOFOLLOW u32 = 0x20000;
}

/// Kernel `struct stat` layout for Linux RISC-V 64 (`asm-generic/stat.h`).
$[mem.repr(c), mem.layout(128, 8)]
pub struct StatBuf {
	pub st_dev u64,
	pub st_ino u64,
	pub st_mode u32,
	pub st_nlink u32,
	pub st_uid u32,
	pub st_gid u32,
	pub st_rdev u64,
	_pad1 u64,
	pub st_size i64,
	pub st_blksize i32,
	_pad2 i32,
	pub st_blocks i64,
	pub st_atime i64,
	pub st_atime_nsec u64,
	pub st_mtime i64,
	pub st_mtime_nsec u64,
	pub st_ctime i64,
	pub st_ctime_nsec u64,
	_unused [2]u32
}

/// Invokes a 0-argument Linux RISC-V 64 syscall.
$opt.inline
pub export fn call0(num usize) usize {
	let mut res usize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (num)
		: "memory"
	};
	res
}

/// Invokes a 1-argument Linux RISC-V 64 syscall.
$opt.inline
pub export fn call1(num usize, a0 usize) usize {
	let mut res usize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (num), "{a0}" (a0)
		: "memory"
	};
	res
}

/// Invokes a 2-argument Linux RISC-V 64 syscall.
$opt.inline
pub export fn call2(num usize, a0 usize, a1 usize) usize {
	let mut res usize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (num), "{a0}" (a0), "{a1}" (a1)
		: "memory"
	};
	res
}

/// Invokes a 3-argument Linux RISC-V 64 syscall.
$opt.inline
pub export fn call3(num usize, a0 usize, a1 usize, a2 usize) usize {
	let mut res usize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (num), "{a0}" (a0), "{a1}" (a1), "{a2}" (a2)
		: "memory"
	};
	res
}

/// Invokes a 4-argument Linux RISC-V 64 syscall.
$opt.inline
pub export fn call4(num usize, a0 usize, a1 usize, a2 usize, a3 usize) usize {
	let mut res usize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (num), "{a0}" (a0), "{a1}" (a1), "{a2}" (a2), "{a3}" (a3)
		: "memory"
	};
	res
}

/// Invokes a 5-argument Linux RISC-V 64 syscall.
$opt.inline
pub export fn call5(num usize, a0 usize, a1 usize, a2 usize, a3 usize, a4 usize) usize {
	let mut res usize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (num), "{a0}" (a0), "{a1}" (a1), "{a2}" (a2), "{a3}" (a3), "{a4}" (a4)
		: "memory"
	};
	res
}

/// Invokes a 6-argument Linux RISC-V 64 syscall.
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
		"ecall"
		: "=a0" (res)
		: "{a7}" (num), "{a0}" (a0), "{a1}" (a1), "{a2}" (a2), "{a3}" (a3),
		"{a4}" (a4), "{a5}" (a5)
		: "memory"
	};
	res
}

/// Forks the current process using RISC-V 64 `clone(SIGCHLD)`.
$opt.inline
pub export fn fork_raw() usize {
	call5(nr.CLONE, 17, 0, 0, 0, 0)
}
