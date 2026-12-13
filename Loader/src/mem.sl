mod loader.mem;

/// Copies `len` bytes from `src` to `dst`. Regions must not overlap.
pub fn copy(dst [*]mut u8, src [*]u8, len usize) {
	for let mut i usize = 0; i < len; i += 1 {
		dst[i] = src[i];
	}
}

/// Fills `len` bytes at `dst` with `val`.
pub fn set(dst [*]mut u8, val u8, len usize) {
	for let mut i usize = 0; i < len; i += 1 {
		dst[i] = val;
	}
}

/// NUL-terminated C-string helpers.
pub mod cstr {
	/// Returns the byte length of a NUL-terminated C string.
	pub fn len(s [*]u8) usize {
		let mut i usize = 0;
		for s[i] != 0; i += 1 {}
		i
	}

	/// Returns `true` if two NUL-terminated strings are byte-identical.
	pub fn eq(a [*]u8, b [*]u8) bool {
		let mut i usize = 0;
		for {
			let ca = a[i];
			let cb = b[i];
			if ca != cb {
				return false;
			}
			if ca == 0 {
				return true;
			}
			i += 1;
		}
	}

	/// Returns `true` if `s` contains `'/'`.
	pub fn has_slash(s [*]u8) bool {
		for let mut i usize = 0; s[i] != 0; i += 1 {
			if s[i] == ('/' cast u8) {
				return true;
			}
		}
		false
	}
}

/// Returns `true` if `s` starts with `prefix`.
pub fn starts_with(s []u8, prefix []u8) bool {
	if s.len < prefix.len {
		return false;
	}
	for let mut i usize = 0; i < prefix.len; i += 1 {
		if s[i] != prefix[i] {
			return false;
		}
	}
	true
}

/// Returns `true` if two byte slices are equal.
pub fn slice_eq(a []u8, b []u8) bool {
	if a.len != b.len {
		return false;
	}
	for let mut i usize = 0; i < a.len; i += 1 {
		if a[i] != b[i] {
			return false;
		}
	}
	true
}

/// Power-of-two alignment helpers.
pub mod align {
	/// Rounds `val` down to a multiple of `align` (power of two).
	pub fn down(val usize, align usize) usize {
		val & ~(align - 1)
	}

	/// Rounds `val` up to a multiple of `align` (power of two).
	pub fn up(val usize, align usize) usize {
		(val + align - 1) & ~(align - 1)
	}

	/// Returns `align` if it is a non-zero power of two, otherwise `1`.
	pub fn or_one(align usize) usize {
		if align == 0 || (align & (align - 1)) != 0 {
			return 1;
		}
		align
	}
}

/// Returns the directory slice of `path` (up to the last `'/'`, or `"."` if none).
pub fn dirname(path []u8) []u8 {
	let mut last_slash isize = -1;
	for let mut i usize = 0; i < path.len; i += 1 {
		if path[i] == ('/' cast u8) {
			last_slash = i cast isize;
		}
	}
	if last_slash < 0 {
		return ".";
	}
	if last_slash == 0 {
		return "/";
	}
	path[0..(last_slash cast usize)]
}

/// Read-only raw pointer helpers.
pub mod at {
	/// Converts a non-zero address to a typed single-item pointer.
	pub fn ptr<T>(addr usize) *T {
		let p = addr cast ?*T;
		if p == null {
			unreachable;
		}
		p
	}

	/// Converts a non-zero address to a typed multi-item pointer.
	pub fn many<T>(addr usize) [*]T {
		let p = addr cast ?[*]T;
		if p == null {
			unreachable;
		}
		p
	}
}

/// Mutable raw pointer helpers.
pub mod mut_ptr {
	/// Converts a non-zero address to a mutable typed single-item pointer.
	pub fn at<T>(addr usize) *mut T {
		let p = addr cast ?*mut T;
		if p == null {
			unreachable;
		}
		p
	}

	/// Converts a non-zero address to a mutable typed multi-item pointer.
	pub fn many_at<T>(addr usize) [*]mut T {
		let p = addr cast ?[*]mut T;
		if p == null {
			unreachable;
		}
		p
	}
}
