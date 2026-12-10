mod wchar.conv;
import "../types.sl";
import "../wctype.sl";

$[fn.abi(c), link.name]
extern fn __errno_location() *mut types.int;

const let EINVAL types.int = 22;

const let ERANGE types.int = 34;

fn set_errno(err types.int) {
	let ep = __errno_location();
	*ep = err;
}

fn digit_val(wc types.wchar_t) i32 {
	if wc >= ('0' cast _) && wc <= ('9' cast _) {
		return wc - ('0' cast _);
	}
	if wc >= ('a' cast _) && wc <= ('z' cast _) {
		return wc - ('a' cast _) + 10;
	}
	if wc >= ('A' cast _) && wc <= ('Z' cast _) {
		return wc - ('A' cast _) + 10;
	}
	-1
}

fn parse_uint_wcs(
	nptr [*]types.wchar_t,
	endptr ?*mut ?[*]mut types.wchar_t,
	base types.int,
	is_signed bool,
	neg_out *mut bool,
	ovf_out *mut bool
) u64 {
	if base != 0 && (base < 2 || base > 36) {
		set_errno(EINVAL);
		if endptr != null {
			*endptr = (nptr mutcast) cast _;
		}
		return 0;
	}
	let mut i usize = 0;
	for wctype.iswspace(nptr[i] cast _) != 0; i += 1 {}
	let mut neg = false;
	if nptr[i] == ('-' cast _) {
		neg = true;
		i += 1;
	} else if nptr[i] == ('+' cast _) {
		i += 1;
	}
	*neg_out = neg;
	let mut b = base;
	if b == 0 {
		if nptr[i] == ('0' cast _) {
			let nx = nptr[i + 1];
			if nx == ('x' cast _) || nx == ('X' cast _) {
				b = 16;
			} else {
				b = 8;
			}
		} else {
			b = 10;
		}
	}
	if b == 16 && nptr[i] == ('0' cast _)
		&& (nptr[i + 1] == ('x' cast _) || nptr[i + 1] == ('X' cast _))
		&& digit_val(nptr[i + 2]) >= 0 && digit_val(nptr[i + 2]) < 16 {
		i += 2;
	}
	let ub = b cast u64;
	let max_u64 = (0 cast u64) -% 1;
	let limit = if is_signed {
		if neg { 0x8000000000000000 cast u64 } else { 0x7fffffffffffffff cast u64 }
	} else {
		max_u64
	};
	let cutoff = limit / ub;
	let cutlim = limit % ub;
	let mut acc u64 = 0;
	let mut any = false;
	let mut ovf = false;
	for {
		let d = digit_val(nptr[i]);
		if d < 0 || d >= b {
			break;
		}
		any = true;
		let du = d cast u64;
		if acc > cutoff || (acc == cutoff && du > cutlim) {
			ovf = true;
		} else {
			acc = acc * ub + du;
		}
		i += 1;
	}
	*ovf_out = ovf;
	if endptr != null {
		*endptr = if any { ((&nptr[i]) mutcast) cast _ } else { (nptr mutcast) cast _ };
	}
	if ovf {
		set_errno(ERANGE);
		return limit;
	}
	acc
}

/// Converts the initial portion of wide string `nptr` to `long`.
$[fn.abi(c), link.name]
export fn wcstol(
	nptr [*]types.wchar_t,
	endptr ?*mut ?[*]mut types.wchar_t,
	base types.int
) types.long {
	wcstoll(nptr, endptr, base) cast _
}

/// Converts the initial portion of wide string `nptr` to `long long`.
$[fn.abi(c), link.name]
pub export fn wcstoll(
	nptr [*]types.wchar_t,
	endptr ?*mut ?[*]mut types.wchar_t,
	base types.int
) types.longlong {
	let mut neg = false;
	let mut ovf = false;
	let acc = parse_uint_wcs(nptr, endptr, base, true, &neg, &ovf);
	if ovf {
		return if neg {
			(0x8000000000000000 cast u64) bitcast _
		} else {
			0x7fffffffffffffff cast _
		};
	}
	if neg { -(acc cast types.longlong) } else { acc cast _ }
}

/// Converts the initial portion of wide string `nptr` to `unsigned long`.
$[fn.abi(c), link.name]
export fn wcstoul(
	nptr [*]types.wchar_t,
	endptr ?*mut ?[*]mut types.wchar_t,
	base types.int
) types.ulong {
	wcstoull(nptr, endptr, base) cast _
}

/// Converts the initial portion of wide string `nptr` to `unsigned long long`.
$[fn.abi(c), link.name]
pub export fn wcstoull(
	nptr [*]types.wchar_t,
	endptr ?*mut ?[*]mut types.wchar_t,
	base types.int
) types.ulonglong {
	let mut neg = false;
	let mut ovf = false;
	let acc = parse_uint_wcs(nptr, endptr, base, false, &neg, &ovf);
	if ovf {
		return (0 cast u64) -% 1;
	}
	if neg { (0 cast u64) -% acc } else { acc }
}

/// Converts the initial portion of wide string `nptr` to `double`.
$[fn.abi(c), link.name]
export fn wcstod(
	nptr [*]types.wchar_t,
	endptr ?*mut ?[*]mut types.wchar_t
) f64 {
	let mut i usize = 0;
	for wctype.iswspace(nptr[i] cast _) != 0; i += 1 {}
	let mut neg = false;
	if nptr[i] == ('-' cast _) {
		neg = true;
		i += 1;
	} else if nptr[i] == ('+' cast _) {
		i += 1;
	}
	let mut acc f64 = 0.0;
	let mut any = false;
	for nptr[i] >= ('0' cast _) && nptr[i] <= ('9' cast _); i += 1 {
		any = true;
		acc = acc * 10.0 + ((nptr[i] - ('0' cast _)) cast f64);
	}
	if nptr[i] == ('.' cast _) {
		i += 1;
		let mut scale = 0.1~;
		for nptr[i] >= ('0' cast _) && nptr[i] <= ('9' cast _); i += 1 {
			any = true;
			acc += ((nptr[i] - ('0' cast _)) cast f64) * scale;
			scale *= 0.1~;
		}
	}
	if any && (nptr[i] == ('e' cast _) || nptr[i] == ('E' cast _)) {
		let saved = i;
		i += 1;
		let mut exp_neg = false;
		if nptr[i] == ('-' cast _) {
			exp_neg = true;
			i += 1;
		} else if nptr[i] == ('+' cast _) {
			i += 1;
		}
		if nptr[i] >= ('0' cast _) && nptr[i] <= ('9' cast _) {
			let mut exp i32 = 0;
			for nptr[i] >= ('0' cast _) && nptr[i] <= ('9' cast _); i += 1 {
				if exp < 10000 {
					exp = exp * 10 + (nptr[i] - ('0' cast _));
				}
			}
			let mut pow10 f64 = 1.0;
			let mut k i32 = 0;
			for k < exp && k < 400; k += 1 {
				pow10 *= 10.0;
			}
			if exp_neg { acc /= pow10; } else { acc *= pow10; }
		} else {
			i = saved;
		}
	}
	if endptr != null {
		*endptr = if any { ((&nptr[i]) mutcast) cast _ } else { (nptr mutcast) cast _ };
	}
	if neg { -acc } else { acc }
}

/// Converts the initial portion of wide string `nptr` to `float`.
$[fn.abi(c), link.name]
export fn wcstof(
	nptr [*]types.wchar_t,
	endptr ?*mut ?[*]mut types.wchar_t
) f32 {
	wcstod(nptr, endptr) cast _
}
