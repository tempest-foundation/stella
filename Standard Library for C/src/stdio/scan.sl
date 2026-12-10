mod stdio.scan;
import "../types.sl";
import "./file.sl";
import "./io.sl";

const let EOF types.int = -1;

struct Src {
	str ?[*]u8,
	pos usize,
	stream ?*mut stdio.file.File,
	count usize
}

mod src {
	pub fn peek(s *mut Src) types.int {
		let sp = s.str;
		if sp != null {
			let c = (sp cast [*]u8)[s.pos];
			if c == 0 { return EOF; }
			return c cast _;
		}
		let c = stdio.io.fgetc(s.stream);
		if c != EOF {
			let _ = stdio.io.ungetc(c, s.stream);
		}
		c
	}

	pub fn get(s *mut Src) types.int {
		let sp = s.str;
		if sp != null {
			let c = (sp cast [*]u8)[s.pos];
			if c == 0 { return EOF; }
			s.pos += 1;
			s.count += 1;
			return c cast _;
		}
		let c = stdio.io.fgetc(s.stream);
		if c != EOF {
			s.count += 1;
		}
		c
	}
}

mod space {
	pub fn is_ws(c types.int) bool {
		c == (' ' cast types.int)
			|| c == ('\t' cast types.int)
			|| c == ('\n' cast types.int)
			|| c == ('\r' cast types.int)
			|| c == ('\x0b' cast types.int)
			|| c == ('\x0c' cast types.int)
	}

	pub fn skip(s *mut Src) {
		for is_ws(src.peek(s)) {
			let _ = src.get(s);
		}
	}
}

fn digit_val(c types.int, base u64) types.int {
	let v = if c >= ('0' cast types.int) && c <= ('9' cast types.int) {
		c - ('0' cast types.int)
	} else if c >= ('a' cast types.int) && c <= ('z' cast types.int) {
		c - ('a' cast types.int) + 10
	} else if c >= ('A' cast types.int) && c <= ('Z' cast types.int) {
		c - ('A' cast types.int) + 10
	} else {
		-1
	};
	if v >= 0 && (v cast u64) < base { v } else { -1 }
}

mod scan {
	pub fn uint(s *mut Src, base_in u64, width usize, out_neg *mut bool, out_val *mut u64) bool {
		let mut rem = if width == 0 { ~0 cast usize } else { width };
		let mut neg = false;
		let c0 = src.peek(s);
		if c0 == ('-' cast types.int) || c0 == ('+' cast types.int) {
			if rem == 0 { return false; }
			neg = c0 == ('-' cast types.int);
			let _ = src.get(s);
			rem -= 1;
		}
		let mut base = base_in;
		if base == 0 {
			if rem > 0 && src.peek(s) == ('0' cast types.int) {
				let _ = src.get(s);
				rem -= 1;
				let c1 = src.peek(s);
				if rem > 0 && (c1 == ('x' cast types.int) || c1 == ('X' cast types.int)) {
					let _ = src.get(s);
					rem -= 1;
					base = 16;
				} else {
					base = 8;
					*out_neg = neg;
					*out_val = 0;
					for rem > 0 {
						let dv = digit_val(src.peek(s), 8);
						if dv < 0 { break; }
						let _ = src.get(s);
						rem -= 1;
						*out_val = (*out_val) * 8 + (dv cast u64);
					}
					return true;
				}
			} else {
				base = 10;
			}
		} else if base == 16 && rem >= 2 && src.peek(s) == ('0' cast types.int) {
			let _ = src.get(s);
			rem -= 1;
			let c1 = src.peek(s);
			if c1 == ('x' cast types.int) || c1 == ('X' cast types.int) {
				let _ = src.get(s);
				rem -= 1;
			} else {
				let mut acc u64 = 0;
				for rem > 0 {
					let dv = digit_val(src.peek(s), 16);
					if dv < 0 { break; }
					let _ = src.get(s);
					rem -= 1;
					acc = acc * 16 + (dv cast u64);
				}
				*out_neg = neg;
				*out_val = acc;
				return true;
			}
		}
		let mut acc u64 = 0;
		let mut digits usize = 0;
		for rem > 0 {
			let dv = digit_val(src.peek(s), base);
			if dv < 0 { break; }
			let _ = src.get(s);
			rem -= 1;
			acc = acc * base + (dv cast u64);
			digits += 1;
		}
		if digits == 0 { return false; }
		*out_neg = neg;
		*out_val = acc;
		true
	}

	pub fn float(s *mut Src, width usize, out_val *mut f64) bool {
		let mut rem = if width == 0 { ~0 cast usize } else { width };
		let mut neg = false;
		let c0 = src.peek(s);
		if c0 == ('-' cast types.int) || c0 == ('+' cast types.int) {
			if rem == 0 { return false; }
			neg = c0 == ('-' cast types.int);
			let _ = src.get(s);
			rem -= 1;
		}
		let mut val f64 = 0.0;
		let mut digits usize = 0;
		for rem > 0 {
			let d = digit_val(src.peek(s), 10);
			if d < 0 { break; }
			let _ = src.get(s);
			rem -= 1;
			val = val * 10.0 + (d cast f64);
			digits += 1;
		}
		if rem > 0 && src.peek(s) == ('.' cast types.int) {
			let _ = src.get(s);
			rem -= 1;
			let mut scale = 0.1~;
			for rem > 0 {
				let d = digit_val(src.peek(s), 10);
				if d < 0 { break; }
				let _ = src.get(s);
				rem -= 1;
				val += (d cast f64) * scale;
				scale *= 0.1~;
				digits += 1;
			}
		}
		if digits == 0 { return false; }
		*out_val = if neg { -val } else { val };
		true
	}
}

fn vscan(s *mut Src, fmt [*]u8, ap_in @va.list) types.int {
	let mut ap = ap_in;
	let mut assigned types.int = 0;
	let mut fi usize = 0;
	for fmt[fi] != 0 {
		let fc = fmt[fi];
		if space.is_ws(fc cast types.int) {
			for space.is_ws(fmt[fi] cast types.int) { fi += 1; }
			space.skip(s);
			continue;
		}
		if fc != '%' {
			if src.peek(s) != (fc cast types.int) {
				return if assigned == 0 && src.peek(s) == EOF { EOF } else { assigned };
			}
			let _ = src.get(s);
			fi += 1;
			continue;
		}
		fi += 1;
		if fmt[fi] == '%' {
			if src.peek(s) != ('%' cast types.int) {
				return if assigned == 0 && src.peek(s) == EOF { EOF } else { assigned };
			}
			let _ = src.get(s);
			fi += 1;
			continue;
		}
		let mut suppress = false;
		if fmt[fi] == '*' {
			suppress = true;
			fi += 1;
		}
		let mut width usize = 0;
		for fmt[fi] >= '0' && fmt[fi] <= '9' {
			width = width * 10 + ((fmt[fi] - '0') cast usize);
			fi += 1;
		}
		let mut lmod types.int = 0;
		if fmt[fi] == 'h' {
			fi += 1;
			if fmt[fi] == 'h' { fi += 1; lmod = -2; } else { lmod = -1; }
		} else if fmt[fi] == 'l' {
			fi += 1;
			if fmt[fi] == 'l' { fi += 1; lmod = 2; } else { lmod = 1; }
		} else if fmt[fi] == 'z' || fmt[fi] == 't' || fmt[fi] == 'j' {
			fi += 1;
			lmod = 2;
		}
		let spec = fmt[fi];
		if spec == 0 { break; }
		fi += 1;

		if spec == 'n' {
			if !suppress {
				let ptr = @va.arg(ap, *mut opaque);
				store.signed(ptr, lmod, s.count cast i64);
			}
			continue;
		}
		if spec != 'c' {
			space.skip(s);
		}
		if src.peek(s) == EOF {
			return if assigned == 0 { EOF } else { assigned };
		}
		if spec == 'd' || spec == 'i' || spec == 'u'
			|| spec == 'x' || spec == 'X' || spec == 'o' || spec == 'p' {
			let base u64 = if spec == 'd' || spec == 'u' {
				10
			} else if spec == 'o' {
				8
			} else if spec == 'x' || spec == 'X' || spec == 'p' {
				16
			} else {
				0
			};
			let mut neg = false;
			let mut uv u64 = 0;
			if !scan.uint(s, base, width, &neg, &uv) {
				return assigned;
			}
			if !suppress {
				let ptr = @va.arg(ap, *mut opaque);
				if spec == 'd' || spec == 'i' {
					let sv = if neg { -(uv cast i64) } else { uv cast i64 };
					store.signed(ptr, lmod, sv);
				} else if spec == 'p' {
					*(ptr cast *mut usize) = uv cast usize;
				} else {
					let out_u = if neg { (-(uv cast i64)) cast u64 } else { uv };
					store.unsigned(ptr, lmod, out_u);
				}
				assigned += 1;
			}
		} else if spec == 'f' || spec == 'F' || spec == 'g'
			|| spec == 'G' || spec == 'e' || spec == 'E' {
			let mut fv f64 = 0.0;
			if !scan.float(s, width, &fv) {
				return assigned;
			}
			if !suppress {
				let ptr = @va.arg(ap, *mut opaque);
				if lmod >= 1 {
					*(ptr cast *mut f64) = fv;
				} else {
					*(ptr cast *mut f32) = fv cast f32;
				}
				assigned += 1;
			}
		} else if spec == 'c' {
			let take = if width == 0 { 1 } else { width };
			let dst ?[*]mut u8 = if suppress { null } else { @va.arg(ap, ?[*]mut u8) };
			let mut k usize = 0;
			for k < take {
				let c = src.get(s);
				if c == EOF { return if k == 0 && assigned == 0 { EOF } else { assigned }; }
				if dst != null {
					(dst cast [*]mut u8)[k] = c cast _;
				}
				k += 1;
			}
			if !suppress { assigned += 1; }
		} else if spec == 's' {
			let limit = if width == 0 { ~0 cast usize } else { width };
			let dst ?[*]mut u8 = if suppress { null } else { @va.arg(ap, ?[*]mut u8) };
			let mut k usize = 0;
			for k < limit {
				let c = src.peek(s);
				if c == EOF || space.is_ws(c) { break; }
				let _ = src.get(s);
				if dst != null {
					(dst cast [*]mut u8)[k] = c cast _;
				}
				k += 1;
			}
			if k == 0 { return assigned; }
			if dst != null {
				(dst cast [*]mut u8)[k] = 0;
			}
			if !suppress { assigned += 1; }
		}
	}
	assigned
}

mod store {
	pub fn signed(ptr *mut opaque, lmod types.int, val i64) {
		if lmod >= 2 {
			*(ptr cast *mut i64) = val;
		} else if lmod == 1 {
			*(ptr cast *mut types.long) = val cast _;
		} else if lmod == -1 {
			*(ptr cast *mut i16) = val cast _;
		} else if lmod == -2 {
			*(ptr cast *mut i8) = val cast _;
		} else {
			*(ptr cast *mut types.int) = val cast _;
		}
	}

	pub fn unsigned(ptr *mut opaque, lmod types.int, val u64) {
		if lmod >= 2 {
			*(ptr cast *mut u64) = val;
		} else if lmod == 1 {
			*(ptr cast *mut types.ulong) = val cast _;
		} else if lmod == -1 {
			*(ptr cast *mut u16) = val cast _;
		} else if lmod == -2 {
			*(ptr cast *mut u8) = val cast _;
		} else {
			*(ptr cast *mut types.uint) = val cast _;
		}
	}
}

/// Scans formatted input from string `str` using `@va.list` `ap`.
$[fn.abi(c), link.name]
export fn vsscanf(str ?[*]u8, fmt ?[*]u8, ap @va.list) types.int {
	if str == null || fmt == null { return EOF; }
	let mut src Src = .{ str = str, pos = 0, stream = null, count = 0 };
	vscan(&src, fmt cast [*]u8, ap)
}

/// Scans formatted input from `stream` using `@va.list` `ap`.
$[fn.abi(c), link.name]
export fn vfscanf(stream ?*mut stdio.file.File, fmt ?[*]u8, ap @va.list) types.int {
	if stream == null || fmt == null { return EOF; }
	let mut src Src = .{ str = null, pos = 0, stream = stream, count = 0 };
	vscan(&src, fmt cast [*]u8, ap)
}

/// Scans formatted input from `stdin` using `@va.list` `ap`.
$[fn.abi(c), link.name]
export fn vscanf(fmt ?[*]u8, ap @va.list) types.int {
	vfscanf(stdio.file.stdin, fmt, ap)
}

/// Scans formatted input from string `str`.
$[fn.abi(c), link.name]
export fn sscanf(str ?[*]u8, fmt ?[*]u8, ...) types.int {
	let mut ap @va.list;
	@va.start(ap);
	let ret = vsscanf(str, fmt, ap);
	@va.end(ap);
	ret
}

/// Scans formatted input from `stream`.
$[fn.abi(c), link.name]
export fn fscanf(stream ?*mut stdio.file.File, fmt ?[*]u8, ...) types.int {
	let mut ap @va.list;
	@va.start(ap);
	let ret = vfscanf(stream, fmt, ap);
	@va.end(ap);
	ret
}

/// Scans formatted input from `stdin`.
$[fn.abi(c), link.name]
export fn scanf(fmt ?[*]u8, ...) types.int {
	let mut ap @va.list;
	@va.start(ap);
	let ret = vscanf(fmt, ap);
	@va.end(ap);
	ret
}

/// C23 `vfscanf` alias for glibc-compiled shared libraries.
$[fn.abi(c), link.name]
export fn __isoc23_vfscanf(
	stream ?*mut stdio.file.File,
	fmt ?[*]u8,
	ap @va.list
) types.int {
	vfscanf(stream, fmt, ap)
}

/// C23 `fscanf` alias for glibc-compiled shared libraries.
$[fn.abi(c), link.name]
export fn __isoc23_fscanf(stream ?*mut stdio.file.File, fmt ?[*]u8, ...) types.int {
	let mut ap @va.list;
	@va.start(ap);
	let ret = vfscanf(stream, fmt, ap);
	@va.end(ap);
	ret
}

/// C23 `vsscanf` alias for glibc-compiled shared libraries.
$[fn.abi(c), link.name]
export fn __isoc23_vsscanf(str ?[*]u8, fmt ?[*]u8, ap @va.list) types.int {
	vsscanf(str, fmt, ap)
}

/// C23 `sscanf` alias for glibc-compiled shared libraries.
$[fn.abi(c), link.name]
export fn __isoc23_sscanf(str ?[*]u8, fmt ?[*]u8, ...) types.int {
	let mut ap @va.list;
	@va.start(ap);
	let ret = vsscanf(str, fmt, ap);
	@va.end(ap);
	ret
}
