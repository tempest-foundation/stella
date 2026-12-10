mod std.math.is;

/// Reports whether an arithmetic value is NaN.
$fn.pure
pub fn nan<T f>(x T) bool {
	x != x
}

/// Reports whether an arithmetic value is positive or negative infinity.
$fn.pure
pub fn inf<T f>(x T) bool {
	let zero = x - x;
	if x == x && x != zero {
		let quotient = x / x;
		return quotient != quotient;
	}
	false
}

/// Reports whether `x` is finite.
$fn.pure
pub fn finite<T f>(x T) bool {
	x == x && !inf(x)
}

/// Reports whether `x` is either positive or negative zero.
$fn.pure
pub fn zero<T f>(x T) bool {
	x == x - x
}

/// Reports whether the sign bit of `x` is set, including for zero and NaN.
$fn.pure
pub fn signbit<T f>(x T) bool {
	let bits u<@of.bits(T)> = x bitcast _;
	let shift u<@of.bits(T)> = (@of.bits(T) - 1) cast _;
	(bits >> shift) != 0
}

/// Reports whether `x` is a finite non-zero normal value.
$fn.pure
pub fn normal<T f>(x T) bool {
	if !finite(x) || zero(x) {
		return false;
	}
	let a T = if x < x - x { -x } else { x };
	let mut minimum T;
	if @of.bits(T) == 16 {
		minimum = 6.103515625e-5 cast T;
	} else if @of.bits(T) == 32 {
		minimum = 1.1754943508222875e-38 cast T;
	} else {
		minimum = 2.2250738585072014e-308 cast T;
	}
	a >= minimum
}

/// Reports whether `x` is a finite non-zero subnormal value.
pub fn subnormal<T f>(x T) bool {
	if !finite(x) || zero(x) {
		return false;
	}
	let a T = if x < x - x { -x } else { x };
	let mut minimum T;
	if @of.bits(T) == 16 {
		minimum = 6.103515625e-5 cast T;
	} else if @of.bits(T) == 32 {
		minimum = 1.1754943508222875e-38 cast T;
	} else {
		minimum = 2.2250738585072014e-308 cast T;
	}
	a < minimum
}

/// Reports whether neither operand is NaN (an ordered comparison domain).
pub fn ordered<T f>(x T, y T) bool {
	x == x && y == y
}

/// Reports whether at least one operand is NaN.
pub fn unordered<T f>(x T, y T) bool {
	x != x || y != y
}
