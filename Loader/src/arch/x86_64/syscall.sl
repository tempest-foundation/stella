mod loader.arch.syscall;

const let AT_FDCWD isize = -100;

/// Linux x86_64 syscall numbers.
pub mod num {
	/// Syscall number for `read`.
	pub const let READ u64 = 0;
	/// Syscall number for `write`.
	pub const let WRITE u64 = 1;
	/// Syscall number for `close`.
	pub const let CLOSE u64 = 3;
	/// Syscall number for `lseek`.
	pub const let LSEEK u64 = 8;
	/// Syscall number for `mmap`.
	pub const let MMAP u64 = 9;
	/// Syscall number for `mprotect`.
	pub const let MPROTECT u64 = 10;
	/// Syscall number for `munmap`.
	pub const let MUNMAP u64 = 11;
	/// Syscall number for `arch_prctl`.
	pub const let ARCH_PRCTL u64 = 158;
	/// Syscall number for `exit_group`.
	pub const let EXIT_GROUP u64 = 231;
	/// Syscall number for `openat`.
	pub const let OPENAT u64 = 257;
}

/// Opens a file path relative to `AT_FDCWD`.
pub fn open(path [*]u8, flags u32, mode u32) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num.OPENAT), "{rdi}" (AT_FDCWD), "{rsi}" (path),
		"{rdx}" (flags cast usize), "{r10}" (mode cast usize)
		: "rcx", "r11", "memory"
	};
	res
}

/// Reads up to `len` bytes from `fd` into `buf`.
pub fn read(fd isize, buf [*]mut u8, len usize) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num.READ), "{rdi}" (fd), "{rsi}" (buf), "{rdx}" (len)
		: "rcx", "r11", "memory"
	};
	res
}

/// Writes up to `len` bytes from `buf` to `fd`.
pub fn write(fd isize, buf [*]u8, len usize) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num.WRITE), "{rdi}" (fd), "{rsi}" (buf), "{rdx}" (len)
		: "rcx", "r11", "memory"
	};
	res
}

/// Closes a file descriptor.
pub fn close(fd isize) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num.CLOSE), "{rdi}" (fd)
		: "rcx", "r11", "memory"
	};
	res
}

/// Repositions the file offset of `fd`.
pub fn lseek(fd isize, offset i64, whence u32) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num.LSEEK), "{rdi}" (fd), "{rsi}" (offset), "{rdx}" (whence cast usize)
		: "rcx", "r11", "memory"
	};
	res
}

/// Maps files or anonymous memory pages into the address space.
pub fn mmap(addr usize, len usize, prot u32, flags u32, fd isize, offset i64) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num.MMAP), "{rdi}" (addr), "{rsi}" (len),
		"{rdx}" (prot cast usize), "{r10}" (flags cast usize),
		"{r8}" (fd), "{r9}" (offset)
		: "rcx", "r11", "memory"
	};
	res
}

/// Changes memory protection on `[addr, addr + len)`.
pub fn mprotect(addr usize, len usize, prot u32) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num.MPROTECT), "{rdi}" (addr), "{rsi}" (len), "{rdx}" (prot cast usize)
		: "rcx", "r11", "memory"
	};
	res
}

/// Unmaps `[addr, addr + len)`.
pub fn munmap(addr usize, len usize) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num.MUNMAP), "{rdi}" (addr), "{rsi}" (len)
		: "rcx", "r11", "memory"
	};
	res
}

/// Sets architecture-specific thread state (`ARCH_SET_FS = 0x1002`).
pub fn arch_set_fs(tp usize) isize {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (num.ARCH_PRCTL), "{rdi}" (0x1002 cast usize), "{rsi}" (tp)
		: "rcx", "r11", "memory"
	};
	res
}

/// Terminates all threads in the process with `code`.
pub fn exit_group(code u8) {
	asm volatile {
		"syscall"
		:
		: "{rax}" (num.EXIT_GROUP), "{rdi}" (code cast usize)
		: "rcx", "r11", "memory"
	};
	for {}
}
