mod math.trig;
import "std/math/trig.sl";

const let PI f64 = 3.141592653589793~;

/// Returns the sine of `x` in radians.
$[fn.abi(c), link.name]
export fn sin(x f64) f64 { std.math.trig.sin(x) }

/// Returns the single-precision sine of `x` in radians.
$[fn.abi(c), link.name]
export fn sinf(x f32) f32 { std.math.trig.sin(x) }

/// Returns the half-precision sine of `x` in radians.
$[fn.abi(c), link.name]
export fn sinf16(x f16) f16 { std.math.trig.sin(x cast f32) cast _ }

/// Returns the cosine of `x` in radians.
$[fn.abi(c), link.name]
export fn cos(x f64) f64 { std.math.trig.cos(x) }

/// Returns the single-precision cosine of `x` in radians.
$[fn.abi(c), link.name]
export fn cosf(x f32) f32 { std.math.trig.cos(x) }

/// Returns the half-precision cosine of `x` in radians.
$[fn.abi(c), link.name]
export fn cosf16(x f16) f16 { std.math.trig.cos(x cast f32) cast _ }

/// Returns the tangent of `x` in radians.
$[fn.abi(c), link.name]
export fn tan(x f64) f64 { std.math.trig.tan(x) }

/// Returns the single-precision tangent of `x` in radians.
$[fn.abi(c), link.name]
export fn tanf(x f32) f32 { std.math.trig.tan(x) }

/// Returns the half-precision tangent of `x` in radians.
$[fn.abi(c), link.name]
export fn tanf16(x f16) f16 { std.math.trig.tan(x cast f32) cast _ }

/// Returns the principal arc sine of `x` in radians.
$[fn.abi(c), link.name]
export fn asin(x f64) f64 { std.math.trig.asin(x) }

/// Returns the single-precision principal arc sine of `x` in radians.
$[fn.abi(c), link.name]
export fn asinf(x f32) f32 { std.math.trig.asin(x) }

/// Returns the half-precision principal arc sine of `x` in radians.
$[fn.abi(c), link.name]
export fn asinf16(x f16) f16 { std.math.trig.asin(x cast f32) cast _ }

/// Returns the principal arc cosine of `x` in radians.
$[fn.abi(c), link.name]
export fn acos(x f64) f64 { std.math.trig.acos(x) }

/// Returns the single-precision principal arc cosine of `x` in radians.
$[fn.abi(c), link.name]
export fn acosf(x f32) f32 { std.math.trig.acos(x) }

/// Returns the half-precision principal arc cosine of `x` in radians.
$[fn.abi(c), link.name]
export fn acosf16(x f16) f16 { std.math.trig.acos(x cast f32) cast _ }

/// Returns the principal arc tangent of `x` in radians.
$[fn.abi(c), link.name]
export fn atan(x f64) f64 { std.math.trig.atan(x) }

/// Returns the single-precision principal arc tangent of `x` in radians.
$[fn.abi(c), link.name]
export fn atanf(x f32) f32 { std.math.trig.atan(x) }

/// Returns the half-precision principal arc tangent of `x` in radians.
$[fn.abi(c), link.name]
export fn atanf16(x f16) f16 { std.math.trig.atan(x cast f32) cast _ }

/// Returns the arc tangent of `y / x` using the signs to determine the quadrant.
$[fn.abi(c), link.name]
export fn atan2(y f64, x f64) f64 { std.math.trig.atan2(y, x) }

/// Returns the single-precision arc tangent of `y / x` using the signs to determine the quadrant.
$[fn.abi(c), link.name]
export fn atan2f(y f32, x f32) f32 { std.math.trig.atan2(y, x) }

/// Returns the half-precision arc tangent of `y / x`.
$[fn.abi(c), link.name]
export fn atan2f16(y f16, x f16) f16 {
	std.math.trig.atan2(y cast f32, x cast f32) cast _
}

/// Returns `sin(pi * x)` for `float`.
$[fn.abi(c), link.name]
export fn sinpif(x f32) f32 { std.math.trig.sin((x cast f64) * PI) cast _ }

/// Returns `sin(pi * x)` for `_Float16`.
$[fn.abi(c), link.name]
export fn sinpif16(x f16) f16 { std.math.trig.sin((x cast f64) * PI) cast _ }

/// Returns `cos(pi * x)` for `float`.
$[fn.abi(c), link.name]
export fn cospif(x f32) f32 { std.math.trig.cos((x cast f64) * PI) cast _ }

/// Returns `cos(pi * x)` for `_Float16`.
$[fn.abi(c), link.name]
export fn cospif16(x f16) f16 { std.math.trig.cos((x cast f64) * PI) cast _ }

/// Returns `tan(pi * x)` for `float`.
$[fn.abi(c), link.name]
export fn tanpif(x f32) f32 { std.math.trig.tan((x cast f64) * PI) cast _ }

/// Returns `tan(pi * x)` for `_Float16`.
$[fn.abi(c), link.name]
export fn tanpif16(x f16) f16 { std.math.trig.tan((x cast f64) * PI) cast _ }

/// Returns `asin(x) / pi` for `double`.
$[fn.abi(c), link.name]
export fn asinpi(x f64) f64 { std.math.trig.asin(x) / PI }

/// Returns `asin(x) / pi` for `float`.
$[fn.abi(c), link.name]
export fn asinpif(x f32) f32 { (std.math.trig.asin(x cast f64) / PI) cast _ }

/// Returns `asin(x) / pi` for `_Float16`.
$[fn.abi(c), link.name]
export fn asinpif16(x f16) f16 { (std.math.trig.asin(x cast f64) / PI) cast _ }

/// Returns `acos(x) / pi` for `float`.
$[fn.abi(c), link.name]
export fn acospif(x f32) f32 { (std.math.trig.acos(x cast f64) / PI) cast _ }

/// Returns `acos(x) / pi` for `_Float16`.
$[fn.abi(c), link.name]
export fn acospif16(x f16) f16 { (std.math.trig.acos(x cast f64) / PI) cast _ }

/// Returns `atan(x) / pi` for `_Float16`.
$[fn.abi(c), link.name]
export fn atanpif16(x f16) f16 { (std.math.trig.atan(x cast f64) / PI) cast _ }
