mod math.hyper;
import "std/math/hyper.sl";

/// Returns the hyperbolic sine of `x`.
$[fn.abi(c), link.name]
export fn sinh(x f64) f64 { std.math.hyper.sin(x) }

/// Returns the single-precision hyperbolic sine of `x`.
$[fn.abi(c), link.name]
export fn sinhf(x f32) f32 { std.math.hyper.sin(x) }

/// Returns the half-precision hyperbolic sine of `x`.
$[fn.abi(c), link.name]
export fn sinhf16(x f16) f16 { std.math.hyper.sin(x cast f32) cast _ }

/// Returns the hyperbolic cosine of `x`.
$[fn.abi(c), link.name]
export fn cosh(x f64) f64 { std.math.hyper.cos(x) }

/// Returns the single-precision hyperbolic cosine of `x`.
$[fn.abi(c), link.name]
export fn coshf(x f32) f32 { std.math.hyper.cos(x) }

/// Returns the half-precision hyperbolic cosine of `x`.
$[fn.abi(c), link.name]
export fn coshf16(x f16) f16 { std.math.hyper.cos(x cast f32) cast _ }

/// Returns the hyperbolic tangent of `x`.
$[fn.abi(c), link.name]
export fn tanh(x f64) f64 { std.math.hyper.tan(x) }

/// Returns the single-precision hyperbolic tangent of `x`.
$[fn.abi(c), link.name]
export fn tanhf(x f32) f32 { std.math.hyper.tan(x) }

/// Returns the half-precision hyperbolic tangent of `x`.
$[fn.abi(c), link.name]
export fn tanhf16(x f16) f16 { std.math.hyper.tan(x cast f32) cast _ }

/// Returns the inverse hyperbolic sine of `x`.
$[fn.abi(c), link.name]
export fn asinh(x f64) f64 { std.math.hyper.asin(x) }

/// Returns the single-precision inverse hyperbolic sine of `x`.
$[fn.abi(c), link.name]
export fn asinhf(x f32) f32 { std.math.hyper.asin(x) }

/// Returns the half-precision inverse hyperbolic sine of `x`.
$[fn.abi(c), link.name]
export fn asinhf16(x f16) f16 { std.math.hyper.asin(x cast f32) cast _ }

/// Returns the non-negative inverse hyperbolic cosine of `x`.
$[fn.abi(c), link.name]
export fn acosh(x f64) f64 { std.math.hyper.acos(x) }

/// Returns the single-precision non-negative inverse hyperbolic cosine of `x`.
$[fn.abi(c), link.name]
export fn acoshf(x f32) f32 { std.math.hyper.acos(x) }

/// Returns the half-precision non-negative inverse hyperbolic cosine of `x`.
$[fn.abi(c), link.name]
export fn acoshf16(x f16) f16 { std.math.hyper.acos(x cast f32) cast _ }

/// Returns the inverse hyperbolic tangent of `x`.
$[fn.abi(c), link.name]
export fn atanh(x f64) f64 { std.math.hyper.atan(x) }

/// Returns the single-precision inverse hyperbolic tangent of `x`.
$[fn.abi(c), link.name]
export fn atanhf(x f32) f32 { std.math.hyper.atan(x) }

/// Returns the half-precision inverse hyperbolic tangent of `x`.
$[fn.abi(c), link.name]
export fn atanhf16(x f16) f16 { std.math.hyper.atan(x cast f32) cast _ }
