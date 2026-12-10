mod stdio.format;
import "../types.sl";
import "./file.sl";
import "./io.sl";
import "std/math/round.sl";

struct Sink {
	dst ?[*]mut u8,
	cap usize,
	pos usize,
	stream ?*mut stdio.file.File
}

mod sink {
	pub fn put(s *mut Sink, ch u8) {
		if s.stream != null {
			let _ = stdio.io.fputc(ch cast types.int, s.stream);
			s.pos += 1;
			return;
		}
		let dst = s.dst;
		if dst != null && s.cap > 0 && s.pos + 1 < s.cap {
			(dst cast [*]mut u8)[s.pos] = ch;
		}
		s.pos += 1;
	}

	pub fn repeat(s *mut Sink, ch u8, count usize) {
		let mut i usize = 0;
		for i < count {
			put(s, ch);
			i += 1;
		}
	}

	pub fn write_slice(s *mut Sink, p [*]u8, len usize) {
		let mut i usize = 0;
		for i < len {
			put(s, p[i]);
			i += 1;
		}
	}
}

mod format {
	pub fn uint_buf(val u64, base u64, upper bool, out [*]mut u8) usize {
		if val == 0 {
			out[0] = '0';
			return 1;
		}
		let digits = if upper { "0123456789ABCDEF" } else { "0123456789abcdef" };
		let mut tmp [32]u8 = [
			0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
			0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
		];
		let mut n usize = 0;
		let mut v = val;
		for v > 0 {
			tmp[n] = digits[(v % base) cast usize];
			n += 1;
			v /= base;
		}
		let mut i usize = 0;
		for i < n {
			out[i] = tmp[n - 1 - i];
			i += 1;
		}
		n
	}

	pub fn float(
		s *mut Sink,
		val f64,
		prec_in types.int,
		width usize,
		left bool,
		plus_sign bool,
		space_sign bool,
		zero_pad bool
	) {
		let mut pfx [2]u8 = [0, 0];
		let mut plen usize = 0;
		let mut v = val;
		if v < 0.0 {
			pfx[0] = '-';
			plen = 1;
			v = -v;
		} else if plus_sign {
			pfx[0] = '+';
			plen = 1;
		} else if space_sign {
			pfx[0] = ' ';
			plen = 1;
		}
		if v != v {
			let nan_s = "nan";
			emit_padded(s, (&pfx[0]) cast [*]u8, plen, nan_s.ptr, 3, width, left, false);
			return;
		}
		if v > 1.0e308 {
			let inf_s = "inf";
			emit_padded(s, (&pfx[0]) cast [*]u8, plen, inf_s.ptr, 3, width, left, false);
			return;
		}
		let prec = if prec_in < 0 { 6 } else if prec_in > 9 { 9 } else { prec_in };
		let mut pow10 f64 = 1.0;
		let mut k types.int = 0;
		for k < prec {
			pow10 *= 10.0;
			k += 1;
		}
		let scaled = std.math.round.round(v * pow10) cast u64;
		let ipow = pow10 cast u64;
		let int_part = scaled / ipow;
		let frac_part = scaled % ipow;
		let mut buf [64]u8 = [
			0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
			0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
			0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
			0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
		];
		let mut blen = uint_buf(int_part, 10, false, (&buf[0]) cast [*]mut u8);
		if prec > 0 {
			buf[blen] = '.';
			blen += 1;
			let mut div = ipow / 10;
			for div > 0 {
				buf[blen] = ('0' + (((frac_part / div) % 10) cast u8));
				blen += 1;
				div /= 10;
			}
		}
		emit_padded(
			s,
			(&pfx[0]) cast [*]u8,
			plen,
			(&buf[0]) cast [*]u8,
			blen,
			width,
			left,
			zero_pad
		);
	}
}

fn vformat(s *mut Sink, fmt [*]u8, ap_in @va.list) types.int {
	let mut ap = ap_in;
	let mut i usize = 0;
	for fmt[i] != 0 {
		if fmt[i] != '%' {
			sink.put(s, fmt[i]);
			i += 1;
			continue;
		}
		i += 1;
		if fmt[i] == 0 { break; }
		if fmt[i] == '%' {
			sink.put(s, '%');
			i += 1;
			continue;
		}
		let mut left = false;
		let mut plus_sign = false;
		let mut space_sign = false;
		let mut alt = false;
		let mut zero_pad = false;
		for fmt[i] != 0 {
			if fmt[i] == '-' {
				left = true;
			} else if fmt[i] == '+' {
				plus_sign = true;
			} else if fmt[i] == ' ' {
				space_sign = true;
			} else if fmt[i] == '#' {
				alt = true;
			} else if fmt[i] == '0' {
				zero_pad = true;
			} else {
				break;
			}
			i += 1;
		}
		let mut width usize = 0;
		if fmt[i] == '*' {
			let w = @va.arg(ap, types.int);
			if w < 0 {
				left = true;
				width = (-w) cast usize;
			} else {
				width = w cast usize;
			}
			i += 1;
		} else {
			for fmt[i] >= '0' && fmt[i] <= '9' {
				width = width * 10 + ((fmt[i] - '0') cast usize);
				i += 1;
			}
		}
		let mut prec types.int = -1;
		if fmt[i] == '.' {
			i += 1;
			prec = 0;
			if fmt[i] == '*' {
				prec = @va.arg(ap, types.int);
				i += 1;
			} else {
				for fmt[i] >= '0' && fmt[i] <= '9' {
					prec = prec * 10 + ((fmt[i] - '0') cast types.int);
					i += 1;
				}
			}
		}
		let mut lmod types.int = 0;
		if fmt[i] == 'h' {
			i += 1;
			if fmt[i] == 'h' { i += 1; lmod = -2; } else { lmod = -1; }
		} else if fmt[i] == 'l' {
			i += 1;
			if fmt[i] == 'l' { i += 1; lmod = 2; } else { lmod = 1; }
		} else if fmt[i] == 'z' || fmt[i] == 't' || fmt[i] == 'j' {
			i += 1;
			lmod = 2;
		}
		let spec = fmt[i];
		if spec == 0 { break; }
		i += 1;

		let mut buf [64]u8 = [
			0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
			0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
			0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
			0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
		];
		let mut pfx [4]u8 = [0, 0, 0, 0];
		let mut plen usize = 0;

		if spec == 'd' || spec == 'i' {
			let v i64 = if lmod >= 1 {
				@va.arg(ap, i64)
			} else if lmod == -1 {
				(@va.arg(ap, types.int) cast i16) cast i64
			} else if lmod == -2 {
				(@va.arg(ap, types.int) cast i8) cast i64
			} else {
				@va.arg(ap, types.int) cast i64
			};
			let uv u64 = if v < 0 {
				pfx[0] = '-';
				plen = 1;
				(-(v + 1)) cast u64 + 1
			} else {
				if plus_sign {
					pfx[0] = '+';
					plen = 1;
				} else if space_sign {
					pfx[0] = ' ';
					plen = 1;
				}
				v cast u64
			};
			let raw_blen = if uv == 0 && prec == 0 {
				0
			} else {
				format.uint_buf(uv, 10, false, (&buf[0]) cast [*]mut u8)
			};
			let blen = pad_int_prec((&buf[0]) cast [*]mut u8, raw_blen, prec);
			let eff_zero = if prec >= 0 { false } else { zero_pad };
			emit_padded(
				s, (&pfx[0]) cast [*]u8, plen, (&buf[0]) cast [*]u8, blen, width, left, eff_zero
			);
		} else if spec == 'u' || spec == 'x' || spec == 'X' || spec == 'o' {
			let uv u64 = if lmod >= 1 {
				@va.arg(ap, u64)
			} else if lmod == -1 {
				(@va.arg(ap, types.uint) cast u16) cast u64
			} else if lmod == -2 {
				(@va.arg(ap, types.uint) cast u8) cast u64
			} else {
				@va.arg(ap, types.uint) cast u64
			};
			let base u64 = if spec == 'o' { 8 } else if spec == 'u' { 10 } else { 16 };
			let upper = spec == 'X';
			if alt && uv != 0 {
				if spec == 'o' {
					pfx[0] = '0';
					plen = 1;
				} else if spec == 'x' {
					pfx[0] = '0';
					pfx[1] = 'x';
					plen = 2;
				} else if spec == 'X' {
					pfx[0] = '0';
					pfx[1] = 'X';
					plen = 2;
				}
			}
			let raw_blen = if uv == 0 && prec == 0 {
				0
			} else {
				format.uint_buf(uv, base, upper, (&buf[0]) cast [*]mut u8)
			};
			let blen = pad_int_prec((&buf[0]) cast [*]mut u8, raw_blen, prec);
			let eff_zero = if prec >= 0 { false } else { zero_pad };
			emit_padded(
				s, (&pfx[0]) cast [*]u8, plen, (&buf[0]) cast [*]u8, blen, width, left, eff_zero
			);
		} else if spec == 'p' {
			let pv = @va.arg(ap, usize) cast u64;
			if pv == 0 {
				let ns = "(nil)";
				emit_padded(s, (&pfx[0]) cast [*]u8, 0, ns.ptr, 5, width, left, false);
			} else {
				pfx[0] = '0';
				pfx[1] = 'x';
				let blen = format.uint_buf(pv, 16, false, (&buf[0]) cast [*]mut u8);
				emit_padded(
					s, (&pfx[0]) cast [*]u8, 2, (&buf[0]) cast [*]u8, blen, width, left, false
				);
			}
		} else if spec == 'c' {
			let ch = @va.arg(ap, types.int) cast u8;
			buf[0] = ch;
			emit_padded(s, (&pfx[0]) cast [*]u8, 0, (&buf[0]) cast [*]u8, 1, width, left, false);
		} else if spec == 's' {
			let sp = @va.arg(ap, ?[*]u8);
			let ptr [*]u8 = if sp == null { "(null)".ptr } else { sp cast [*]u8 };
			let mut slen usize = 0;
			let max_len = if prec >= 0 { prec cast usize } else { ~0 cast usize };
			for slen < max_len && ptr[slen] != 0 {
				slen += 1;
			}
			emit_padded(s, (&pfx[0]) cast [*]u8, 0, ptr, slen, width, left, false);
		} else if spec == 'f' || spec == 'F' || spec == 'g'
			|| spec == 'G' || spec == 'e' || spec == 'E' {
			let fv = @va.arg(ap, f64);
			format.float(s, fv, prec, width, left, plus_sign, space_sign, zero_pad);
		} else {
			sink.put(s, spec);
		}
	}
	let dst = s.dst;
	if s.stream == null && dst != null && s.cap > 0 {
		let term = if s.pos < s.cap { s.pos } else { s.cap - 1 };
		(dst cast [*]mut u8)[term] = 0;
	}
	s.pos cast _
}

fn emit_padded(
	s *mut Sink,
	prefix [*]u8,
	plen usize,
	body [*]u8,
	blen usize,
	width usize,
	left bool,
	zero_pad bool
) {
	let total = plen + blen;
	let pad = if width > total { width - total } else { 0 };
	if !left && !zero_pad {
		sink.repeat(s, ' ', pad);
	}
	sink.write_slice(s, prefix, plen);
	if !left && zero_pad {
		sink.repeat(s, '0', pad);
	}
	sink.write_slice(s, body, blen);
	if left {
		sink.repeat(s, ' ', pad);
	}
}

fn pad_int_prec(buf [*]mut u8, blen usize, prec types.int) usize {
	if prec <= 0 {
		return blen;
	}
	let mut target = prec cast usize;
	if target > 64 {
		target = 64;
	}
	if blen >= target {
		return blen;
	}
	let pad = target - blen;
	let mut i = blen;
	for i > 0 {
		i -= 1;
		buf[i + pad] = buf[i];
	}
	for let mut j usize = 0; j < pad; j += 1 {
		buf[j] = '0';
	}
	target
}

/// Formats output into `str` (up to `size` bytes) using `@va.list` `ap`.
$[fn.abi(c), link.name]
export fn vsnprintf(
	str ?[*]mut u8,
	size types.size_t,
	fmt ?[*]u8,
	ap @va.list
) types.int {
	if fmt == null { return 0; }
	let mut sink Sink = .{ dst = str, cap = size, pos = 0, stream = null };
	vformat(&sink, fmt cast [*]u8, ap)
}

/// Formats output into `str` using `@va.list` `ap`.
$[fn.abi(c), link.name]
export fn vsprintf(str ?[*]mut u8, fmt ?[*]u8, ap @va.list) types.int {
	vsnprintf(str, ~0 cast types.size_t, fmt, ap)
}

/// Formats output to `stream` using `@va.list` `ap`.
$[fn.abi(c), link.name]
export fn vfprintf(stream ?*mut stdio.file.File, fmt ?[*]u8, ap @va.list) types.int {
	if stream == null || fmt == null { return -1; }
	let mut sink Sink = .{ dst = null, cap = 0, pos = 0, stream = stream };
	vformat(&sink, fmt cast [*]u8, ap)
}

/// Formats output to `stdout` using `@va.list` `ap`.
$[fn.abi(c), link.name]
export fn vprintf(fmt ?[*]u8, ap @va.list) types.int {
	vfprintf(stdio.file.stdout, fmt, ap)
}

/// Formats output into `str` (up to `size` bytes).
$[fn.abi(c), link.name]
export fn snprintf(str ?[*]mut u8, size types.size_t, fmt ?[*]u8, ...) types.int {
	let mut ap @va.list;
	@va.start(ap);
	let ret = vsnprintf(str, size, fmt, ap);
	@va.end(ap);
	ret
}

/// Formats output into `str`.
$[fn.abi(c), link.name]
export fn sprintf(str ?[*]mut u8, fmt ?[*]u8, ...) types.int {
	let mut ap @va.list;
	@va.start(ap);
	let ret = vsprintf(str, fmt, ap);
	@va.end(ap);
	ret
}

/// Formats output to `stream`.
$[fn.abi(c), link.name]
export fn fprintf(stream ?*mut stdio.file.File, fmt ?[*]u8, ...) types.int {
	let mut ap @va.list;
	@va.start(ap);
	let ret = vfprintf(stream, fmt, ap);
	@va.end(ap);
	ret
}

/// Formats output to `stdout`.
$[fn.abi(c), link.name]
export fn printf(fmt ?[*]u8, ...) types.int {
	let mut ap @va.list;
	@va.start(ap);
	let ret = vprintf(fmt, ap);
	@va.end(ap);
	ret
}

/// Fortified `vfprintf` wrapper for glibc-compiled shared libraries.
$[fn.abi(c), link.name]
export fn __vfprintf_chk(
	stream ?*mut stdio.file.File,
	flag types.int,
	fmt ?[*]u8,
	ap @va.list
) types.int {
	let _ = flag;
	vfprintf(stream, fmt, ap)
}

/// Fortified `fprintf` wrapper for glibc-compiled shared libraries.
$[fn.abi(c), link.name]
export fn __fprintf_chk(
	stream ?*mut stdio.file.File,
	flag types.int,
	fmt ?[*]u8,
	...
) types.int {
	let _ = flag;
	let mut ap @va.list;
	@va.start(ap);
	let ret = vfprintf(stream, fmt, ap);
	@va.end(ap);
	ret
}

/// Fortified `vprintf` wrapper for glibc-compiled shared libraries.
$[fn.abi(c), link.name]
export fn __vprintf_chk(flag types.int, fmt ?[*]u8, ap @va.list) types.int {
	let _ = flag;
	vprintf(fmt, ap)
}

/// Fortified `printf` wrapper for glibc-compiled shared libraries.
$[fn.abi(c), link.name]
export fn __printf_chk(flag types.int, fmt ?[*]u8, ...) types.int {
	let _ = flag;
	let mut ap @va.list;
	@va.start(ap);
	let ret = vprintf(fmt, ap);
	@va.end(ap);
	ret
}
