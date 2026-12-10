mod stdlib.conv;
import "../ctype.sl";
import "../types.sl";

$[fn.abi(c), link.name]
extern fn __errno_location() *mut types.int;

const let EINVAL types.int = 22;

const let ERANGE types.int = 34;

fn set_errno(err types.int) {
	let ep = __errno_location();
	*ep = err;
}

fn digit_val(ch u8) i32 {
	if ch >= ('0' cast _) && ch <= ('9' cast _) {
		return (ch - ('0' cast _)) cast _;
	}
	if ch >= ('a' cast _) && ch <= ('z' cast _) {
		return ((ch - ('a' cast _)) cast i32) + 10;
	}
	if ch >= ('A' cast _) && ch <= ('Z' cast _) {
		return ((ch - ('A' cast _)) cast i32) + 10;
	}
	-1
}

mod parse {
	pub fn signed(nptr ?[*]u8) i64 {
		if nptr == null {
			return 0;
		}
		let mut i usize = 0;
		for ctype.isspace(nptr[i] cast _) != 0; i += 1 {}
		let mut neg = false;
		if nptr[i] == ('-' cast _) {
			neg = true;
			i += 1;
		} else if nptr[i] == ('+' cast _) {
			i += 1;
		}
		let mut acc i64 = 0;
		for ctype.isdigit(nptr[i] cast _) != 0; i += 1 {
			let digit = (nptr[i] - ('0' cast _)) cast i64;
			acc = (acc *% 10) +% digit;
		}
		if neg { -acc } else { acc }
	}

	pub fn uint_str(
		nptr [*]u8,
		endptr ?*mut ?[*]mut u8,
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
		for ctype.isspace(nptr[i] cast _) != 0; i += 1 {}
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
}

/// Converts the initial portion of `nptr` to `int`.
$[fn.abi(c), link.name]
export fn atoi(nptr ?[*]u8) types.int {
	parse.signed(nptr) cast _
}

/// Converts the initial portion of `nptr` to `long`.
$[fn.abi(c), link.name]
export fn atol(nptr ?[*]u8) types.long {
	parse.signed(nptr) cast _
}

/// Converts the initial portion of `nptr` to `long long`.
$[fn.abi(c), link.name]
export fn atoll(nptr ?[*]u8) types.longlong {
	parse.signed(nptr) cast _
}

/// Converts the initial portion of `nptr` to `double`.
$[fn.abi(c), link.name]
export fn atof(nptr [*]u8) f64 {
	strtod(nptr, null)
}

/// Converts the initial portion of `nptr` to `long`.
$[fn.abi(c), link.name]
export fn strtol(
	nptr [*]u8,
	endptr ?*mut ?[*]mut u8,
	base types.int
) types.long {
	strtoll(nptr, endptr, base) cast _
}

/// Converts the initial portion of `nptr` to `long long`.
$[fn.abi(c), link.name]
pub export fn strtoll(
	nptr [*]u8,
	endptr ?*mut ?[*]mut u8,
	base types.int
) types.longlong {
	let mut neg = false;
	let mut ovf = false;
	let acc = parse.uint_str(nptr, endptr, base, true, &neg, &ovf);
	if ovf {
		return if neg {
			(0x8000000000000000 cast u64) bitcast _
		} else {
			0x7fffffffffffffff cast _
		};
	}
	if neg { -(acc cast types.longlong) } else { acc cast _ }
}

/// Converts the initial portion of `nptr` to `unsigned long`.
$[fn.abi(c), link.name]
export fn strtoul(
	nptr [*]u8,
	endptr ?*mut ?[*]mut u8,
	base types.int
) types.ulong {
	strtoull(nptr, endptr, base) cast _
}

/// Converts the initial portion of `nptr` to `unsigned long long`.
$[fn.abi(c), link.name]
pub export fn strtoull(
	nptr [*]u8,
	endptr ?*mut ?[*]mut u8,
	base types.int
) types.ulonglong {
	let mut neg = false;
	let mut ovf = false;
	let acc = parse.uint_str(nptr, endptr, base, false, &neg, &ovf);
	if ovf {
		return (0 cast u64) -% 1;
	}
	if neg { (0 cast u64) -% acc } else { acc }
}

/// Converts the initial portion of `nptr` to `double`.
$[fn.abi(c), link.name]
pub export fn strtod(
	nptr [*]u8,
	endptr ?*mut ?[*]mut u8
) f64 {
	let mut i usize = 0;
	for ctype.isspace(nptr[i] cast _) != 0; i += 1 {}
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
					exp = exp * 10 + ((nptr[i] - ('0' cast _)) cast i32);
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

/// Converts the initial portion of `nptr` to `float`.
$[fn.abi(c), link.name]
export fn strtof(
	nptr [*]u8,
	endptr ?*mut ?[*]mut u8
) f32 {
	strtod(nptr, endptr) cast _
}

fn a64l_digit(ch u8) i64 {
	if ch == ('.' cast _) { return 0; }
	if ch == ('/' cast _) { return 1; }
	if ch >= ('0' cast _) && ch <= ('9' cast _) { return ((ch - ('0' cast _)) cast i64) + 2; }
	if ch >= ('A' cast _) && ch <= ('Z' cast _) { return ((ch - ('A' cast _)) cast i64) + 12; }
	if ch >= ('a' cast _) && ch <= ('z' cast _) { return ((ch - ('a' cast _)) cast i64) + 38; }
	-1
}

/// Converts a base-64 ASCII string (`./0-9A-Za-z`) to a 32-bit signed `long`.
$[fn.abi(c), link.name]
export fn a64l(str64 [*]u8) types.long {
	let mut val i64 = 0;
	let mut i usize = 0;
	for i < 6 && str64[i] != 0; i += 1 {
		let d = a64l_digit(str64[i]);
		if d < 0 {
			break;
		}
		val |= d << ((i * 6) cast i64);
	}
	((val cast i32) cast types.long)
}
