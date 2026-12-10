mod front.lexer;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "std/mem.sl";
import "std/str.sl";

/// Represents the `Lexer` data structure.

/// Represents `ParsedInt`.
pub struct ParsedInt {
	ok bool,
	overflow bool,
	value u64
}

/// Numeric literal parsing helpers.
pub mod literal {
	/// Parsing helpers.
	pub mod parse {
		/// Executes `int`.
		pub fn int(s []u8) ParsedInt {
			let mut r ParsedInt = .{ ok = false, overflow = false, value = 0 };
			if s.len == 0 {
				return r;
			}
			let mut begin usize = 0;
			let mut base u64 = 10;
			if s.len > 2 && s[0] == '0' && s[1] == 'x' {
				begin = 2;
				base = 16;
			} else if s.len > 2 && s[0] == '0' && s[1] == 'o' {
				begin = 2;
				base = 8;
			} else if s.len > 2 && s[0] == '0' && s[1] == 'b' {
				begin = 2;
				base = 2;
			}

			let max_u64 = (0 cast u64) -% 1;
			let mut v u64 = 0;
			let mut had_digit = false;
			for let mut k usize = begin; k < s.len; k += 1 {
				let c = s[k];
				if c == '_' {
					continue;
				}
				if !char.digit.for_base(c, base cast u8) {
					return r;
				}
				let d = char.hex_val(c) cast u64;
				if v > (max_u64 / base) {
					r.overflow = true;
					v = max_u64;
					had_digit = true;
					continue;
				}
				let nv = v * base + d;
				if nv < v {
					r.overflow = true;
					v = max_u64;
				} else {
					v = nv;
				}
				had_digit = true;
			}
			r.ok = had_digit;
			r.value = v;
			r
		}

		/// Executes `float`.
		pub fn float(s []u8) f64 {
		if s.len == 0 {
			return 0.0;
		}
		let mut i usize = 0;
		let mut is_hex = false;
		if s.len > 2 && s[0] == '0' && s[1] == 'x' {
			is_hex = true;
			i = 2;
		}
		let base f64 = if is_hex { 16.0 } else { 10.0 };
		let mut val f64 = 0.0;

		for i < s.len {
			let c = s[i];
			if c == '_' {
				i += 1;
				continue;
			}
			let valid bool = if is_hex { char.digit.hex(c) } else { char.digit.dec(c) };
			if !valid {
				break;
			}
			val = val * base + ((char.hex_val(c) cast i32) cast f64);
			i += 1;
		}

		if i < s.len && s[i] == '.' {
			i += 1;
			let mut frac_scale = 1.0 / base;
			for i < s.len {
				let c = s[i];
				if c == '_' {
					i += 1;
					continue;
				}
				let valid bool = if is_hex { char.digit.hex(c) } else { char.digit.dec(c) };
				if !valid {
					break;
				}
				val = val + ((char.hex_val(c) cast i32) cast f64) * frac_scale;
				frac_scale = frac_scale / base;
				i += 1;
			}
		}

		if i < s.len
			&& ((is_hex && (s[i] == 'p' || s[i] == 'P'))
				|| (!is_hex && (s[i] == 'e' || s[i] == 'E'))) {
			i += 1;
			let mut exp_neg = false;
			if i < s.len && (s[i] == '+' || s[i] == '-') {
				exp_neg = s[i] == '-';
				i += 1;
			}
			let mut exp i32 = 0;
			for i < s.len {
				let c = s[i];
				if c == '_' {
					i += 1;
					continue;
				}
				if !char.digit.dec(c) {
					break;
				}
				if exp < 100000 {
					exp = exp * 10 + ((c - '0') cast i32);
				}
				i += 1;
			}
			if exp_neg {
				exp = -exp;
			}
			if is_hex {
				val = val * f64_pow.base2(exp);
			} else {
				val = val * f64_pow.base10(exp);
			}
		}
		val
		}
	}

	/// Floating-point power helpers.
	pub mod f64_pow {
		/// Executes `base10`.
		pub fn base10(mut exp i32) f64 {
			let mut res f64 = 1.0;
			let mut base f64 = 10.0;
			let neg = exp < 0;
			if neg {
				exp = -exp;
			}
			for exp > 0 {
				if (exp & 1) != 0 {
					res = res * base;
				}
				base = base * base;
				exp = exp >> 1;
			}
			if neg {
				return 1.0 / res;
			}
			res
		}

		/// Executes `base2`.
		pub fn base2(mut exp i32) f64 {
			let mut res f64 = 1.0;
			let mut base f64 = 2.0;
			let neg = exp < 0;
			if neg {
				exp = -exp;
			}
			for exp > 0 {
				if (exp & 1) != 0 {
					res = res * base;
				}
				base = base * base;
				exp = exp >> 1;
			}
			if neg {
				return 1.0 / res;
			}
			res
		}
	}
}
