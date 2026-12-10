mod assert;
import "std/arch/io.sl";
import "std/proc.sl";
import "types.sl";

mod out {
	/// Writes `len` bytes from `bytes` to stderr.
	pub fn all(bytes [*]u8, len usize) {
		if len == 0 {
			return;
		}
		let _ = std.arch.io.write(2, bytes, len);
	}

	/// Writes a NUL-terminated string `s` to stderr.
	pub fn cstr(s ?[*]u8) {
		if s == null {
			all(c"(null)", 6);
			return;
		}
		let p = s cast [*]u8;
		let mut len usize = 0;
		for p[len] != 0; len += 1 {}
		all(p, len);
	}

	/// Writes an unsigned integer `val` in decimal to stderr.
	pub fn uint(val types.uint) {
		let mut buf [24]u8;
		let mut v u64 = val cast u64;
		let mut pos usize = 24;
		if v == 0 {
			pos -= 1;
			buf[pos] = '0' cast u8;
		} else {
			for v > 0 {
				pos -= 1;
				buf[pos] = (('0' cast u64) + (v % 10)) cast u8;
				v /= 10;
			}
		}
		all((&buf[pos]) cast [*]u8, 24 - pos);
	}
}

/// Prints an assertion failure diagnostic to stderr and aborts the process.
$[fn.abi(c), link.name]
export fn __assert_fail(
	assertion ?[*]u8,
	file ?[*]u8,
	line types.uint,
	function ?[*]u8
) {
	out.cstr(file);
	out.all(c":", 1);
	out.uint(line);
	out.all(c": ", 2);
	out.cstr(function);
	out.all(c": Assertion `", 13);
	out.cstr(assertion);
	out.all(c"' failed.\n", 10);
	std.proc.abort();
}
