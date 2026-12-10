mod string.mem;
import "../types.sl";
import "std/mem/allocator.sl";
import "std/str/basic.sl";
import "std/str/find.sl";

/// Copies `n` bytes from `src` to non-overlapping `dst`.
$[fn.abi(c), link.name]
export fn memcpy(dst *mut opaque, src *opaque, n types.size_t) *mut opaque {
	if n > 0 {
		std.mem.copy(dst cast _, src cast _, n);
	}
	dst
}

/// Copies `n` bytes from `src` to `dst` and returns a pointer past the last byte written.
$[fn.abi(c), link.name]
export fn mempcpy(dst *mut opaque, src *opaque, n types.size_t) *mut opaque {
	if n > 0 {
		std.mem.copy(dst cast _, src cast _, n);
	}
	(&((dst cast [*]mut u8)[n])) cast _
}

/// Copies up to `n` bytes from `src` to `dst`, stopping after byte `c` is copied.
$[fn.abi(c), link.name]
export fn memccpy(dst *mut opaque, src *opaque, c types.int, n types.size_t) ?*mut opaque {
	let target = c cast u8;
	let d = dst cast [*]mut u8;
	let s = src cast [*]u8;
	let mut i usize = 0;
	for i < n; i += 1 {
		let b = s[i];
		d[i] = b;
		if b == target {
			return (&d[i + 1]) cast _;
		}
	}
	null
}

/// Copies `n` bytes from `src` to `dst`, handling overlap safely.
$[fn.abi(c), link.name]
export fn memmove(dst *mut opaque, src *opaque, n types.size_t) *mut opaque {
	if n > 0 {
		std.mem.move(dst cast _, src cast _, n);
	}
	dst
}

/// Fills `n` bytes of `s` with the byte value `c`.
$[fn.abi(c), link.name]
export fn memset(s *mut opaque, c types.int, n types.size_t) *mut opaque {
	if n > 0 {
		std.mem.set(s cast _, c cast _, n);
	}
	s
}

/// Fills `n` bytes of `s` with `c` without dead-store elimination.
$[fn.abi(c), link.name]
export fn memset_explicit(s *mut opaque, c types.int, n types.size_t) *mut opaque {
	memset(s, c, n)
}

/// Compares the first `n` bytes of `s1` and `s2`.
$[fn.abi(c), link.name]
export fn memcmp(s1 *opaque, s2 *opaque, n types.size_t) types.int {
	if n == 0 {
		return 0;
	}
	std.str.cmp((s1 cast [*]u8)[0..n], (s2 cast [*]u8)[0..n])
}

/// Scans the initial `n` bytes of `s` for the first instance of `c`.
$[fn.abi(c), link.name]
export fn memchr(s *opaque, c types.int, n types.size_t) ?*mut opaque {
	if n == 0 {
		return null;
	}
	let mut needle [1]u8 = [c cast _];
	match std.str.find.substring((s cast [*]u8)[0..n], needle[..], false) {
		.Some(found) => return (found.ptr mutcast) cast _,
		.None => {}
	}
	null
}
