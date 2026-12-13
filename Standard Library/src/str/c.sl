mod std.str.c;
import "./find.sl";
import "std/err.sl";
import "std/mem/allocator.sl";

mod word {
	pub const let SIZE usize = @of.size(usize);
	pub const let MASK usize = SIZE - 1;
	pub const let ONES usize = std.mem.MAX_USIZE / 255;
	pub const let HIGHS usize = ONES * 128;
}

$[opt.inline, fn.pure]
fn has_zero_byte(w usize) bool {
	((w -% word.ONES) & ~w & word.HIGHS) != 0
}

/// Returns the length of a NUL-terminated C string.
pub export fn len(s ?[*]u8) usize {
	if s == null {
		return 0;
	}
	let mut i usize = 0;
	let base usize = s cast _;
	let lead = (word.SIZE - (base & word.MASK)) & word.MASK;
	for i < lead {
		if s[i] == 0 {
			return i;
		}
		i += 1;
	}
	// Aligned word reads never cross a page boundary, so reading ahead is safe.
	let wp [*]usize = (s + i) cast _;
	let mut w usize = 0;
	for {
		if has_zero_byte(wp[w]) {
			let off = i + w * word.SIZE;
			for let mut k usize = 0; k < word.SIZE; k += 1 {
				if s[off + k] == 0 {
					return off + k;
				}
			}
		}
		w += 1;
	}
}

/// Returns the length of a NUL-terminated C string, inspecting at most `max_len` bytes.
pub export fn len_bounded(s ?[*]u8, max_len usize) usize {
	if s == null || max_len == 0 {
		return 0;
	}
	std.str.find.byte.index(s[0..max_len], 0).unwrap_or(max_len)
}

/// Reports whether two nullable NUL-terminated C strings are equal.
pub export fn eq(a ?[*]u8, b ?[*]u8) bool {
	if a == null && b == null {
		return true;
	}
	if a == null || b == null {
		return false;
	}
	let la = len(a);
	let lb = len(b);
	if la != lb {
		return false;
	}
	if la == 0 {
		return true;
	}
	std.mem.eq(a, b, la)
}

/// Converts a byte slice into a newly allocated NUL-terminated C string.
/// Returns `InvalidArgument` if `s` contains an interior NUL byte.
pub fn to<A std.mem.Allocator>(alloc *mut A, s []u8) std.err.Result<[*]mut u8, std.err.Code> {
	if s.len == std.mem.MAX_USIZE {
		return .Err(.CannotAllocateMemory);
	}
	if std.str.find.byte.index(s, 0).is_some() {
		return .Err(.InvalidArgument);
	}
	let raw = std.err.try!(alloc.alloc(s.len + 1, 1));
	let buf [*]mut u8 = raw cast _;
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
