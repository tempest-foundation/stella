mod std.math.trig;
import "./abs.sl";
import "./is.sl";
import "./num.sl";
import "./sqrt.sl";

fn reduce_period<T f>(x T, period T) T {
	if x != x || std.math.is.inf(x) {
		return (x - x) / (x - x);
	}
	let negative = std.math.is.signbit(x);
	let mut value = std.math.abs(x);
	let mut scale = period;
	for let mut i u32 = 0; i < 1100; i += 1 {
		let next = scale + scale;
		if std.math.is.inf(next) || next > value {
			break;
		}
		scale = next;
	}
	for let mut i u32 = 0; i < 1100; i += 1 {
		if value >= scale {
			value -= scale;
		}
		if scale <= period {
			break;
		}
		scale /= (2 cast T);
	}
	if negative { -value } else { value }
}

mod kernel {
	pub fn sin<T f>(x T) T {
		let x2 = x * x;
		let mut p T = 0.0000000000000000000000386817017063068413~ cast _;
		p = 0.0000000000000000000195729410633912626~ cast T - x2 * p;
		p = 0.0000000000000000082206352466243295~ cast T - x2 * p;
		p = 0.0000000000000028114572543455206~ cast T - x2 * p;
		p = 0.000000000000764716373181981641~ cast T - x2 * p;
		p = 0.000000000160590438368216133~ cast T - x2 * p;
		p = 0.0000000250521083854417202~ cast T - x2 * p;
		p = 0.00000275573192239858925~ cast T - x2 * p;
		p = 0.000198412698412698413~ cast T - x2 * p;
		p = 0.00833333333333333333333333333333333333~ cast T - x2 * p;
		p = 0.166666666666666666666666666666666667~ cast T - x2 * p;
		x * ((1 cast T) - x2 * p)
	}

	pub fn cos<T f>(x T) T {
		let x2 = x * x;
		let mut p T = 0.000000000000000000000889679139245057408~ cast _;
		p = 0.000000000000000000411031762331216484~ cast T - x2 * p;
		p = 0.000000000000000156192069685862253~ cast T - x2 * p;
		p = 0.0000000000000477947733238738525~ cast T - x2 * p;
		p = 0.0000000000114707455977297245~ cast T - x2 * p;
		p = 0.00000000208767569878681002~ cast T - x2 * p;
		p = 0.000000275573192239858883~ cast T - x2 * p;
		p = 0.0000248015873015873016~ cast T - x2 * p;
		p = 0.00138888888888888888888888888888888888889~ cast T - x2 * p;
		p = 0.0416666666666666666666666666666666667~ cast T - x2 * p;
		(1 cast T) - x2 * ((0.5 cast T) - x2 * p)
	}
}

/// Returns the sine of `x`, measured in radians.
pub fn sin<T f>(x T) T {
	if x != x || std.math.is.inf(x) {
		return (x - x) / (x - x);
	}
	let p = std.math.num.PI;
	let mut r = reduce_period(x cast f64, p * 2.0);
	if r > p * 0.5 {
		r = p - r;
	}
	if r < -p * 0.5 {
		r = -p - r;
	}
	kernel.sin(r cast T)
}

/// Returns the cosine of `x`, measured in radians.
pub fn cos<T f>(x T) T {
	if x != x || std.math.is.inf(x) {
		return (x - x) / (x - x);
	}
	let p = std.math.num.PI;
	let mut r = reduce_period(x cast f64, p * 2.0);
	let mut sign f64 = 1.0;
	if r > p * 0.5 {
		r = p - r;
		sign = -sign;
	}
	if r < -p * 0.5 {
		r = -p - r;
		sign = -sign;
	}
	(sign cast T) * kernel.cos(r cast T)
}

fn atan_small<T f>(x T) T {
	let x2 = x * x;
	let mut term = x;
	let mut sum = x;

	for let mut i u32 = 3; i <= 41; i += 2 {
		term *= x2;
		if (i / 2) % 2 == 0 {
			sum += term / (i cast T);
		} else {
			sum -= term / (i cast T);
		}
	}
	sum
}

/// Returns the inverse tangent of `x` in radians.
pub fn atan<T f>(x T) T {
	if x != x {
		return x;
	}
	if std.math.is.inf(x) {
		let half_pi = (std.math.num.PI cast T) * (0.5 cast T);
		return if std.math.is.signbit(x) { -half_pi } else { half_pi };
	}
	let a = std.math.abs(x);
	let mut result T = 0;
	if a > (2.414213562373095048801688724209698079~ cast T) {
		result = (std.math.num.PI cast T) * (0.5 cast T) - atan_small((1 cast T) / a);
	} else if a > (0.414213562373095048801688724209698079~ cast T) {
		result = (std.math.num.PI cast T) * (0.25 cast T) - atan_small(
			((1 cast T) - a) / ((1 cast T) + a)
		);
	} else {
		result = atan_small(a);
	}
	if std.math.is.signbit(x) { -result } else { result }
}

/// Returns the tangent of `x`, measured in radians.
pub fn tan<T f>(x T) T {
	let c = cos(x);
	let s = sin(x);
	if c == 0 {
		let z = (1 cast T) / (0 cast T);
		return if std.math.is.signbit(s) { -z } else { z };
	}
	s / c
}

/// Returns the inverse sine of `x` in radians.
pub fn asin<T f>(x T) T {
	if x != x || std.math.is.inf(x) {
		return (x - x) / (x - x);
	}
	if x > (1 cast T) || x < (-1 cast T) {
		return (x - x) / (x - x);
	}
	if x == (1 cast T) {
		return (std.math.num.PI cast T) * (0.5 cast T);
	}
	if x == (-1 cast T) {
		return -(std.math.num.PI cast T) * (0.5 cast T);
	}
	let root = std.math.sqrt(((1 cast T) - x) * ((1 cast T) + x));
	atan2(x, root)
}

/// Returns the inverse cosine of `x` in radians.
pub fn acos<T f>(x T) T {
	if x != x || std.math.is.inf(x) || x > (1 cast T) || x < (-1 cast T) {
		return (x - x) / (x - x);
	}
	let root = std.math.sqrt(((1 cast T) - x) * ((1 cast T) + x));
	atan2(root, x)
}

/// Returns the angle of the point `(x, y)` in radians.
pub fn atan2<T f>(y T, x T) T {
	if y != y || x != x {
		return (y - y) / (y - y);
	}
	let z T = 0;
	let p T = std.math.num.PI cast _;
	if std.math.is.inf(y) && std.math.is.inf(x) {
		let quarter = p * (0.25 cast T);
		let three_quarter = p * (0.75 cast T);
		if x > z {
			return if std.math.is.signbit(y) { -quarter } else { quarter };
		}
		return if std.math.is.signbit(y) { -three_quarter } else { three_quarter };
	}
	if std.math.is.inf(y) {
		return if std.math.is.signbit(y) { -p * 0.5 } else { p * 0.5 };
	}
	if std.math.is.inf(x) {
		if x > z {
			return std.math.copysign(z, y);
		}
		return if std.math.is.signbit(y) { -p } else { p };
	}
	if x > z {
		return atan(y / x);
	}
	if x < z {
		return if std.math.is.signbit(y) { atan(y / x) - p } else { atan(y / x) + p };
	}
	if y > z {
		return p * 0.5;
	}
	if y < z {
		return -p * 0.5;
	}
	if x == z && y == z {
		if std.math.is.signbit(x) {
			return if std.math.is.signbit(y) { -p } else { p };
		}
		return std.math.copysign(z, y);
	}
	std.math.copysign(z, y)
}
