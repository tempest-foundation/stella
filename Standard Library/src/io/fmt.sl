mod std.io.fmt;
import "./io.sl";
import "std/err.sl";
import "std/math/is.sl";
import "std/str/c.sl";

/// Byte-output helpers for formatting.
pub mod append {
	/// Emits bytes directly through a writer, completing short writes.
	pub fn bytes<W Writer>(output *mut W, source []u8) std.err.Code {
		std.io.all.write(output, source)
	}

	/// Writes one byte to the writer, completing short writes.
	pub fn byte<W Writer>(output *mut W, c u8) std.err.Code {
		let buf [1]u8 = [c];
		std.io.all.write(output, buf[..])
	}
}

/// Value formatting emitters.
pub mod emit {
	/// Writes an unsigned integer in the requested base.
	pub fn uint<W Writer>(output *mut W, mut value u64, base u8) std.err.Code {
		let mut buf [65]u8;
		let capacity usize = 65;
		let mut pos = capacity;
		let zero u64 = 0;
		let ten u64 = 10;
		let base64 u64 = base cast _;

		if value == zero {
			pos -= 1;
			buf[pos] = '0';
		} else {
			for value != zero {
				let digit = value % base64;
				value /= base64;
				pos -= 1;
				if digit < ten {
					buf[pos] = (digit + ('0' cast u64)) cast u8;
				} else {
					buf[pos] = (digit + ('a' cast u64) - ten) cast u8;
				}
			}
		}

		append.bytes(output, buf[pos..capacity])
	}

	/// Writes a signed integer in decimal notation.
	pub fn sint<W Writer>(output *mut W, value i64) std.err.Code {
		let zero i64 = 0;
		let mut n u64 = value cast _;
		if value < zero {
			let sign_code std.err.Code = append.byte(output, '-');
			if sign_code != .Success {
				return sign_code;
			}
			let uzero u64 = 0;
			n = uzero -% n;
		}
		uint(output, n, 10)
	}

	/// Writes an unsigned value as exactly six decimal digits, including leading zeroes.
	/// The formatter uses this for the fractional part of `%f64` output.
	pub fn fraction6<W Writer>(output *mut W, mut value u64) std.err.Code {
		let mut buf [6]u8;
		let ten u64 = 10;
		let mut pos usize = 6;
		for pos != 0 {
			pos -= 1;
			buf[pos] = ((value % ten) + ('0' cast u64)) cast u8;
			value /= ten;
		}
		append.bytes(output, buf[..])
	}

	/// Writes a floating-point value in scientific notation.
	pub fn scientific_float<W Writer>(output *mut W, value f64) std.err.Code {
		let mut mantissa = value;
		let mut exponent i32 = 0;
		for mantissa >= 10.0 {
			mantissa /= 10.0;
			exponent += 1;
		}
		for mantissa < 1.0 {
			mantissa *= 10.0;
			exponent -= 1;
		}
		let mut rounded u64 = (mantissa * 1000000.0 + 0.5) cast _;
		if rounded >= 10000000 {
			rounded = 1000000;
			exponent += 1;
		}
		let whole = rounded / 1000000;
		let fraction = rounded % 1000000;
		let whole_code = uint(output, whole, 10);
		if whole_code != .Success {
			return whole_code;
		}
		let decimal_code std.err.Code = append.byte(output, '.');
		if decimal_code != .Success {
			return decimal_code;
		}
		let fraction_code = fraction6(output, fraction);
		if fraction_code != .Success {
			return fraction_code;
		}
		let exponent_code std.err.Code = append.byte(output, 'e');
		if exponent_code != .Success {
			return exponent_code;
		}
		if exponent < 0 {
			let negative_sign_code std.err.Code = append.byte(output, '-');
			if negative_sign_code != .Success {
				return negative_sign_code;
			}
		} else {
			let positive_sign_code std.err.Code = append.byte(output, '+');
			if positive_sign_code != .Success {
				return positive_sign_code;
			}
		}
		let mut exponent_magnitude u64 = exponent cast _;
		if exponent < 0 {
			exponent_magnitude = (0 cast u64) -% exponent_magnitude;
		}
		uint(output, exponent_magnitude, 10)
	}

	/// Formats an `f64` value with six fractional digits.
	/// Uses scientific notation for values outside the unsigned integer range.
	$!opt.inline
	pub fn float<W Writer>(output *mut W, mut value f64) std.err.Code {
		let zero f64 = 0.0;
		let half f64 = 0.5;
		let scale f64 = 1000000.0;
		let scale_int u64 = 1000000;
		if value != value {
			let nan_first_code std.err.Code = append.byte(output, 'n');
			if nan_first_code != .Success {
				return nan_first_code;
			}
			let nan_middle_code std.err.Code = append.byte(output, 'a');
			if nan_middle_code != .Success {
				return nan_middle_code;
			}
			let nan_last_code std.err.Code = append.byte(output, 'n');
			if nan_last_code != .Success {
				return nan_last_code;
			}
			return .Success;
		}
		let negative = std.math.is.signbit(value);
		if std.math.is.inf(value) {
			if negative {
				let infinity_sign_code std.err.Code = append.byte(output, '-');
				if infinity_sign_code != .Success {
					return infinity_sign_code;
				}
			}
			let infinity_first_code std.err.Code = append.byte(output, 'i');
			if infinity_first_code != .Success {
				return infinity_first_code;
			}
			let infinity_middle_code std.err.Code = append.byte(output, 'n');
			if infinity_middle_code != .Success {
				return infinity_middle_code;
			}
			let infinity_last_code std.err.Code = append.byte(output, 'f');
			if infinity_last_code != .Success {
				return infinity_last_code;
			}
			return .Success;
		}

		if negative {
			value = zero - value;
		}
		if negative {
			let negative_sign_code std.err.Code = append.byte(output, '-');
			if negative_sign_code != .Success {
				return negative_sign_code;
			}
		}
		if value >= 18446744073709551616.0 {
			return scientific_float(output, value);
		}

		let mut whole u64 = value cast _;
		let fraction = value - (whole cast f64);
		let mut fraction_int u64 = (fraction * scale + half) cast _;
		if fraction_int == scale_int {
			whole += 1;
			fraction_int = 0;
		}

		let whole_code = uint(output, whole, 10);
		if whole_code != .Success {
			return whole_code;
		}
		let decimal_code std.err.Code = append.byte(output, '.');
		if decimal_code != .Success {
			return decimal_code;
		}
		fraction6(output, fraction_int)
	}

	/// Formats `value` directly into `output` according to format specifier `spec`.
	$!opt.inline
	pub fn value<W Writer, T i>(output *mut W, value T, spec u8) std.err.Code {
		if spec == 'x' {
			uint(output, value cast u64, 16)
		} else if spec == 'c' {
			append.byte(output, value cast u8)
		} else if spec == 0 {
			sint(output, value cast i64)
		} else {
			.InvalidArgument
		}
	}

	/// Formats an unsigned integer directly into `output` according to format specifier `spec`.
	$!opt.inline
	pub fn value<W Writer, T u>(output *mut W, value T, spec u8) std.err.Code {
		if spec == 'x' {
			uint(output, value cast u64, 16)
		} else if spec == 'c' {
			append.byte(output, value cast u8)
		} else if spec == 0 {
			uint(output, value cast u64, 10)
		} else {
			.InvalidArgument
		}
	}

	/// Formats a floating-point value directly into `output` according to format specifier `spec`.
	$!opt.inline
	pub fn value<W Writer, T f>(output *mut W, value T, spec u8) std.err.Code {
		if spec == 0 {
			float(output, value cast f64)
		} else {
			.InvalidArgument
		}
	}

	/// Formats a boolean directly into `output` according to format specifier `spec`.
	$!opt.inline
	pub fn value<W Writer>(output *mut W, value bool, spec u8) std.err.Code {
		if spec == 0 {
			if value {
				append.bytes(output, "true")
			} else {
				append.bytes(output, "false")
			}
		} else {
			.InvalidArgument
		}
	}

	/// Formats a byte slice directly into `output` according to format specifier `spec`.
	$!opt.inline
	pub fn value<W Writer>(output *mut W, value []u8, spec u8) std.err.Code {
		if spec == 0 {
			if value.len > 0 {
				append.bytes(output, value)
			} else {
				.Success
			}
		} else {
			.InvalidArgument
		}
	}

	/// Formats a NUL-terminated C string directly into `output` according to `spec`.
	$!opt.inline
	pub fn value<W Writer>(output *mut W, value [*]u8, spec u8) std.err.Code {
		if spec == 0 || spec == 's' {
			append.bytes(output, std.str.c.from(value))
		} else {
			.InvalidArgument
		}
	}

	/// Formats a raw pointer directly into `output` according to format specifier `spec`.
	$!opt.inline
	pub fn value<W Writer>(output *mut W, value *opaque, spec u8) std.err.Code {
		if spec == 0 || spec == 'x' {
			if append.bytes(output, "0x") != .Success {
				return .InputOutputError;
			}
			uint(output, value cast usize cast u64, 16)
		} else {
			.InvalidArgument
		}
	}
}
