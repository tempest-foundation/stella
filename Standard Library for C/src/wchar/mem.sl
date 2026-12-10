mod wchar.mem;
import "../types.sl";
import "std/mem/allocator.sl";

const let WCHAR_BYTES usize = @of.size(types.wchar_t);

/// Copies `n` wide characters from `src` to non-overlapping `dst`.
$[fn.abi(c), link.name]
export fn wmemcpy(
	dst [*]mut types.wchar_t,
	src [*]types.wchar_t,
	n types.size_t
) [*]mut types.wchar_t {
	if n > 0 {
		std.mem.copy(dst cast _, src cast _, n * WCHAR_BYTES);
	}
	dst
}

/// Copies `n` wide characters from `src` to `dst`, handling overlap safely.
$[fn.abi(c), link.name]
export fn wmemmove(
	dst [*]mut types.wchar_t,
	src [*]types.wchar_t,
	n types.size_t
) [*]mut types.wchar_t {
	if n > 0 {
		std.mem.move(dst cast _, src cast _, n * WCHAR_BYTES);
	}
	dst
}

/// Fills `n` wide characters of `s` with `c`.
$[fn.abi(c), link.name]
export fn wmemset(s [*]mut types.wchar_t, c types.wchar_t, n types.size_t) [*]mut types.wchar_t {
	let mut i usize = 0;
	for i < n; i += 1 {
		s[i] = c;
	}
	s
}

/// Compares the first `n` wide characters of `s1` and `s2`.
$[fn.abi(c), link.name]
export fn wmemcmp(s1 [*]types.wchar_t, s2 [*]types.wchar_t, n types.size_t) types.int {
	let mut i usize = 0;
	for i < n; i += 1 {
		if s1[i] != s2[i] {
			return if s1[i] < s2[i] { -1 } else { 1 };
		}
	}
	0
}

/// Scans the initial `n` wide characters of `s` for the first instance of `c`.
$[fn.abi(c), link.name]
export fn wmemchr(
	s [*]types.wchar_t,
	c types.wchar_t,
	n types.size_t
) ?[*]mut types.wchar_t {
	let mut i usize = 0;
	for i < n; i += 1 {
		if s[i] == c {
			return ((&s[i]) mutcast) cast _;
		}
	}
	null
}
