mod wchar.cmp;
import "../types.sl";
import "../wctype.sl";
import "std/mem/allocator.sl";

const let BYTES usize = @of.size(types.wchar_t);

/// Computes the length of the NUL-terminated wide string `s`.
$[fn.abi(c), link.name]
pub export fn wcslen(s [*]types.wchar_t) types.size_t {
	let mut i usize = 0;
	for s[i] != 0; i += 1 {}
	i
}

/// Computes the length of `s`, scanning at most `maxlen` wide characters.
$[fn.abi(c), link.name]
pub export fn wcsnlen(s ?[*]types.wchar_t, maxlen types.size_t) types.size_t {
	if s == null {
		return 0;
	}
	let mut i usize = 0;
	for i < maxlen && s[i] != 0; i += 1 {}
	i
}

/// Lexicographically compares two NUL-terminated wide strings.
$[fn.abi(c), link.name]
pub export fn wcscmp(s1 [*]types.wchar_t, s2 [*]types.wchar_t) types.int {
	wcsncmp(s1, s2, (0 cast usize) -% 1)
}

/// Lexicographically compares at most `n` wide characters of two wide strings.
$[fn.abi(c), link.name]
pub export fn wcsncmp(s1 [*]types.wchar_t, s2 [*]types.wchar_t, n types.size_t) types.int {
	let mut i usize = 0;
	for i < n; i += 1 {
		let a = s1[i];
		let b = s2[i];
		if a != b || a == 0 {
			return if a < b { -1 } else if a > b { 1 } else { 0 };
		}
	}
	0
}

/// Compares two NUL-terminated wide strings ignoring ASCII case.
$[fn.abi(c), link.name]
export fn wcscasecmp(s1 [*]types.wchar_t, s2 [*]types.wchar_t) types.int {
	wcsncasecmp(s1, s2, (0 cast usize) -% 1)
}

/// Compares at most `n` wide characters of two wide strings ignoring ASCII case.
$[fn.abi(c), link.name]
export fn wcsncasecmp(s1 [*]types.wchar_t, s2 [*]types.wchar_t, n types.size_t) types.int {
	let mut i usize = 0;
	for i < n; i += 1 {
		let a = wctype.towlower(s1[i] cast _) cast types.wchar_t;
		let b = wctype.towlower(s2[i] cast _) cast types.wchar_t;
		if a != b || a == 0 {
			return if a < b { -1 } else if a > b { 1 } else { 0 };
		}
	}
	0
}

/// Compares two wide strings using the current (C/POSIX) locale.
$[fn.abi(c), link.name]
export fn wcscoll(s1 [*]types.wchar_t, s2 [*]types.wchar_t) types.int {
	wcscmp(s1, s2)
}

/// Transforms `src` into `dst` (at most `n` wide chars) and returns `wcslen(src)`.
$[fn.abi(c), link.name]
export fn wcsxfrm(
	dst ?[*]mut types.wchar_t,
	src [*]types.wchar_t,
	n types.size_t
) types.size_t {
	let len = wcslen(src);
	if dst != null && len < n {
		std.mem.copy(dst cast _, src cast _, (len + 1) * BYTES);
	}
	len
}
