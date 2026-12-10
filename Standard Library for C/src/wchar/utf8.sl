mod wchar.utf8;
import "../types.sl";
import "../wctype.sl";

$[fn.abi(c), link.name]
extern fn __errno_location() *mut types.int;

const let EILSEQ types.int = 84;

const let WEOF_VAL types.wint_t = 0xffffffff;

/// Multibyte conversion state.
$mem.repr(c)
pub struct MbState {
	count u32,
	value u32
}

let mut g_mbrlen_state MbState = .{ count = 0, value = 0 };
let mut g_mbrtowc_state MbState = .{ count = 0, value = 0 };
let mut g_wcrtomb_state MbState = .{ count = 0, value = 0 };
let mut g_mbsrtowcs_state MbState = .{ count = 0, value = 0 };
let mut g_wcsrtombs_state MbState = .{ count = 0, value = 0 };

fn set_eilseq() types.size_t {
	let ep = __errno_location();
	*ep = EILSEQ;
	(0 cast usize) -% 1
}

/// Widens a single-byte character `c` to `wint_t`, or returns `WEOF`.
$[fn.abi(c), link.name]
export fn btowc(c types.int) types.wint_t {
	if c >= 0 && c <= 127 { c cast _ } else { WEOF_VAL }
}

/// Narrows `c` to a single-byte `unsigned char`, or returns `EOF` (`-1`).
$[fn.abi(c), link.name]
export fn wctob(c types.wint_t) types.int {
	if c <= 127 { c cast _ } else { -1 }
}

/// Checks whether conversion state `ps` is in the initial state.
$[fn.abi(c), link.name]
export fn mbsinit(ps ?*MbState) types.int {
	if ps == null || ps.count == 0 { 1 } else { 0 }
}

/// Determines the byte length of the next multibyte UTF-8 character in `s`.
$[fn.abi(c), link.name]
export fn mbrlen(s ?[*]u8, n types.size_t, ps ?*mut MbState) types.size_t {
	let st = if ps != null { ps } else { &g_mbrlen_state };
	mbrtowc(null, s, n, st)
}

/// Converts up to `n` UTF-8 bytes from `s` into a wide character in `*pwc`.
$[fn.abi(c), link.name]
pub export fn mbrtowc(
	pwc ?*mut types.wchar_t,
	s ?[*]u8,
	n types.size_t,
	ps ?*mut MbState
) types.size_t {
	let st = if ps != null { ps } else { &g_mbrtowc_state };
	if s == null {
		st.count = 0;
		st.value = 0;
		return 0;
	}
	if n == 0 {
		return (0 cast usize) -% 2;
	}
	let src = s cast [*]u8;
	if st.count != 0 {
		return set_eilseq();
	}
	let b0 = src[0];
	if b0 == 0 {
		if pwc != null {
			*pwc = 0;
		}
		return 0;
	}
	if b0 < 0x80 {
		if pwc != null {
			*pwc = b0 cast _;
		}
		return 1;
	}
	let mut need usize = 0;
	let mut cp u32 = 0;
	let mut min_cp u32 = 0;
	if (b0 & 0xe0) == 0xc0 {
		need = 2;
		cp = (b0 & 0x1f) cast _;
		min_cp = 0x80;
	} else if (b0 & 0xf0) == 0xe0 {
		need = 3;
		cp = (b0 & 0x0f) cast _;
		min_cp = 0x800;
	} else if (b0 & 0xf8) == 0xf0 {
		need = 4;
		cp = (b0 & 0x07) cast _;
		min_cp = 0x10000;
	} else {
		return set_eilseq();
	}
	if n < need {
		return (0 cast usize) -% 2;
	}
	let mut i usize = 1;
	for i < need; i += 1 {
		let bi = src[i];
		if (bi & 0xc0) != 0x80 {
			return set_eilseq();
		}
		cp = (cp << 6) | ((bi & 0x3f) cast u32);
	}
	if cp < min_cp || cp > 0x10ffff || (cp >= 0xd800 && cp <= 0xdfff) {
		return set_eilseq();
	}
	if pwc != null {
		*pwc = cp cast _;
	}
	need
}

/// Encodes wide character `wc` into UTF-8 bytes at `s`.
$[fn.abi(c), link.name]
pub export fn wcrtomb(s ?[*]mut u8, wc types.wchar_t, ps ?*mut MbState) types.size_t {
	let st = if ps != null { ps } else { &g_wcrtomb_state };
	if s == null {
		st.count = 0;
		st.value = 0;
		return 1;
	}
	let dst = s cast [*]mut u8;
	let cp = wc cast u32;
	if cp < 0x80 {
		dst[0] = cp cast _;
		return 1;
	}
	if cp < 0x800 {
		dst[0] = (0xc0 | (cp >> 6)) cast _;
		dst[1] = (0x80 | (cp & 0x3f)) cast _;
		return 2;
	}
	if (cp >= 0xd800 && cp <= 0xdfff) || cp > 0x10ffff {
		return set_eilseq();
	}
	if cp < 0x10000 {
		dst[0] = (0xe0 | (cp >> 12)) cast _;
		dst[1] = (0x80 | ((cp >> 6) & 0x3f)) cast _;
		dst[2] = (0x80 | (cp & 0x3f)) cast _;
		return 3;
	}
	dst[0] = (0xf0 | (cp >> 18)) cast _;
	dst[1] = (0x80 | ((cp >> 12) & 0x3f)) cast _;
	dst[2] = (0x80 | ((cp >> 6) & 0x3f)) cast _;
	dst[3] = (0x80 | (cp & 0x3f)) cast _;
	4
}

/// Converts a UTF-8 string in `*src` to up to `len` wide characters in `dst`.
$[fn.abi(c), link.name]
export fn mbsnrtowcs(
	dst ?[*]mut types.wchar_t,
	src *mut ?[*]u8,
	nms types.size_t,
	len types.size_t,
	ps ?*mut MbState
) types.size_t {
	let st = if ps != null { ps } else { &g_mbsrtowcs_state };
	let src0 = *src;
	if src0 == null {
		return 0;
	}
	let mut p = src0 cast [*]u8;
	let mut rem = nms;
	let mut written usize = 0;
	for rem > 0 && (dst == null || written < len) {
		let mut wc types.wchar_t = 0;
		let step = mbrtowc(&wc, p, rem, st);
		if step == ((0 cast usize) -% 1) {
			if dst != null {
				*src = p;
			}
			return step;
		}
		if step == ((0 cast usize) -% 2) {
			p += rem;
			rem = 0;
			break;
		}
		if step == 0 {
			if dst != null {
				(dst cast [*]mut types.wchar_t)[written] = 0;
				*src = null;
			}
			return written;
		}
		if dst != null {
			(dst cast [*]mut types.wchar_t)[written] = wc;
		}
		written += 1;
		p += step;
		rem -= step;
	}
	if dst != null {
		*src = p;
	}
	written
}

/// Converts a NUL-terminated UTF-8 string in `*src` to wide characters in `dst`.
$[fn.abi(c), link.name]
pub export fn mbsrtowcs(
	dst ?[*]mut types.wchar_t,
	src *mut ?[*]u8,
	len types.size_t,
	ps ?*mut MbState
) types.size_t {
	mbsnrtowcs(dst, src, (0 cast usize) -% 1, len, ps)
}

/// Converts up to `nwc` wide characters in `*src` into UTF-8 bytes at `dst`.
$[fn.abi(c), link.name]
export fn wcsnrtombs(
	dst ?[*]mut u8,
	src *mut ?[*]types.wchar_t,
	nwc types.size_t,
	len types.size_t,
	ps ?*mut MbState
) types.size_t {
	let st = if ps != null { ps } else { &g_wcsrtombs_state };
	let src0 = *src;
	if src0 == null {
		return 0;
	}
	let mut p = src0 cast [*]types.wchar_t;
	let mut rem = nwc;
	let mut total usize = 0;
	let mut tmp [4]u8;
	for rem > 0 {
		let wc = p[0];
		let n = wcrtomb((&tmp[0]) cast [*]mut u8, wc, st);
		if n == ((0 cast usize) -% 1) {
			if dst != null {
				*src = p;
			}
			return n;
		}
		if wc == 0 {
			if dst != null {
				if total < len {
					(dst cast [*]mut u8)[total] = 0;
					*src = null;
				} else {
					*src = p;
				}
			}
			return total;
		}
		if dst != null {
			if total + n > len {
				*src = p;
				return total;
			}
			let d = dst cast [*]mut u8;
			let mut j usize = 0;
			for j < n; j += 1 {
				d[total + j] = tmp[j];
			}
		}
		total += n;
		p += 1 cast usize;
		rem -= 1;
	}
	if dst != null {
		*src = p;
	}
	total
}

/// Converts a NUL-terminated wide string in `*src` into UTF-8 bytes at `dst`.
$[fn.abi(c), link.name]
pub export fn wcsrtombs(
	dst ?[*]mut u8,
	src *mut ?[*]types.wchar_t,
	len types.size_t,
	ps ?*mut MbState
) types.size_t {
	wcsnrtombs(dst, src, (0 cast usize) -% 1, len, ps)
}
