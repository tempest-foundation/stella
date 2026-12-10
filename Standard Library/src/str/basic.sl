mod std.str;

/// Reports whether two byte slices are equal.
pub export fn eq(a []u8, b []u8) bool {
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

/// Compares two byte slices lexicographically.
/// Returns a negative, zero, or positive value.
pub export fn cmp(a []u8, b []u8) i32 {
	let n usize = if a.len < b.len { a.len } else { b.len };
	for let mut i usize = 0; i < n; i += 1 {
		if a[i] != b[i] {
			return (a[i] cast i32) - (b[i] cast i32);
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

/// Copies bytes from `src` into `dst` (up to `dst.len`) and returns the number of bytes copied.
pub export fn copy(dst []mut u8, src []u8) usize {
	let n usize = if dst.len < src.len { dst.len } else { src.len };
	for let mut i usize = 0; i < n; i += 1 {
		dst[i] = src[i];
	}
	n
}
