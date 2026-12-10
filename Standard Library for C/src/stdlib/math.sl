mod stdlib.math;
import "../types.sl";
import "std/math/abs.sl";

/// Quotient and remainder returned by `div`.
$mem.repr(c)
pub struct DivT {
	quot types.int,
	rem types.int
}

/// Quotient and remainder returned by `ldiv`.
$mem.repr(c)
pub struct LDivT {
	quot types.long,
	rem types.long
}

/// Quotient and remainder returned by `lldiv`.
$mem.repr(c)
pub struct LLDivT {
	quot types.longlong,
	rem types.longlong
}

/// Computes the absolute value of an integer.
$[fn.abi(c), link.name]
export fn abs(j types.int) types.int {
	std.math.abs(j)
}

/// Computes the absolute value of a `long` integer.
$[fn.abi(c), link.name]
export fn labs(j types.long) types.long {
	std.math.abs(j)
}

/// Computes the absolute value of a `long long` integer.
$[fn.abi(c), link.name]
export fn llabs(j types.longlong) types.longlong {
	std.math.abs(j)
}

/// Computes quotient and remainder of `numer / denom` for `int`.
$[fn.abi(c), link.name]
export fn div(numer types.int, denom types.int) DivT {
	.{ quot = numer / denom, rem = numer % denom }
}

/// Computes quotient and remainder of `numer / denom` for `long`.
$[fn.abi(c), link.name]
export fn ldiv(numer types.long, denom types.long) LDivT {
	.{ quot = numer / denom, rem = numer % denom }
}

/// Computes quotient and remainder of `numer / denom` for `long long`.
$[fn.abi(c), link.name]
export fn lldiv(numer types.longlong, denom types.longlong) LLDivT {
	.{ quot = numer / denom, rem = numer % denom }
}
