mod std.arch.fs;

/// Contains Linux syscall numbers for filesystem operations.
pub mod number {
	/// Linux syscall number for opening a path relative to a directory.
	pub export const let OPENAT u64 = 56;
	/// Linux syscall number for changing a file offset.
	pub export const let LSEEK u64 = 62;
	/// Linux syscall number for synchronizing file data and metadata.
	pub export const let FSYNC u64 = 82;
	/// Linux syscall number for retrieving metadata from an open file.
	pub export const let FSTAT u64 = 80;
	/// Linux syscall number for retrieving metadata from a path.
	pub export const let NEWFSTATAT u64 = 79;
	/// Linux syscall number for creating a directory relative to a handle.
	pub export const let MKDIRAT u64 = 34;
	/// Linux syscall number for removing a path relative to a handle.
	pub export const let UNLINKAT u64 = 35;
	/// Linux syscall number for renaming a path relative to directory handles.
	pub export const let RENAMEAT2 u64 = 276;
	/// Linux syscall number for reading directory entries.
	pub export const let GETDENTS64 u64 = 61;
	/// Linux syscall number for retrieving the current directory.
	pub export const let GETCWD u64 = 17;
}

/// Provides raw Linux system call wrappers for filesystem operations.
pub mod syscall {
	const let AT_FDCWD i32 = -100;

	/// Opens a path with the requested flags and permissions.
	pub export fn open(path [*]u8, flags u32, permissions u32) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.fs.number.OPENAT),
			"{x0}" (AT_FDCWD cast isize), "{x1}" (path),
			"{x2}" (flags cast usize),
			"{x3}" (permissions cast usize)
			: "memory"
		};
		result
	}

	/// Changes a descriptor’s file offset and returns the raw syscall result.
	pub export fn seek(handle isize, offset i64, whence u32) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.fs.number.LSEEK),
			"{x0}" (handle), "{x1}" (offset),
			"{x2}" (whence cast usize)
			: "memory"
		};
		result
	}

	/// Synchronizes a descriptor and returns the raw syscall result.
	pub export fn sync(handle isize) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.fs.number.FSYNC),
			"{x0}" (handle)
			: "memory"
		};
		result
	}

	/// Writes raw metadata for an open file to the supplied buffer.
	pub export fn fstat(handle isize, buffer *mut u8) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.fs.number.FSTAT),
			"{x0}" (handle), "{x1}" (buffer)
			: "memory"
		};
		result
	}

	/// Writes raw metadata for a path to the supplied buffer.
	pub export fn stat_path(path [*]u8, buffer *mut u8, flags u32) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.fs.number.NEWFSTATAT),
			"{x0}" (AT_FDCWD cast isize),
			"{x1}" (path),
			"{x2}" (buffer), "{x3}" (flags cast usize)
			: "memory"
		};
		result
	}

	/// Creates a directory and returns the raw syscall result.
	pub export fn mkdir(path [*]u8, permissions u32) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.fs.number.MKDIRAT),
			"{x0}" (AT_FDCWD cast isize), "{x1}" (path),
			"{x2}" (permissions cast usize)
			: "memory"
		};
		result
	}

	/// Removes a path and returns the raw syscall result.
	pub export fn unlinkat(path [*]u8, flags u32) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.fs.number.UNLINKAT),
			"{x0}" (AT_FDCWD cast isize),
			"{x1}" (path),
			"{x2}" (flags cast usize)
			: "memory"
		};
		result
	}

	/// Renames a path and returns the raw syscall result.
	pub export fn rename(old_path [*]u8, new_path [*]u8) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.fs.number.RENAMEAT2),
			"{x0}" (AT_FDCWD cast isize), "{x1}" (old_path),
			"{x2}" (AT_FDCWD cast isize), "{x3}" (new_path),
			"{x4}" (0)
			: "memory"
		};
		result
	}

	/// Reads directory records into the supplied buffer.
	pub export fn getdents(handle isize, buffer *mut u8, capacity usize) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.fs.number.GETDENTS64),
			"{x0}" (handle), "{x1}" (buffer),
			"{x2}" (capacity)
			: "memory"
		};
		result
	}

	/// Writes the current path into the supplied buffer.
	pub export fn getcwd(buffer *mut u8, capacity usize) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.fs.number.GETCWD),
			"{x0}" (buffer), "{x1}" (capacity)
			: "memory"
		};
		result
	}
}
