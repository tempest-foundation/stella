mod std.arch.io;
import "./code.sl";
import "std/err.sl";

/// Maps a Linux syscall result to the portable error code type.
pub export fn portable_error(result isize) std.err.Code {
	if result >= 0 {
		return .Success;
	}
	let native = -result;
	if native > 255 {
		return .Unknown;
	}
	std.arch.err.to_portable((native cast u8) cast _)
}

/// Reports whether a Linux syscall result indicates interruption.
pub export fn was_interrupted(result isize) bool {
	result == -(4 cast isize)
}

/// Closes a Linux descriptor.
pub export fn close(handle isize) std.err.Code {
	let result = std.arch.io.syscall.close(handle);
	// Linux releases the descriptor even when close(2) reports EINTR.
	if was_interrupted(result) {
		return .Success;
	}
	portable_error(result)
}

/// Reads bytes from a Linux descriptor.
pub export fn read(
	handle isize,
	buffer [*]mut u8,
	capacity usize
) std.err.Result<usize, std.err.Code> {
	let mut result = std.arch.io.syscall.read(handle, buffer, capacity);
	for was_interrupted(result) {
		result = std.arch.io.syscall.read(handle, buffer, capacity);
	}
	if result >= 0 {
		return .Ok(result cast _);
	}
	.Err(portable_error(result))
}

/// Writes bytes to a Linux descriptor.
pub export fn write(handle isize, buffer [*]u8, length usize) std.err.Result<usize, std.err.Code> {
	let mut result = std.arch.io.syscall.write(handle, buffer, length);
	for was_interrupted(result) {
		result = std.arch.io.syscall.write(handle, buffer, length);
	}
	if result >= 0 {
		return .Ok(result cast usize);
	}
	.Err(portable_error(result))
}

/// Creates a unidirectional pipe, storing `[read_fd, write_fd]` in `fds`.
pub export fn pipe(fds *mut [2]i32) std.err.Code {
	let result = std.arch.io.syscall.pipe2(fds, 0);
	portable_error(result)
}

/// Contains Linux syscall numbers for file descriptor operations.
pub mod number {
	/// Linux syscall number for closing a file descriptor.
	pub export const let CLOSE u64 = 57;
	/// Linux syscall number for reading from a file descriptor.
	pub export const let READ u64 = 63;
	/// Linux syscall number for writing to a file descriptor.
	pub export const let WRITE u64 = 64;
	/// Linux syscall number for creating a pipe.
	pub export const let PIPE2 u64 = 59;
}

/// Provides raw Linux system call wrappers for file descriptors.
pub mod syscall {
	/// Closes a descriptor and returns the raw syscall result.
	pub export fn close(handle isize) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.io.number.CLOSE),
			"{x0}" (handle)
			: "memory"
		};
		result
	}

	/// Reads up to the requested capacity and returns the byte count or error.
	pub export fn read(handle isize, buffer [*]mut u8, capacity usize) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.io.number.READ),
			"{x0}" (handle), "{x1}" (buffer),
			"{x2}" (capacity)
			: "memory"
		};
		result
	}

	/// Writes up to the requested length and returns the byte count or error.
	pub export fn write(handle isize, buffer [*]u8, length usize) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.io.number.WRITE),
			"{x0}" (handle), "{x1}" (buffer),
			"{x2}" (length)
			: "memory"
		};
		result
	}

	/// Creates a pipe with `flags` and stores descriptors in `fds`.
	pub export fn pipe2(fds *mut [2]i32, flags u32) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.io.number.PIPE2),
			"{x0}" (fds), "{x1}" (flags)
			: "memory"
		};
		result
	}
}
