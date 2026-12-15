mod std.math;
import "./abs.sl";
import "./exp.sl";
import "./is.sl";
import "./round.sl";

/// Raises an integer value to a non-negative integer power.
pub fn pow<T i | u>(base T, exponent usize) T {
	let one T = 1 cast _;
	let mut result = one;
	let mut b = base;
	let mut n = exponent;
	for n != 0 {
		if n % 2 != 0 {
			result *= b;
		}
		n /= 2;
		if n != 0 {
			b *= b;
		}
	}
	result
}

fn odd_integer<T f>(value T) bool {
	if value != std.math.round.trunc(value) {
		return false;
	}
	let half = std.math.round.trunc(value * (0.5 cast T));
	value - half * (2 cast T) != 0
}

/// Raises a floating-point value to a floating-point power.
pub fn pow<T f>(base T, exponent T) T {
	let zero T = 0 cast _;
	let one T = 1 cast _;
	if exponent == zero {
		return one;
	}
	if base == one {
		return one;
	}
	if exponent != exponent || base != base {
		return zero / zero;
	}
	if base == zero {
		if std.math.is.inf(exponent) {
			return if exponent < zero { one / zero } else { zero };
		}
		let negative_result = std.math.is.signbit(base) && odd_integer(exponent);
		if exponent < zero {
			let infinity_value = one / zero;
			return if negative_result { -infinity_value } else { infinity_value };
		}
		if negative_result {
			return -zero;
		}
		return zero;
	}
	if std.math.is.inf(exponent) {
		let a = std.math.abs(base);
		if a == one {
			return one;
		}
		if (a > one && exponent > zero) || (a < one && exponent < zero) {
			return one / zero;
		}
		return zero;
	}
	if std.math.is.inf(base) {
		let negative_result = std.math.is.signbit(base) && odd_integer(exponent);
		if exponent < zero {
			return if negative_result { -zero } else { zero };
		}
		let magnitude = std.math.abs(base);
		return if negative_result { -magnitude } else { magnitude };
	}
	if base < zero {
		let integral = std.math.round.trunc(exponent);
		if integral != exponent {
			return zero / zero;
		}
		let magnitude = std.math.exp.exp(exponent * std.math.exp.log(-base));
		return if odd_integer(integral) { -magnitude } else { magnitude };
	}
	std.math.exp.exp(exponent * std.math.exp.log(base))
}
