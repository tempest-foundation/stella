mod math.round;
import "../types.sl";
import "std/math/remainder.sl";
import "std/math/round.sl";

mod gen {
	pub fn rint(x f64) f64 {
		let f = std.math.round.floor(x);
		let d = x - f;
		if d > 0.5 { return f + 1.0; }
		if d < 0.5 { return f; }
		let half = f * 0.5;
		if std.math.round.floor(half) == half { f } else { f + 1.0 }
	}

	pub fn remquo(x f64, y f64, quo *mut types.int) f64 {
		let r = std.math.remainder.remainder(x, y);
		let q = rint((x - r) / y) cast i64;
		let mag = (if q < 0 { -q } else { q }) & 0x7;
		*quo = (if q < 0 { -mag } else { mag }) cast _;
		r
	}
}

/// Returns the largest integer value not greater than `x`.
$[fn.abi(c), link.name]
export fn floor(x f64) f64 { std.math.round.floor(x) }

/// Returns the largest integer value not greater than single-precision `x`.
$[fn.abi(c), link.name]
export fn floorf(x f32) f32 { std.math.round.floor(x) }

/// Returns the largest integer value not greater than half-precision `x`.
$[fn.abi(c), link.name]
export fn floorf16(x f16) f16 { std.math.round.floor(x cast f32) cast _ }

/// Returns the smallest integer value not less than `x`.
$[fn.abi(c), link.name]
export fn ceil(x f64) f64 { std.math.round.ceil(x) }

/// Returns the smallest integer value not less than single-precision `x`.
$[fn.abi(c), link.name]
export fn ceilf(x f32) f32 { std.math.round.ceil(x) }

/// Returns the smallest integer value not less than half-precision `x`.
$[fn.abi(c), link.name]
export fn ceilf16(x f16) f16 { std.math.round.ceil(x cast f32) cast _ }

/// Rounds `x` to the nearest integer, rounding halfway cases away from zero.
$[fn.abi(c), link.name]
export fn round(x f64) f64 { std.math.round.round(x) }

/// Rounds single-precision `x` to the nearest integer, halfway away from zero.
$[fn.abi(c), link.name]
export fn roundf(x f32) f32 { std.math.round.round(x) }

/// Rounds half-precision `x` to the nearest integer, halfway away from zero.
$[fn.abi(c), link.name]
export fn roundf16(x f16) f16 { std.math.round.round(x cast f32) cast _ }

/// Rounds `x` toward zero to the nearest integer value.
$[fn.abi(c), link.name]
export fn trunc(x f64) f64 { std.math.round.trunc(x) }

/// Rounds single-precision `x` toward zero to the nearest integer value.
$[fn.abi(c), link.name]
export fn truncf(x f32) f32 { std.math.round.trunc(x) }

/// Rounds half-precision `x` toward zero to the nearest integer value.
$[fn.abi(c), link.name]
export fn truncf16(x f16) f16 { std.math.round.trunc(x cast f32) cast _ }

/// Rounds `x` to nearest even integer.
$[fn.abi(c), link.name]
export fn roundeven(x f64) f64 { gen.rint(x) }

/// Rounds single-precision `x` to nearest even integer.
$[fn.abi(c), link.name]
export fn roundevenf(x f32) f32 { gen.rint(x cast f64) cast _ }

/// Rounds half-precision `x` to nearest even integer.
$[fn.abi(c), link.name]
export fn roundevenf16(x f16) f16 { gen.rint(x cast f64) cast _ }

/// Rounds `x` to an integer using the current rounding mode.
$[fn.abi(c), link.name]
export fn rint(x f64) f64 { gen.rint(x) }

/// Rounds single-precision `x` to an integer using the current rounding mode.
$[fn.abi(c), link.name]
export fn rintf(x f32) f32 { gen.rint(x cast f64) cast _ }

/// Rounds half-precision `x` to an integer using the current rounding mode.
$[fn.abi(c), link.name]
export fn rintf16(x f16) f16 { gen.rint(x cast f64) cast _ }

/// Rounds `x` to an integer without raising inexact.
$[fn.abi(c), link.name]
export fn nearbyint(x f64) f64 { gen.rint(x) }

/// Rounds single-precision `x` to an integer without raising inexact.
$[fn.abi(c), link.name]
export fn nearbyintf(x f32) f32 { gen.rint(x cast f64) cast _ }

/// Rounds half-precision `x` to an integer without raising inexact.
$[fn.abi(c), link.name]
export fn nearbyintf16(x f16) f16 { gen.rint(x cast f64) cast _ }

/// Rounds `x` to `long`.
$[fn.abi(c), link.name]
export fn lrint(x f64) types.long { gen.rint(x) cast _ }

/// Rounds single-precision `x` to `long`.
$[fn.abi(c), link.name]
export fn lrintf(x f32) types.long { gen.rint(x cast f64) cast _ }

/// Rounds half-precision `x` to `long`.
$[fn.abi(c), link.name]
export fn lrintf16(x f16) types.long { gen.rint(x cast f64) cast _ }

/// Rounds `x` to `long long`.
$[fn.abi(c), link.name]
export fn llrint(x f64) types.longlong { gen.rint(x) cast _ }

/// Rounds single-precision `x` to `long long`.
$[fn.abi(c), link.name]
export fn llrintf(x f32) types.longlong { gen.rint(x cast f64) cast _ }

/// Rounds half-precision `x` to `long long`.
$[fn.abi(c), link.name]
export fn llrintf16(x f16) types.longlong { gen.rint(x cast f64) cast _ }

/// Rounds `x` away from zero to `long`.
$[fn.abi(c), link.name]
export fn lround(x f64) types.long { std.math.round.round(x) cast _ }

/// Rounds single-precision `x` away from zero to `long`.
$[fn.abi(c), link.name]
export fn lroundf(x f32) types.long { std.math.round.round(x) cast _ }

/// Rounds half-precision `x` away from zero to `long`.
$[fn.abi(c), link.name]
export fn lroundf16(x f16) types.long { std.math.round.round(x cast f32) cast _ }

/// Rounds `x` away from zero to `long long`.
$[fn.abi(c), link.name]
export fn llround(x f64) types.longlong { std.math.round.round(x) cast _ }

/// Rounds single-precision `x` away from zero to `long long`.
$[fn.abi(c), link.name]
export fn llroundf(x f32) types.longlong { std.math.round.round(x) cast _ }

/// Rounds half-precision `x` away from zero to `long long`.
$[fn.abi(c), link.name]
export fn llroundf16(x f16) types.longlong { std.math.round.round(x cast f32) cast _ }

/// Rounds `x` to a signed integer of `width` bits using `rnd`.
$[fn.abi(c), link.name]
export fn fromfp(x f64, rnd types.int, width types.uint) types.intmax_t {
	let _ = rnd;
	let _ = width;
	gen.rint(x) cast _
}

/// Rounds single-precision `x` to a signed integer of `width` bits.
$[fn.abi(c), link.name]
export fn fromfpf(x f32, rnd types.int, width types.uint) types.intmax_t {
	let _ = rnd;
	let _ = width;
	gen.rint(x cast f64) cast _
}

/// Rounds half-precision `x` to a signed integer of `width` bits.
$[fn.abi(c), link.name]
export fn fromfpf16(x f16, rnd types.int, width types.uint) types.intmax_t {
	let _ = rnd;
	let _ = width;
	gen.rint(x cast f64) cast _
}

/// Rounds `x` to a signed integer of `width` bits, reporting inexact.
$[fn.abi(c), link.name]
export fn fromfpx(x f64, rnd types.int, width types.uint) types.intmax_t {
	fromfp(x, rnd, width)
}

/// Rounds single-precision `x` to a signed integer of `width` bits, reporting inexact.
$[fn.abi(c), link.name]
export fn fromfpxf(x f32, rnd types.int, width types.uint) types.intmax_t {
	fromfpf(x, rnd, width)
}

/// Rounds half-precision `x` to a signed integer of `width` bits, reporting inexact.
$[fn.abi(c), link.name]
export fn fromfpxf16(x f16, rnd types.int, width types.uint) types.intmax_t {
	fromfpf16(x, rnd, width)
}

/// Rounds `x` to an unsigned integer of `width` bits.
$[fn.abi(c), link.name]
export fn ufromfp(x f64, rnd types.int, width types.uint) types.uintmax_t {
	let _ = rnd;
	let _ = width;
	gen.rint(x) cast _
}

/// Rounds single-precision `x` to an unsigned integer of `width` bits.
$[fn.abi(c), link.name]
export fn ufromfpf(x f32, rnd types.int, width types.uint) types.uintmax_t {
	let _ = rnd;
	let _ = width;
	gen.rint(x cast f64) cast _
}

/// Rounds half-precision `x` to an unsigned integer of `width` bits.
$[fn.abi(c), link.name]
export fn ufromfpf16(x f16, rnd types.int, width types.uint) types.uintmax_t {
	let _ = rnd;
	let _ = width;
	gen.rint(x cast f64) cast _
}

/// Rounds `x` to an unsigned integer of `width` bits, reporting inexact.
$[fn.abi(c), link.name]
export fn ufromfpx(x f64, rnd types.int, width types.uint) types.uintmax_t {
	ufromfp(x, rnd, width)
}

/// Rounds single-precision `x` to an unsigned integer of `width` bits, reporting inexact.
$[fn.abi(c), link.name]
export fn ufromfpxf(x f32, rnd types.int, width types.uint) types.uintmax_t {
	ufromfpf(x, rnd, width)
}

/// Rounds half-precision `x` to an unsigned integer of `width` bits, reporting inexact.
$[fn.abi(c), link.name]
export fn ufromfpxf16(x f16, rnd types.int, width types.uint) types.uintmax_t {
	ufromfpf16(x, rnd, width)
}

/// Returns the floating-point remainder of `x / y`.
$[fn.abi(c), link.name]
export fn fmod(x f64, y f64) f64 { std.math.remainder.fmod(x, y) }

/// Returns the single-precision floating-point remainder of `x / y`.
$[fn.abi(c), link.name]
export fn fmodf(x f32, y f32) f32 { std.math.remainder.fmod(x, y) }

/// Returns the half-precision floating-point remainder of `x / y`.
$[fn.abi(c), link.name]
export fn fmodf16(x f16, y f16) f16 {
	std.math.remainder.fmod(x cast f32, y cast f32) cast _
}

/// Returns the IEEE 754 floating-point remainder of `x / y`.
$[fn.abi(c), link.name]
export fn remainder(x f64, y f64) f64 { std.math.remainder.remainder(x, y) }

/// Returns the single-precision IEEE 754 floating-point remainder of `x / y`.
$[fn.abi(c), link.name]
export fn remainderf(x f32, y f32) f32 { std.math.remainder.remainder(x, y) }

/// Returns the half-precision IEEE 754 floating-point remainder of `x / y`.
$[fn.abi(c), link.name]
export fn remainderf16(x f16, y f16) f16 {
	std.math.remainder.remainder(x cast f32, y cast f32) cast _
}

/// Returns the IEEE 754 remainder of `x / y` and stores low quotient bits in `*quo`.
$[fn.abi(c), link.name]
export fn remquo(x f64, y f64, quo *mut types.int) f64 { gen.remquo(x, y, quo) }

/// Returns the single-precision IEEE 754 remainder and quotient bits.
$[fn.abi(c), link.name]
export fn remquof(x f32, y f32, quo *mut types.int) f32 {
	gen.remquo(x cast f64, y cast f64, quo) cast _
}

/// Returns the half-precision IEEE 754 remainder and quotient bits.
$[fn.abi(c), link.name]
export fn remquof16(x f16, y f16, quo *mut types.int) f16 {
	gen.remquo(x cast f64, y cast f64, quo) cast _
}
