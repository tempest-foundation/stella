mod std.str.c;
import "std/err.sl";
import "std/mem.sl";
import "std/mem/allocator.sl";

/// Returns the length of a NUL-terminated C string.
pub export fn len(s ?[*]u8) usize {
	if s == null {
		return 0;
	}
	let mut i usize = 0;
	for s[i] != 0; i += 1 {}
	i
}

/// Converts a byte slice into a NUL-terminated C string.
pub fn to<A std.mem.Allocator>(alloc *mut A, s []u8) std.err.Result<[*]mut u8, std.err.Code> {
	let raw = std.err.try!(alloc.alloc(s.len + 1, 1));
	let buf [*]mut u8 = raw cast [*]mut u8;
	if s.len > 0 {
		std.mem.copy(buf, s.ptr, s.len);
	}
	buf[s.len] = 0;
	.Ok(buf)
}

/// Wraps a NUL-terminated C string as a byte slice (excluding the NUL byte).
pub export fn from(s ?[*]u8) []u8 {
	if s == null {
		return [];
	}
	s[0..len(s)]
}
