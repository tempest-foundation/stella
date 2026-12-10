mod toml.number;
import "./utf8.sl";

fn is_digit(b u8) bool {
	b >= '0' && b <= '9'
}

/// Returns true when `s` has float syntax (a decimal point or exponent without a base prefix).
pub export fn looks_like_float(s []u8) bool {
	if s.len >= 2 && s[0] == '0' && (s[1] == 'x' || s[1] == 'o' || s[1] == 'b') {
		return false;
	}
	for let mut i usize = 0; i < s.len; i += 1 {
		if s[i] == '.' || s[i] == 'e' || s[i] == 'E' {
			return true;
		}
	}
	false
}

/// Parsers for TOML 1.0 integer and floating-point literals.
pub mod parse {
		/// Parses a TOML 1.0 integer (decimal, `0x`, `0o`, or `0b`) into `out`.
		pub export fn int(s []u8, out *mut i64) bool {
		if s.len == 0 {
			return false;
		}
		if s.len >= 2 && s[0] == '0' && (s[1] == 'x' || s[1] == 'o' || s[1] == 'b') {
			let base u64 = if s[1] == 'x' { 16 } else if s[1] == 'o' { 8 } else { 2 };
			let mut pos usize = 2;
			if pos >= s.len || s[pos] == '_' || s[s.len - 1] == '_' {
				return false;
			}
			let mut val u64 = 0;
			let mut prev_us = false;
			for pos < s.len {
				let b = s[pos];
				if b == '_' {
					if prev_us {
						return false;
					}
					prev_us = true;
					pos += 1;
					continue;
				}
				prev_us = false;
				let mut d u32 = 0;
				if !toml.utf8.hex_digit(b, &d) || (d cast u64) >= base {
					return false;
				}
				if val > (0x7FFFFFFFFFFFFFFF - (d cast u64)) / base {
					return false;
				}
				val = val * base + (d cast u64);
				pos += 1;
			}
			*out = val cast _;
			return true;
		}
		let mut pos usize = 0;
		let mut neg = false;
		if s[0] == '+' || s[0] == '-' {
			neg = s[0] == '-';
			pos = 1;
		}
		if pos >= s.len || s[pos] == '_' || s[s.len - 1] == '_' {
			return false;
		}
		if s[pos] == '0' && pos + 1 < s.len {
			return false;
		}
		let limit u64 = if neg { 0x8000000000000000 } else { 0x7FFFFFFFFFFFFFFF };
		let mut val u64 = 0;
		let mut prev_us = false;
		for pos < s.len {
			let b = s[pos];
			if b == '_' {
				if prev_us {
					return false;
				}
				prev_us = true;
				pos += 1;
				continue;
			}
			prev_us = false;
			if !is_digit(b) {
				return false;
			}
			let d = (b - '0') cast u64;
			if val > (limit - d) / 10 {
				return false;
			}
			val = val * 10 + d;
			pos += 1;
		}
		if neg {
			if val == 0x8000000000000000 {
				*out = (0x8000000000000000 cast u64) bitcast _;
			} else {
				*out = -((val cast i64));
			}
		} else {
			*out = val cast _;
		}
		true
	}

		/// Parses a TOML 1.0 floating-point literal into `out`.
		pub export fn float(s []u8, out *mut f64) bool {
		if s.len == 0 {
			return false;
		}
		let mut pos usize = 0;
		let mut neg = false;
		if s[0] == '+' || s[0] == '-' {
			neg = s[0] == '-';
			pos = 1;
		}
		if pos >= s.len || s[pos] == '_' || s[s.len - 1] == '_' {
			return false;
		}
		if !is_digit(s[pos]) {
			return false;
		}
		if s[pos] == '0' && pos + 1 < s.len && s[pos + 1] != '.' && s[pos + 1] != 'e'
			&& s[pos + 1] != 'E' {
			return false;
		}
		let mut val f64 = 0.0;
		let mut prev_us = false;
		for pos < s.len && (is_digit(s[pos]) || s[pos] == '_') {
			let b = s[pos];
			if b == '_' {
				if prev_us || pos + 1 >= s.len || !is_digit(s[pos + 1]) {
					return false;
				}
				prev_us = true;
			} else {
				prev_us = false;
				val = val * 10.0 + (((b - '0') cast f64));
			}
			pos += 1;
		}
		let mut has_dot_or_exp = false;
		if pos < s.len && s[pos] == '.' {
			has_dot_or_exp = true;
			pos += 1;
			if pos >= s.len || !is_digit(s[pos]) {
				return false;
			}
			let mut frac_div f64 = 10.0;
			prev_us = false;
			for pos < s.len && (is_digit(s[pos]) || s[pos] == '_') {
				let b = s[pos];
				if b == '_' {
					if prev_us || pos + 1 >= s.len || !is_digit(s[pos + 1]) {
						return false;
					}
					prev_us = true;
				} else {
					prev_us = false;
					val += (((b - '0') cast f64)) / frac_div;
					frac_div *= 10.0;
				}
				pos += 1;
			}
		}
		if pos < s.len && (s[pos] == 'e' || s[pos] == 'E') {
			has_dot_or_exp = true;
			pos += 1;
			let mut exp_neg = false;
			if pos < s.len && (s[pos] == '+' || s[pos] == '-') {
				exp_neg = s[pos] == '-';
				pos += 1;
			}
			if pos >= s.len || !is_digit(s[pos]) {
				return false;
			}
			let mut exp_val i32 = 0;
			prev_us = false;
			for pos < s.len && (is_digit(s[pos]) || s[pos] == '_') {
				let b = s[pos];
				if b == '_' {
					if prev_us || pos + 1 >= s.len || !is_digit(s[pos + 1]) {
						return false;
					}
					prev_us = true;
				} else {
					prev_us = false;
					if exp_val < 10000 {
						exp_val = exp_val * 10 + ((b - '0') cast i32);
					}
				}
				pos += 1;
			}
			let mut pow10 f64 = 1.0;
			let mut base f64 = 10.0;
			let mut e = exp_val;
			for e > 0 {
				if (e & 1) != 0 {
					pow10 *= base;
				}
				base *= base;
				e = e >> 1;
			}
			if exp_neg {
				val /= pow10;
			} else {
				val *= pow10;
			}
		}
		if !has_dot_or_exp || pos != s.len {
			return false;
		}
		*out = if neg { -val } else { val };
		true
	}
}
