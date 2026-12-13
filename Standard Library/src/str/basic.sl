mod std.str;
import "./find.sl";
import "std/char/ascii/is.sl";
import "std/char/ascii/to.sl";
import "std/err.sl";
import "std/mem/allocator.sl";

/// Reports whether two byte slices are equal.
$opt.inline
pub export fn eq(a []u8, b []u8) bool {
	if a.len != b.len {
		return false;
	}
	if a.len == 0 {
		return true;
	}
	std.mem.eq(a.ptr, b.ptr, a.len)
}

/// Reports whether two byte slices are equal ignoring ASCII case.
pub export fn eq_ignore_ascii_case(a []u8, b []u8) bool {
	if a.len != b.len {
		return false;
	}
	for let mut i usize = 0; i < a.len; i += 1 {
		if std.char.ascii.to.lower(a[i]) != std.char.ascii.to.lower(b[i]) {
			return false;
		}
	}
	true
}

/// Compares two byte slices lexicographically.
/// Returns a negative, zero, or positive value.
pub export fn cmp(a []u8, b []u8) i32 {
	let n = if a.len < b.len { a.len } else { b.len };
	if n > 0 {
		let c = std.mem.cmp(a.ptr, b.ptr, n);
		if c != 0 {
			return c;
		}
	}
	if a.len < b.len {
		return -1;
	}
	if a.len > b.len {
		return 1;
	}
	0
}

/// Copies bytes from `src` into `dst` (up to `dst.len`), safely handling overlap.
/// Returns the number of bytes copied.
pub export fn copy(dst []mut u8, src []u8) usize {
	let n = if dst.len < src.len { dst.len } else { src.len };
	if n > 0 {
		std.mem.move(dst.ptr, src.ptr, n);
	}
	n
}

/// Reports whether `s` begins with `prefix`.
$opt.inline
pub export fn starts_with(s []u8, prefix []u8) bool {
	if s.len < prefix.len {
		return false;
	}
	if prefix.len == 0 {
		return true;
	}
	std.mem.eq(s.ptr, prefix.ptr, prefix.len)
}

/// Reports whether `s` ends with `suffix`.
$opt.inline
pub export fn ends_with(s []u8, suffix []u8) bool {
	if s.len < suffix.len {
		return false;
	}
	if suffix.len == 0 {
		return true;
	}
	std.mem.eq(s.ptr + (s.len - suffix.len), suffix.ptr, suffix.len)
}

/// Reports whether `s` contains `needle`.
$opt.inline
pub export fn contains(s []u8, needle []u8) bool {
	std.str.find.index(s, needle, false).is_some()
}

/// Returns `s` with leading `prefix` removed, or `None` if `s` does not start with `prefix`.
$opt.inline
pub export fn strip_prefix(s []u8, prefix []u8) std.err.Option<[]u8> {
	if !starts_with(s, prefix) {
		return .None;
	}
	.Some(s[prefix.len..])
}

/// Returns `s` with trailing `suffix` removed, or `None` if `s` does not end with `suffix`.
$opt.inline
pub export fn strip_suffix(s []u8, suffix []u8) std.err.Option<[]u8> {
	if !ends_with(s, suffix) {
		return .None;
	}
	.Some(s[0 .. s.len - suffix.len])
}

/// ASCII whitespace trimming helpers.
pub mod trim {
	/// Removes leading ASCII whitespace from `s`.
	pub export fn start(s []u8) []u8 {
		let mut i usize = 0;
		for i < s.len && std.char.ascii.is.space(s[i]) {
			i += 1;
		}
		s[i..]
	}

	/// Removes trailing ASCII whitespace from `s`.
	pub export fn end(s []u8) []u8 {
		let mut n = s.len;
		for n > 0 && std.char.ascii.is.space(s[n - 1]) {
			n -= 1;
		}
		s[0..n]
	}

	/// Removes leading and trailing ASCII whitespace from `s`.
	pub export fn both(s []u8) []u8 {
		end(start(s))
	}
}

/// Zero-allocation slice splitting iterators.
pub mod split {
	/// Iterator yielding subslices separated by a single byte delimiter.
	pub struct ByteIter {
		rest []u8,
		sep u8,
		done bool
	}

	impl ByteIter {
		/// Returns the next segment, or `None` when exhausted.
		pub export fn next(self *mut Self) std.err.Option<[]u8> {
			if self.done {
				return .None;
			}
			match std.str.find.byte.index(self.rest, self.sep) {
				.Some(pos) => {
					let part = self.rest[0..pos];
					self.rest = self.rest[pos + 1 ..];
					.Some(part)
				}
				.None => {
					self.done = true;
					.Some(self.rest)
				}
			}
		}
	}

	/// Iterator yielding subslices separated by a byte-slice delimiter.
	pub struct SliceIter {
		rest []u8,
		sep []u8,
		done bool
	}

	impl SliceIter {
		/// Returns the next segment, or `None` when exhausted.
		pub export fn next(self *mut Self) std.err.Option<[]u8> {
			if self.done {
				return .None;
			}
			if self.sep.len == 0 {
				self.done = true;
				return .Some(self.rest);
			}
			match std.str.find.index(self.rest, self.sep, false) {
				.Some(pos) => {
					let part = self.rest[0..pos];
					self.rest = self.rest[pos + self.sep.len ..];
					.Some(part)
				}
				.None => {
					self.done = true;
					.Some(self.rest)
				}
			}
		}
	}

	/// Iterator yielding lines terminated by `\n` or `\r\n`.
	pub struct LinesIter {
		rest []u8
	}

	impl LinesIter {
		/// Returns the next line (without its line ending), or `None` when exhausted.
		pub export fn next(self *mut Self) std.err.Option<[]u8> {
			if self.rest.len == 0 {
				return .None;
			}
			match std.str.find.byte.index(self.rest, '\n') {
				.Some(pos) => {
					let end = if pos > 0 && self.rest[pos - 1] == '\r' { pos - 1 } else { pos };
					let line = self.rest[0..end];
					self.rest = self.rest[pos + 1 ..];
					.Some(line)
				}
				.None => {
					let line = self.rest;
					self.rest = self.rest[self.rest.len..];
					.Some(line)
				}
			}
		}
	}

	/// Splits `s` on every occurrence of byte `sep`.
	$opt.inline
	pub export fn byte(s []u8, sep u8) ByteIter {
		.{ rest = s, sep = sep, done = false }
	}

	/// Splits `s` on every occurrence of delimiter slice `sep`.
	$opt.inline
	pub export fn by(s []u8, sep []u8) SliceIter {
		.{ rest = s, sep = sep, done = false }
	}

	/// Splits `s` into lines delimited by `\n` or `\r\n`.
	$opt.inline
	pub export fn lines(s []u8) LinesIter {
		.{ rest = s }
	}
}
