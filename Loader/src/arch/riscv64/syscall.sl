mod loader.arch.syscall;

const let AT_FDCWD isize = -100;

/// Linux RISC-V 64 syscall numbers.
pub mod num {
	/// Syscall number for `openat`.
	pub const let OPENAT u64 = 56;
	/// Syscall number for `close`.
	pub const let CLOSE u64 = 57;
	/// Syscall number for `lseek`.
	pub const let LSEEK u64 = 62;
	/// Syscall number for `read`.
	pub const let READ u64 = 63;
	/// Syscall number for `write`.
	pub const let WRITE u64 = 64;
	/// Syscall number for `exit_group`.
	pub const let EXIT_GROUP u64 = 94;
	/// Syscall number for `munmap`.
	pub const let MUNMAP u64 = 215;
	/// Syscall number for `mmap`.
	pub const let MMAP u64 = 222;
	/// Syscall number for `mprotect`.
	pub const let MPROTECT u64 = 226;
}

/// Opens a file path relative to `AT_FDCWD`.
pub fn open(path [*]u8, flags u32, mode u32) isize {
	let mut res isize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (num.OPENAT), "{a0}" (AT_FDCWD), "{a1}" (path),
		"{a2}" (flags cast usize), "{a3}" (mode cast usize)
		: "memory"
	};
	res
}

/// Reads up to `len` bytes from `fd` into `buf`.
pub fn read(fd isize, buf [*]mut u8, len usize) isize {
	let mut res isize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (num.READ), "{a0}" (fd), "{a1}" (buf), "{a2}" (len)
		: "memory"
	};
	res
}

/// Writes up to `len` bytes from `buf` to `fd`.
pub fn write(fd isize, buf [*]u8, len usize) isize {
	let mut res isize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (num.WRITE), "{a0}" (fd), "{a1}" (buf), "{a2}" (len)
		: "memory"
	};
	res
}

/// Closes a file descriptor.
pub fn close(fd isize) isize {
	let mut res isize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (num.CLOSE), "{a0}" (fd)
		: "memory"
	};
	res
}

/// Repositions the file offset of `fd`.
pub fn lseek(fd isize, offset i64, whence u32) isize {
	let mut res isize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (num.LSEEK), "{a0}" (fd), "{a1}" (offset), "{a2}" (whence cast usize)
		: "memory"
	};
	res
}

/// Maps files or anonymous memory pages into the address space.
pub fn mmap(addr usize, len usize, prot u32, flags u32, fd isize, offset i64) isize {
	let mut res isize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (num.MMAP), "{a0}" (addr), "{a1}" (len),
		"{a2}" (prot cast usize), "{a3}" (flags cast usize),
		"{a4}" (fd), "{a5}" (offset)
		: "memory"
	};
	res
}

/// Changes memory protection on `[addr, addr + len)`.
pub fn mprotect(addr usize, len usize, prot u32) isize {
	let mut res isize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (num.MPROTECT), "{a0}" (addr), "{a1}" (len), "{a2}" (prot cast usize)
		: "memory"
	};
	res
}

/// Unmaps `[addr, addr + len)`.
pub fn munmap(addr usize, len usize) isize {
	let mut res isize = 0;
	asm volatile {
		"ecall"
		: "=a0" (res)
		: "{a7}" (num.MUNMAP), "{a0}" (addr), "{a1}" (len)
		: "memory"
	};
	res
}

/// Terminates all threads in the process with `code`.
pub fn exit_group(code u8) {
	asm volatile {
		"ecall"
		:
		: "{a7}" (num.EXIT_GROUP), "{a0}" (code cast usize)
		: "memory"
	};
	for {}
}
