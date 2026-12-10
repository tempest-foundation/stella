mod std.io.fd;
import "./fs.sl";
import "./io.sl";
import "std/arch/fs.sl";
import "std/arch/io.sl";
import "std/err.sl";

/// A borrowed native descriptor. Its owner remains responsible for closing it.
pub struct Descriptor {
	/// Borrowed native handle; its owner remains responsible for closing it.
	pub handle isize
}

/// Borrows an existing native handle.
pub export fn from(handle isize) Descriptor {
	.{ handle = handle }
}

/// Returns a borrowed descriptor for standard input.
pub export fn in() Descriptor {
	from(0)
}

/// Returns a borrowed descriptor for standard output.
pub export fn out() Descriptor {
	from(1)
}

/// Returns a borrowed descriptor for standard error.
pub export fn err() Descriptor {
	from(2)
}

impl Descriptor {
	/// Reports whether this descriptor refers to a character device (terminal/TTY).
	pub export fn is_tty(self *Self) bool {
		if self.handle < 0 {
			return false;
		}
		match std.arch.fs.stat(self.handle) {
			.Ok(info) => info.kind == .CharacterDevice,
			.Err(_) => false
		}
	}
}

impl std.io.Reader for Descriptor {
	/// Reads from a borrowed descriptor and returns the byte count or an error.
	pub export fn read(self *mut Self, buffer []mut u8) std.err.Result<usize, std.err.Code> {
		if self.handle < 0 {
			return .Err(.BadFileDescriptor);
		}
		std.arch.io.read(self.handle, buffer.ptr, buffer.len)
	}
}

impl std.io.Writer for Descriptor {
	/// Writes to a borrowed descriptor and returns the byte count or an error.
	pub export fn write(self *mut Self, buffer []u8) std.err.Result<usize, std.err.Code> {
		if self.handle < 0 {
			return .Err(.BadFileDescriptor);
		}
		std.arch.io.write(self.handle, buffer.ptr, buffer.len)
	}
}
