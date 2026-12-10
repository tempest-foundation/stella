mod stdlib.mb;
import "../types.sl";
import "../wchar/utf8.sl";

/// Determines the byte length of the next multibyte UTF-8 character in `s`.
$[fn.abi(c), link.name]
export fn mblen(s ?[*]u8, n types.size_t) types.int {
	if s == null {
		return 0;
	}
	let mut wc types.wchar_t = 0;
	let res = wchar.utf8.mbrtowc(&wc, s, n, null);
	if res == ((0 cast usize) -% 1) || res == ((0 cast usize) -% 2) {
		return -1;
	}
	res cast _
}

/// Converts a multibyte UTF-8 character in `s` into a wide character in `*pwc`.
$[fn.abi(c), link.name]
export fn mbtowc(pwc ?*mut types.wchar_t, s ?[*]u8, n types.size_t) types.int {
	if s == null {
		return 0;
	}
	let res = wchar.utf8.mbrtowc(pwc, s, n, null);
	if res == ((0 cast usize) -% 1) || res == ((0 cast usize) -% 2) {
		return -1;
	}
	res cast _
}

/// Encodes wide character `wc` into UTF-8 bytes at `s`.
$[fn.abi(c), link.name]
export fn wctomb(s ?[*]mut u8, wc types.wchar_t) types.int {
	if s == null {
		return 0;
	}
	let res = wchar.utf8.wcrtomb(s, wc, null);
	if res == ((0 cast usize) -% 1) {
		return -1;
	}
	res cast _
}

/// Converts a NUL-terminated UTF-8 string `s` to wide characters in `pwcs`.
$[fn.abi(c), link.name]
export fn mbstowcs(pwcs ?[*]mut types.wchar_t, s [*]u8, n types.size_t) types.size_t {
	let mut src ?[*]u8 = s;
	wchar.utf8.mbsrtowcs(pwcs, &src, n, null)
}

/// Converts a NUL-terminated wide string `pwcs` to UTF-8 bytes in `s`.
$[fn.abi(c), link.name]
export fn wcstombs(s ?[*]mut u8, pwcs [*]types.wchar_t, n types.size_t) types.size_t {
	let mut src ?[*]types.wchar_t = pwcs;
	wchar.utf8.wcsrtombs(s, &src, n, null)
}
