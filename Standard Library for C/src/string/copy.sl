mod string.copy;
import "../types.sl";
import "./cmp.sl";
import "std/mem/allocator.sl";
import "std/str/c.sl";

$[fn.abi(c), link.name]
extern fn malloc(size types.size_t) ?*mut opaque;

/// Copies the NUL-terminated string `src` into `dst`.
$[fn.abi(c), link.name]
export fn strcpy(dst [*]mut u8, src [*]u8) [*]mut u8 {
	let n = std.str.c.len(src);
	std.mem.copy(dst, src, n + 1);
	dst
}

/// Copies up to `n` bytes from `src` into `dst`, padding with NUL bytes.
$[fn.abi(c), link.name]
export fn strncpy(dst [*]mut u8, src [*]u8, n types.size_t) [*]mut u8 {
	let slen = string.cmp.strnlen(src, n);
	if slen > 0 {
		std.mem.copy(dst, src, slen);
	}
	if slen < n {
		std.mem.set((&dst[slen]) cast _, 0, n - slen);
	}
	dst
}

/// Copies `src` to `dst` including NUL and returns a pointer to the NUL byte.
$[fn.abi(c), link.name]
export fn stpcpy(dst [*]mut u8, src [*]u8) [*]mut u8 {
	let n = std.str.c.len(src);
	std.mem.copy(dst, src, n + 1);
	(&dst[n]) cast _
}

/// Copies up to `n` bytes from `src` to `dst`, padding with NULs, and returns end pointer.
$[fn.abi(c), link.name]
export fn stpncpy(dst [*]mut u8, src [*]u8, n types.size_t) [*]mut u8 {
	let slen = string.cmp.strnlen(src, n);
	if slen > 0 {
		std.mem.copy(dst, src, slen);
	}
	if slen < n {
		std.mem.set((&dst[slen]) cast _, 0, n - slen);
	}
	(&dst[slen]) cast _
}

/// Appends the NUL-terminated string `src` onto `dst`.
$[fn.abi(c), link.name]
export fn strcat(dst [*]mut u8, src [*]u8) [*]mut u8 {
	let off = std.str.c.len(dst);
	let n = std.str.c.len(src);
	std.mem.copy((&dst[off]) cast _, src, n + 1);
	dst
}

/// Appends at most `n` bytes from `src` onto `dst` and NUL-terminates.
$[fn.abi(c), link.name]
export fn strncat(dst [*]mut u8, src [*]u8, n types.size_t) [*]mut u8 {
	let off = std.str.c.len(dst);
	let slen = string.cmp.strnlen(src, n);
	if slen > 0 {
		std.mem.copy((&dst[off]) cast _, src, slen);
	}
	dst[off + slen] = 0;
	dst
}

fn dup_n(s [*]u8, len usize) ?[*]mut u8 {
	let raw = malloc(len + 1);
	if raw == null {
		return null;
	}
	let dst = raw cast [*]mut u8;
	if len > 0 {
		std.mem.copy(dst, s, len);
	}
	dst[len] = 0;
	dst
}

/// Returns a newly allocated duplicate of the NUL-terminated string `s`.
$[fn.abi(c), link.name]
export fn strdup(s [*]u8) ?[*]mut u8 {
	dup_n(s, std.str.c.len(s))
}

/// Returns a newly allocated duplicate of at most `n` bytes of `s`.
$[fn.abi(c), link.name]
export fn strndup(s [*]u8, n types.size_t) ?[*]mut u8 {
	dup_n(s, string.cmp.strnlen(s, n))
}
