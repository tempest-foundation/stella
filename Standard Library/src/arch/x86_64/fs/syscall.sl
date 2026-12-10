mod std.arch.fs;

/// Contains Linux syscall numbers for filesystem operations.
pub mod number {
	/// Linux syscall number for opening a file.
	pub export const let OPEN u64 = 2;
	/// Linux syscall number for changing a file offset.
	pub export const let SEEK u64 = 8;
	/// Linux syscall number for synchronizing file data and metadata.
	pub export const let SYNC u64 = 74;
	/// Linux syscall number for retrieving metadata from an open file.
	pub export const let FSTAT u64 = 5;
	/// Linux syscall number for retrieving metadata from a path.
	pub export const let STAT_PATH u64 = 262;
	/// Linux syscall number for creating a directory.
	pub export const let MKDIR u64 = 83;
	/// Linux syscall number for removing a path relative to a handle.
	pub export const let UNLINKAT u64 = 263;
	/// Linux syscall number for renaming a path.
	pub export const let RENAME u64 = 82;
	/// Linux syscall number for reading directory entries.
	pub export const let GETDENTS u64 = 217;
	/// Linux syscall number for retrieving the current directory.
	pub export const let GETCWD u64 = 79;
	/// Linux syscall number for advisory file locking.
	pub export const let FLOCK u64 = 73;
	/// Linux syscall number for opening a path relative to a directory fd.
	pub export const let OPENAT u64 = 257;
	/// Linux syscall number for creating a directory relative to a directory fd.
	pub export const let MKDIRAT u64 = 258;
	/// Linux syscall number for renaming a path relative to directory fds.
	pub export const let RENAMEAT u64 = 264;
	/// Linux syscall number for hardened path resolution relative to a directory fd.
	pub export const let OPENAT2 u64 = 437;
}

/// Provides raw Linux system call wrappers for filesystem operations.
pub mod syscall {
	const let AT_FDCWD i32 = -100;

	/// Opens a path with the requested flags and permissions.
	pub export fn open(path [*]u8, flags u32, permissions u32) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.OPEN),
			"{rdi}" (path), "{rsi}" (flags),
			"{rdx}" (permissions)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Changes a descriptor’s file offset and returns the raw syscall result.
	pub export fn seek(handle isize, offset i64, whence u32) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.SEEK),
			"{rdi}" (handle), "{rsi}" (offset),
			"{rdx}" (whence)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Synchronizes a descriptor and returns the raw syscall result.
	pub export fn sync(handle isize) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.SYNC),
			"{rdi}" (handle)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Writes raw metadata for an open file to the supplied buffer.
	pub export fn fstat(handle isize, buffer *mut u8) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.FSTAT),
			"{rdi}" (handle), "{rsi}" (buffer)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Writes raw metadata for a path to the supplied buffer.
	pub export fn stat_path(path [*]u8, buffer *mut u8, flags u32) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.STAT_PATH),
			"{rdi}" (AT_FDCWD),
			"{rsi}" (path),
			"{rdx}" (buffer), "{r10}" (flags)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Creates a directory and returns the raw syscall result.
	pub export fn mkdir(path [*]u8, permissions u32) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.MKDIR),
			"{rdi}" (path), "{rsi}" (permissions)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Removes a path and returns the raw syscall result.
	pub export fn unlinkat(path [*]u8, flags u32) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.UNLINKAT),
			"{rdi}" (AT_FDCWD),
			"{rsi}" (path),
			"{rdx}" (flags)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Renames a path and returns the raw syscall result.
	pub export fn rename(old_path [*]u8, new_path [*]u8) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.RENAME),
			"{rdi}" (old_path), "{rsi}" (new_path)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Reads directory records into the supplied buffer.
	pub export fn getdents(handle isize, buffer *mut u8, capacity usize) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.GETDENTS),
			"{rdi}" (handle), "{rsi}" (buffer),
			"{rdx}" (capacity)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Writes the current path into the supplied buffer.
	pub export fn getcwd(buffer *mut u8, capacity usize) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.GETCWD),
			"{rdi}" (buffer), "{rsi}" (capacity)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Applies or removes an advisory lock on `handle`.
	pub export fn flock(handle isize, operation i32) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.FLOCK),
			"{rdi}" (handle), "{rsi}" (operation)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Opens a path relative to `dir_fd`.
	pub export fn openat(dir_fd isize, path [*]u8, flags u32, permissions u32) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.OPENAT),
			"{rdi}" (dir_fd), "{rsi}" (path),
			"{rdx}" (flags), "{r10}" (permissions)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Opens a path relative to `dir_fd` using `open_how`.
	pub export fn openat2(dir_fd isize, path [*]u8, how *u8, size usize) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.OPENAT2),
			"{rdi}" (dir_fd), "{rsi}" (path),
			"{rdx}" (how), "{r10}" (size)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Creates a directory relative to `dir_fd`.
	pub export fn mkdirat(dir_fd isize, path [*]u8, permissions u32) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.MKDIRAT),
			"{rdi}" (dir_fd), "{rsi}" (path),
			"{rdx}" (permissions)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Removes a path relative to `dir_fd`.
	pub export fn unlinkat_dir(dir_fd isize, path [*]u8, flags u32) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.UNLINKAT),
			"{rdi}" (dir_fd), "{rsi}" (path),
			"{rdx}" (flags)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Renames a path relative to `old_dir_fd` and `new_dir_fd`.
	pub export fn renameat(
		old_dir_fd isize,
		old_path [*]u8,
		new_dir_fd isize,
		new_path [*]u8
	) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.fs.number.RENAMEAT),
			"{rdi}" (old_dir_fd), "{rsi}" (old_path),
			"{rdx}" (new_dir_fd), "{r10}" (new_path)
			: "rcx", "r11", "memory"
		};
		result
	}
}
