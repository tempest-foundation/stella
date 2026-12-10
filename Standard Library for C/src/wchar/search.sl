mod wchar.search;
import "../types.sl";
import "./cmp.sl";

fn contains_wc(set [*]types.wchar_t, ch types.wchar_t) bool {
	let mut i usize = 0;
	for set[i] != 0; i += 1 {
		if set[i] == ch {
			return true;
		}
	}
	false
}

/// Returns a pointer to the first occurrence of `c` in `s`, or `null`.
$[fn.abi(c), link.name]
export fn wcschr(s [*]types.wchar_t, c types.wchar_t) ?[*]mut types.wchar_t {
	let mut i usize = 0;
	for {
		if s[i] == c {
			return ((&s[i]) mutcast) cast _;
		}
		if s[i] == 0 {
			return null;
		}
		i += 1;
	}
	null
}

/// Returns a pointer to the last occurrence of `c` in `s`, or `null`.
$[fn.abi(c), link.name]
export fn wcsrchr(s [*]types.wchar_t, c types.wchar_t) ?[*]mut types.wchar_t {
	let mut last ?[*]mut types.wchar_t = null;
	let mut i usize = 0;
	for {
		if s[i] == c {
			last = ((&s[i]) mutcast) cast _;
		}
		if s[i] == 0 {
			return last;
		}
		i += 1;
	}
	last
}

/// Finds the first occurrence of `needle` in `haystack`, or `null`.
$[fn.abi(c), link.name]
export fn wcsstr(
	haystack [*]types.wchar_t,
	needle [*]types.wchar_t
) ?[*]mut types.wchar_t {
	if needle[0] == 0 {
		return (haystack mutcast) cast _;
	}
	let ndl_len = wchar.cmp.wcslen(needle);
	let mut i usize = 0;
	for haystack[i] != 0; i += 1 {
		if haystack[i] == needle[0]
			&& wchar.cmp.wcsncmp((&haystack[i]) cast _, needle, ndl_len) == 0 {
			return ((&haystack[i]) mutcast) cast _;
		}
	}
	null
}

/// Returns the length of the initial segment of `s` consisting of chars in `accept`.
$[fn.abi(c), link.name]
export fn wcsspn(s [*]types.wchar_t, accept [*]types.wchar_t) types.size_t {
	let mut i usize = 0;
	for s[i] != 0 && contains_wc(accept, s[i]); i += 1 {}
	i
}

/// Returns the length of the initial segment of `s` consisting of chars not in `reject`.
$[fn.abi(c), link.name]
export fn wcscspn(s [*]types.wchar_t, reject [*]types.wchar_t) types.size_t {
	let mut i usize = 0;
	for s[i] != 0 && !contains_wc(reject, s[i]); i += 1 {}
	i
}

/// Locates the first occurrence in `s` of any wide char in `accept`, or `null`.
$[fn.abi(c), link.name]
export fn wcspbrk(s [*]types.wchar_t, accept [*]types.wchar_t) ?[*]mut types.wchar_t {
	let mut i usize = 0;
	for s[i] != 0; i += 1 {
		if contains_wc(accept, s[i]) {
			return ((&s[i]) mutcast) cast _;
		}
	}
	null
}

/// Splits `s` into wide-string tokens delimited by chars in `delim`.
$[fn.abi(c), link.name]
export fn wcstok(
	s ?[*]mut types.wchar_t,
	delim [*]types.wchar_t,
	ptr *mut ?[*]mut types.wchar_t
) ?[*]mut types.wchar_t {
	let cur = if s != null { s } else { *ptr };
	if cur == null {
		return null;
	}
	let p = cur cast [*]mut types.wchar_t;
	let start_off = wcsspn(p, delim);
	let tok = (&p[start_off]) cast [*]mut types.wchar_t;
	if tok[0] == 0 {
		*ptr = tok;
		return null;
	}
	let end_off = wcscspn(tok, delim);
	if tok[end_off] == 0 {
		*ptr = (&tok[end_off]) cast _;
	} else {
		tok[end_off] = 0;
		*ptr = (&tok[end_off + 1]) cast _;
	}
	tok
}
