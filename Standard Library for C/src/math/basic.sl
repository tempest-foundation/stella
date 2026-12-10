mod math.basic;
import "std/math/abs.sl";
import "std/math/comp.sl";
import "std/math/exp.sl";
import "std/math/pow.sl";
import "std/math/sqrt.sl";

fn fdim_impl<T f>(x T, y T) T {
	if x != x || y != y {
		return x + y;
	}
	if x > y { x - y } else { 0.0 cast _ }
}

/// Returns the absolute value of a double-precision float.
$[fn.abi(c), link.name]
export fn fabs(x f64) f64 { std.math.abs(x) }

/// Returns the absolute value of a single-precision float.
$[fn.abi(c), link.name]
export fn fabsf(x f32) f32 { std.math.abs(x) }

/// Returns the absolute value of a half-precision float.
$[fn.abi(c), link.name]
export fn fabsf16(x f16) f16 { std.math.abs(x) }

/// Returns the non-negative square root of `x`.
$[fn.abi(c), link.name]
export fn sqrt(x f64) f64 { std.math.sqrt(x) }

/// Returns the non-negative square root of single-precision `x`.
$[fn.abi(c), link.name]
export fn sqrtf(x f32) f32 { std.math.sqrt(x) }

/// Returns the non-negative square root of half-precision `x`.
$[fn.abi(c), link.name]
export fn sqrtf16(x f16) f16 { std.math.sqrt(x cast f32) cast _ }

/// Returns the reciprocal square root `1 / sqrt(x)` for `float`.
$[fn.abi(c), link.name]
export fn rsqrtf(x f32) f32 { (1.0 cast f32) / std.math.sqrt(x) }

/// Returns the reciprocal square root `1 / sqrt(x)` for `_Float16`.
$[fn.abi(c), link.name]
export fn rsqrtf16(x f16) f16 { ((1.0 cast f32) / std.math.sqrt(x cast f32)) cast _ }

/// Returns the real cube root of `x`.
$[fn.abi(c), link.name]
export fn cbrt(x f64) f64 { std.math.exp.cbrt(x) }

/// Returns the real cube root of single-precision `x`.
$[fn.abi(c), link.name]
export fn cbrtf(x f32) f32 { std.math.exp.cbrt(x) }

/// Returns the real cube root of half-precision `x`.
$[fn.abi(c), link.name]
export fn cbrtf16(x f16) f16 { std.math.exp.cbrt(x cast f32) cast _ }

/// Returns the Euclidean distance `sqrt(x*x + y*y)` without undue overflow.
$[fn.abi(c), link.name]
export fn hypot(x f64, y f64) f64 { std.math.exp.hypot(x, y) }

/// Returns the single-precision Euclidean distance `sqrtf(x*x + y*y)`.
$[fn.abi(c), link.name]
export fn hypotf(x f32, y f32) f32 { std.math.exp.hypot(x, y) }

/// Returns the half-precision Euclidean distance.
$[fn.abi(c), link.name]
export fn hypotf16(x f16, y f16) f16 {
	std.math.exp.hypot(x cast f32, y cast f32) cast _
}

/// Returns `x` raised to the power `y`.
$[fn.abi(c), link.name]
export fn pow(x f64, y f64) f64 { std.math.pow(x, y) }

/// Returns single-precision `x` raised to the power `y`.
$[fn.abi(c), link.name]
export fn powf(x f32, y f32) f32 { std.math.pow(x, y) }

/// Returns a value with the magnitude of `x` and the sign of `y`.
$[fn.abi(c), link.name]
export fn copysign(x f64, y f64) f64 { std.math.copysign(x, y) }

/// Returns a single-precision value with the magnitude of `x` and the sign of `y`.
$[fn.abi(c), link.name]
export fn copysignf(x f32, y f32) f32 { std.math.copysign(x, y) }

/// Returns a quiet double-precision NaN value.
$[fn.abi(c), link.name]
export fn nan(tagp ?[*]u8) f64 {
	let _ = tagp;
	(0x7ff8000000000000 cast u64) bitcast _
}

/// Returns a quiet single-precision NaN value.
$[fn.abi(c), link.name]
export fn nanf(tagp ?[*]u8) f32 {
	let _ = tagp;
	(0x7fc00000 cast u32) bitcast _
}

/// Returns the larger of `x` and `y`, treating NaN as missing data.
$[fn.abi(c), link.name]
export fn fmax(x f64, y f64) f64 { std.math.comp.max(x, y) }

/// Returns the larger of single-precision `x` and `y`, treating NaN as missing data.
$[fn.abi(c), link.name]
export fn fmaxf(x f32, y f32) f32 { std.math.comp.max(x, y) }

/// Returns the smaller of `x` and `y`, treating NaN as missing data.
$[fn.abi(c), link.name]
export fn fmin(x f64, y f64) f64 { std.math.comp.min(x, y) }

/// Returns the smaller of single-precision `x` and `y`, treating NaN as missing data.
$[fn.abi(c), link.name]
export fn fminf(x f32, y f32) f32 { std.math.comp.min(x, y) }

/// Returns the positive difference `max(x - y, 0)`.
$[fn.abi(c), link.name]
export fn fdim(x f64, y f64) f64 { fdim_impl(x, y) }

/// Returns the single-precision positive difference `max(x - y, 0)`.
$[fn.abi(c), link.name]
export fn fdimf(x f32, y f32) f32 { fdim_impl(x, y) }

/// Returns the half-precision positive difference `max(x - y, 0)`.
$[fn.abi(c), link.name]
export fn fdimf16(x f16, y f16) f16 { fdim_impl(x, y) }

/// Returns a half-precision value with the magnitude of `x` and sign of `y`.
$[fn.abi(c), link.name]
export fn copysignf16(x f16, y f16) f16 { std.math.copysign(x, y) }

/// Returns a quiet half-precision NaN value.
$[fn.abi(c), link.name]
export fn nanf16(tagp ?[*]u8) f16 {
	let _ = tagp;
	(0x7e00 cast u16) bitcast _
}

/// Returns the larger of half-precision `x` and `y`.
$[fn.abi(c), link.name]
export fn fmaxf16(x f16, y f16) f16 { std.math.comp.max(x, y) }

/// Returns the smaller of half-precision `x` and `y`.
$[fn.abi(c), link.name]
export fn fminf16(x f16, y f16) f16 { std.math.comp.min(x, y) }

/// Returns `x * y + z` for `double`.
$[fn.abi(c), link.name]
export fn fma(x f64, y f64, z f64) f64 { x * y + z }

/// Returns `x * y + z` for `float`.
$[fn.abi(c), link.name]
export fn fmaf(x f32, y f32, z f32) f32 { x * y + z }

/// Returns `x * y + z` for `_Float16`.
$[fn.abi(c), link.name]
export fn fmaf16(x f16, y f16, z f16) f16 {
	((x cast f32) * (y cast f32) + (z cast f32)) cast _
}

/// Narrowing addition `double + double -> float`.
$[fn.abi(c), link.name]
export fn fadd(x f64, y f64) f32 { (x + y) cast _ }

/// Narrowing subtraction `double - double -> float`.
$[fn.abi(c), link.name]
export fn fsub(x f64, y f64) f32 { (x - y) cast _ }

/// Narrowing multiplication `double * double -> float`.
$[fn.abi(c), link.name]
export fn fmul(x f64, y f64) f32 { (x * y) cast _ }

/// Narrowing division `double / double -> float`.
$[fn.abi(c), link.name]
export fn fdiv(x f64, y f64) f32 { (x / y) cast _ }

/// Narrowing fused multiply-add `double -> float`.
$[fn.abi(c), link.name]
export fn ffma(x f64, y f64, z f64) f32 { (x * y + z) cast _ }

/// Narrowing square root `double -> float`.
$[fn.abi(c), link.name]
export fn fsqrt(x f64) f32 { std.math.sqrt(x) cast _ }
