mod time.format;
import "../types.sl";
import "./convert.sl";

mod put {
	pub fn ch(out [*]mut u8, pos *mut usize, max usize, ch u8) bool {
		if *pos + 1 >= max { return false; }
		out[*pos] = ch;
		*pos += 1;
		true
	}

	pub fn num(out [*]mut u8, pos *mut usize, max usize, val types.int, digits usize, pad u8) bool {
		let mut tmp [16]u8;
		let mut v = if val < 0 { -val } else { val };
		let mut n usize = 0;
		if v == 0 {
			tmp[0] = '0';
			n = 1;
		} else {
			for v > 0 {
				tmp[n] = '0' + ((v % 10) cast u8);
				n += 1;
				v /= 10;
			}
		}
		let mut p = if digits > n { digits - n } else { 0 };
		for p > 0 {
			if !ch(out, pos, max, pad) { return false; }
			p -= 1;
		}
		for n > 0 {
			n -= 1;
			if !ch(out, pos, max, tmp[n]) { return false; }
		}
		true
	}
}

/// Formats broken-down time `*tm` into `s` according to `format`.
$[fn.abi(c), link.name]
export fn strftime(
	s ?[*]mut u8,
	max types.size_t,
	format ?[*]u8,
	tm ?*time.convert.Tm
) types.size_t {
	if s == null || max == 0 || format == null || tm == null { return 0; }
	let out = s cast [*]mut u8;
	let fmt = format cast [*]u8;
	let t = tm cast *time.convert.Tm;
	let mut pos usize = 0;
	let mut fi usize = 0;
	for fmt[fi] != 0 {
		if fmt[fi] != '%' {
			if !put.ch(out, &pos, max, fmt[fi]) { return 0; }
			fi += 1;
			continue;
		}
		fi += 1;
		let spec = fmt[fi];
		if spec == 0 { break; }
		fi += 1;
		if spec == '%' {
			if !put.ch(out, &pos, max, '%') { return 0; }
		} else if spec == 'Y' {
			if !put.num(out, &pos, max, t.tm_year + 1900, 4, '0') { return 0; }
		} else if spec == 'y' {
			if !put.num(out, &pos, max, (t.tm_year + 1900) % 100, 2, '0') { return 0; }
		} else if spec == 'm' {
			if !put.num(out, &pos, max, t.tm_mon + 1, 2, '0') { return 0; }
		} else if spec == 'd' {
			if !put.num(out, &pos, max, t.tm_mday, 2, '0') { return 0; }
		} else if spec == 'e' {
			if !put.num(out, &pos, max, t.tm_mday, 2, ' ') { return 0; }
		} else if spec == 'H' {
			if !put.num(out, &pos, max, t.tm_hour, 2, '0') { return 0; }
		} else if spec == 'M' {
			if !put.num(out, &pos, max, t.tm_min, 2, '0') { return 0; }
		} else if spec == 'S' {
			if !put.num(out, &pos, max, t.tm_sec, 2, '0') { return 0; }
		} else if spec == 'j' {
			if !put.num(out, &pos, max, t.tm_yday + 1, 3, '0') { return 0; }
		} else if spec == 'w' {
			if !put.num(out, &pos, max, t.tm_wday, 1, '0') { return 0; }
		} else if spec == 'F' {
			if !put.num(out, &pos, max, t.tm_year + 1900, 4, '0') { return 0; }
			if !put.ch(out, &pos, max, '-') { return 0; }
			if !put.num(out, &pos, max, t.tm_mon + 1, 2, '0') { return 0; }
			if !put.ch(out, &pos, max, '-') { return 0; }
			if !put.num(out, &pos, max, t.tm_mday, 2, '0') { return 0; }
		} else if spec == 'T' {
			if !put.num(out, &pos, max, t.tm_hour, 2, '0') { return 0; }
			if !put.ch(out, &pos, max, ':') { return 0; }
			if !put.num(out, &pos, max, t.tm_min, 2, '0') { return 0; }
			if !put.ch(out, &pos, max, ':') { return 0; }
			if !put.num(out, &pos, max, t.tm_sec, 2, '0') { return 0; }
		} else if spec == 'n' {
			if !put.ch(out, &pos, max, '\n') { return 0; }
		} else if spec == 't' {
			if !put.ch(out, &pos, max, '\t') { return 0; }
		} else {
			if !put.ch(out, &pos, max, '%') || !put.ch(out, &pos, max, spec) { return 0; }
		}
	}
	out[pos] = 0;
	pos
}

fn parse_digits(src [*]u8, si *mut usize, max_d usize, out *mut types.int) bool {
	let mut v types.int = 0;
	let mut n usize = 0;
	for n < max_d && src[*si] >= '0' && src[*si] <= '9' {
		v = v * 10 + ((src[*si] - '0') cast types.int);
		*si += 1;
		n += 1;
	}
	if n == 0 { return false; }
	*out = v;
	true
}

/// Parses a date/time string `s` into `*tm` according to `format`.
$[fn.abi(c), link.name]
export fn strptime(
	s ?[*]u8,
	format ?[*]u8,
	tm ?*mut time.convert.Tm
) ?[*]u8 {
	if s == null || format == null || tm == null { return null; }
	let src = s cast [*]u8;
	let fmt = format cast [*]u8;
	let t = tm cast *mut time.convert.Tm;
	let mut si usize = 0;
	let mut fi usize = 0;
	for fmt[fi] != 0 {
		if fmt[fi] != '%' {
			if src[si] != fmt[fi] { return null; }
			si += 1;
			fi += 1;
			continue;
		}
		fi += 1;
		let spec = fmt[fi];
		if spec == 0 { break; }
		fi += 1;
		let mut v types.int = 0;
		if spec == 'Y' {
			if !parse_digits(src, &si, 4, &v) { return null; }
			t.tm_year = v - 1900;
		} else if spec == 'm' {
			if !parse_digits(src, &si, 2, &v) { return null; }
			t.tm_mon = v - 1;
		} else if spec == 'd' {
			if !parse_digits(src, &si, 2, &v) { return null; }
			t.tm_mday = v;
		} else if spec == 'H' {
			if !parse_digits(src, &si, 2, &v) { return null; }
			t.tm_hour = v;
		} else if spec == 'M' {
			if !parse_digits(src, &si, 2, &v) { return null; }
			t.tm_min = v;
		} else if spec == 'S' {
			if !parse_digits(src, &si, 2, &v) { return null; }
			t.tm_sec = v;
		} else if spec == '%' {
			if src[si] != '%' { return null; }
			si += 1;
		} else {
			return null;
		}
	}
	(src + si) mutcast
}
