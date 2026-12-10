mod loader.io;
import "./mem.sl";
import "loader/arch/syscall.sl";

const let STDERR_FD isize = 2;

/// Diagnostic write helpers targeting standard error.
pub mod write {
	/// Writes a byte slice to standard error.
	pub fn err(msg []u8) {
		if msg.len == 0 {
			return;
		}
		let _ = loader.arch.syscall.write(STDERR_FD, msg.ptr, msg.len);
	}

	/// Error output helpers.
	pub mod err {
		/// Writes a NUL-terminated string to standard error.
		pub fn cstr(s [*]u8) {
			let len = loader.mem.cstr.len(s);
			if len > 0 {
				let _ = loader.arch.syscall.write(STDERR_FD, s, len);
			}
		}

		/// Writes an unsigned integer in hexadecimal to standard error.
		pub fn hex(val usize) {
			let digits = "0123456789abcdef";
			let mut buf [18]u8;
			buf[0] = '0' cast u8;
			buf[1] = 'x' cast u8;
			if val == 0 {
				buf[2] = '0' cast u8;
				let _ = loader.arch.syscall.write(STDERR_FD, (&buf[0]) cast [*]u8, 3);
				return;
			}
			let mut v = val;
			let mut idx usize = 18;
			for v > 0 {
				idx -= 1;
				buf[idx] = digits[v & 0xf];
				v >>= 4;
			}
			let _ = loader.arch.syscall.write(STDERR_FD, (&buf[0]) cast [*]u8, 2);
			let _ = loader.arch.syscall.write(STDERR_FD, (&buf[idx]) cast [*]u8, 18 - idx);
		}
	}

}

/// Fatal loader error reporters that terminate the process with exit code 127.
pub mod fatal {
	/// Logs a fatal loader error and terminates the process with exit code 127.
	pub fn msg(text []u8) {
		write.err("ld-stella: fatal: ");
		write.err(text);
		write.err("\n");
		loader.arch.syscall.exit_group(127);
		for {}
	}

	/// Logs a fatal loader error with a NUL-terminated detail string and terminates.
	pub fn with_cstr(text []u8, detail [*]u8) {
		write.err("ld-stella: fatal: ");
		write.err(text);
		write.err(": ");
		write.err.cstr(detail);
		write.err("\n");
		loader.arch.syscall.exit_group(127);
		for {}
	}
}
