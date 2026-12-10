mod string.cmp;
import "../types.sl";
import "std/mem/allocator.sl";
import "std/str/basic.sl";
import "std/str/c.sl";

/// Computes the length of the NUL-terminated string `s`.
$[fn.abi(c), link.name]
export fn strlen(s [*]u8) types.size_t {
	std.str.c.len(s)
}

/// Computes the length of `s`, scanning at most `maxlen` bytes.
$[fn.abi(c), link.name]
pub export fn strnlen(s ?[*]u8, maxlen types.size_t) types.size_t {
	if s == null {
		return 0;
	}
	let mut i usize = 0;
	for i < maxlen && s[i] != 0; i += 1 {}
	i
}

/// Computes the length of `s` up to `strsz`, returning `0` if `s` is `null`.
$[fn.abi(c), link.name]
export fn strnlen_s(s ?[*]u8, strsz types.size_t) types.size_t {
	strnlen(s, strsz)
}

/// Lexicographically compares two NUL-terminated strings.
$[fn.abi(c), link.name]
export fn strcmp(s1 [*]u8, s2 [*]u8) types.int {
	std.str.cmp(std.str.c.from(s1), std.str.c.from(s2))
}

/// Lexicographically compares at most `n` bytes of two strings.
$[fn.abi(c), link.name]
export fn strncmp(s1 [*]u8, s2 [*]u8, n types.size_t) types.int {
	let len1 = strnlen(s1, n);
	let len2 = strnlen(s2, n);
	std.str.cmp(s1[0..len1], s2[0..len2])
}

/// Compares two strings using the current (C/POSIX) locale.
$[fn.abi(c), link.name]
export fn strcoll(s1 [*]u8, s2 [*]u8) types.int {
	strcmp(s1, s2)
}

/// Transforms `src` into `dst` (at most `n` bytes) and returns `strlen(src)`.
$[fn.abi(c), link.name]
export fn strxfrm(dst ?[*]mut u8, src [*]u8, n types.size_t) types.size_t {
	let len = std.str.c.len(src);
	if dst != null && len < n {
		std.mem.copy(dst cast _, src, len + 1);
	}
	len
}
