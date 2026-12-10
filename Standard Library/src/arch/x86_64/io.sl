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
	pub export const let CLOSE u64 = 3;
	/// Linux syscall number for reading from a file descriptor.
	pub export const let READ u64 = 0;
	/// Linux syscall number for writing to a file descriptor.
	pub export const let WRITE u64 = 1;
	/// Linux syscall number for creating a pipe.
	pub export const let PIPE2 u64 = 293;
}

/// Provides raw Linux system call wrappers for file descriptors.
pub mod syscall {
	/// Closes a descriptor and returns the raw syscall result.
	pub export fn close(handle isize) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.io.number.CLOSE),
			"{rdi}" (handle)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Reads up to the requested capacity and returns the byte count or error.
	pub export fn read(handle isize, buffer [*]mut u8, capacity usize) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.io.number.READ),
			"{rdi}" (handle), "{rsi}" (buffer),
			"{rdx}" (capacity)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Writes up to the requested length and returns the byte count or error.
	pub export fn write(handle isize, buffer [*]u8, length usize) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.io.number.WRITE),
			"{rdi}" (handle), "{rsi}" (buffer),
			"{rdx}" (length)
			: "rcx", "r11", "memory"
		};
		result
	}

	/// Creates a pipe with `flags` and stores descriptors in `fds`.
	pub export fn pipe2(fds *mut [2]i32, flags u32) isize {
		let mut result isize = 0;
		asm volatile {
			"syscall"
			: "=rax" (result)
			: "{rax}" (std.arch.io.number.PIPE2),
			"{rdi}" (fds), "{rsi}" (flags)
			: "rcx", "r11", "memory"
		};
		result
	}
}

/// Byte-sized x86 I/O port operations.
pub mod byte {
	/// Writes an 8-bit value to an x86 I/O port.
	pub export fn out(port u16, val u8) {
		asm volatile {
			"outb %al, %dx"
			:
			: "{ax}" (val), "{dx}" (port)
		};
	}

	/// Reads an 8-bit value from an x86 I/O port.
	pub export fn in(port u16) u8 {
		let mut ret u8 = 0;
		asm volatile {
			"inb %dx, %al"
			: "={ax}" (ret)
			: "{dx}" (port)
		};
		ret
	}
}

/// Word-sized (16-bit) x86 I/O port operations.
pub mod word {
	/// Writes a 16-bit value to an x86 I/O port.
	pub export fn out(port u16, val u16) {
		asm volatile {
			"outw %ax, %dx"
			:
			: "{ax}" (val), "{dx}" (port)
		};
	}

	/// Reads a 16-bit value from an x86 I/O port.
	pub export fn in(port u16) u16 {
		let mut ret u16 = 0;
		asm volatile {
			"inw %dx, %ax"
			: "={ax}" (ret)
			: "{dx}" (port)
		};
		ret
	}
}

/// Double-word-sized (32-bit) x86 I/O port operations.
pub mod dword {
	/// Writes a 32-bit value to an x86 I/O port.
	pub export fn out(port u16, val u32) {
		asm volatile {
			"outl %eax, %dx"
			:
			: "{eax}" (val), "{dx}" (port)
		};
	}

	/// Reads a 32-bit value from an x86 I/O port.
	pub export fn in(port u16) u32 {
		let mut ret u32 = 0;
		asm volatile {
			"inl %dx, %eax"
			: "={eax}" (ret)
			: "{dx}" (port)
		};
		ret
	}
}
