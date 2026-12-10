mod math.compare;
import "../types.sl";
import "manip.sl";
import "std/math/abs.sl";
import "std/math/is.sl";

fn zero_of<T f>() T { 0.0 cast _ }

mod fmax {
	pub fn gen<T f>(x T, y T, propagate_nan bool) T {
		if x != x || y != y {
			if propagate_nan {
				return x + y;
			}
			return if x != x { y } else { x };
		}
		if x == y {
			if x == zero_of<T>() && !std.math.is.signbit(x) {
				return x;
			}
			return y;
		}
		if x > y { x } else { y }
	}

	pub fn mag_gen<T f>(x T, y T, propagate_nan bool) T {
		if x != x || y != y {
			if propagate_nan {
				return x + y;
			}
			return if x != x { y } else { x };
		}
		let ax = std.math.abs(x);
		let ay = std.math.abs(y);
		if ax > ay { return x; }
		if ay > ax { return y; }
		gen<T>(x, y, propagate_nan)
	}
}

mod fmin {
	pub fn gen<T f>(x T, y T, propagate_nan bool) T {
		if x != x || y != y {
			if propagate_nan {
				return x + y;
			}
			return if x != x { y } else { x };
		}
		if x == y {
			if x == zero_of<T>() && std.math.is.signbit(x) {
				return x;
			}
			return y;
		}
		if x < y { x } else { y }
	}

	pub fn mag_gen<T f>(x T, y T, propagate_nan bool) T {
		if x != x || y != y {
			if propagate_nan {
				return x + y;
			}
			return if x != x { y } else { x };
		}
		let ax = std.math.abs(x);
		let ay = std.math.abs(y);
		if ax < ay { return x; }
		if ay < ax { return y; }
		gen<T>(x, y, propagate_nan)
	}
}

mod order {
	pub fn u64_val(bx u64, by u64, bits u32) types.int {
		let sign_bit = (1 cast u64) << ((bits - 1) cast u64);
		let mask = if bits == 64 { ~0 cast u64 } else { ((1 cast u64) << (bits cast u64)) - 1 };
		let kx = (if (bx & sign_bit) != 0 { ~bx } else { bx ^ sign_bit }) & mask;
		let ky = (if (by & sign_bit) != 0 { ~by } else { by ^ sign_bit }) & mask;
		if kx <= ky { 1 } else { 0 }
	}

	pub fn gen<T f>(x T, y T) types.int {
		let bx = math.manip.u64_bits.from_float(x);
		let by = math.manip.u64_bits.from_float(y);
		u64_val(bx, by, @of.bits(T) cast u32)
	}

	pub fn mag_gen<T f>(x T, y T) types.int {
		gen(std.math.abs(x), std.math.abs(y))
	}
}

/// Returns the maximum of `x` and `y`, propagating NaN.
$[fn.abi(c), link.name]
export fn fmaximum(x f64, y f64) f64 { fmax.gen(x, y, true) }

/// Returns the single-precision maximum of `x` and `y`, propagating NaN.
$[fn.abi(c), link.name]
export fn fmaximumf(x f32, y f32) f32 { fmax.gen(x, y, true) }

/// Returns the half-precision maximum of `x` and `y`, propagating NaN.
$[fn.abi(c), link.name]
export fn fmaximumf16(x f16, y f16) f16 { fmax.gen(x, y, true) }

/// Returns the maximum of `x` and `y`, treating NaN as missing data.
$[fn.abi(c), link.name]
export fn fmaximum_num(x f64, y f64) f64 { fmax.gen(x, y, false) }

/// Returns the single-precision maximum of `x` and `y`, treating NaN as missing.
$[fn.abi(c), link.name]
export fn fmaximum_numf(x f32, y f32) f32 { fmax.gen(x, y, false) }

/// Returns the half-precision maximum of `x` and `y`, treating NaN as missing.
$[fn.abi(c), link.name]
export fn fmaximum_numf16(x f16, y f16) f16 { fmax.gen(x, y, false) }

/// Returns the value with larger magnitude, propagating NaN.
$[fn.abi(c), link.name]
export fn fmaximum_mag(x f64, y f64) f64 { fmax.mag_gen(x, y, true) }

/// Returns the single-precision value with larger magnitude, propagating NaN.
$[fn.abi(c), link.name]
export fn fmaximum_magf(x f32, y f32) f32 { fmax.mag_gen(x, y, true) }

/// Returns the half-precision value with larger magnitude, propagating NaN.
$[fn.abi(c), link.name]
export fn fmaximum_magf16(x f16, y f16) f16 { fmax.mag_gen(x, y, true) }

/// Returns the value with larger magnitude, treating NaN as missing.
$[fn.abi(c), link.name]
export fn fmaximum_mag_num(x f64, y f64) f64 { fmax.mag_gen(x, y, false) }

/// Returns the single-precision value with larger magnitude, treating NaN as missing.
$[fn.abi(c), link.name]
export fn fmaximum_mag_numf(x f32, y f32) f32 { fmax.mag_gen(x, y, false) }

/// Returns the half-precision value with larger magnitude, treating NaN as missing.
$[fn.abi(c), link.name]
export fn fmaximum_mag_numf16(x f16, y f16) f16 { fmax.mag_gen(x, y, false) }

/// Returns the minimum of `x` and `y`, propagating NaN.
$[fn.abi(c), link.name]
export fn fminimum(x f64, y f64) f64 { fmin.gen(x, y, true) }

/// Returns the single-precision minimum of `x` and `y`, propagating NaN.
$[fn.abi(c), link.name]
export fn fminimumf(x f32, y f32) f32 { fmin.gen(x, y, true) }

/// Returns the half-precision minimum of `x` and `y`, propagating NaN.
$[fn.abi(c), link.name]
export fn fminimumf16(x f16, y f16) f16 { fmin.gen(x, y, true) }

/// Returns the minimum of `x` and `y`, treating NaN as missing data.
$[fn.abi(c), link.name]
export fn fminimum_num(x f64, y f64) f64 { fmin.gen(x, y, false) }

/// Returns the single-precision minimum of `x` and `y`, treating NaN as missing.
$[fn.abi(c), link.name]
export fn fminimum_numf(x f32, y f32) f32 { fmin.gen(x, y, false) }

/// Returns the half-precision minimum of `x` and `y`, treating NaN as missing.
$[fn.abi(c), link.name]
export fn fminimum_numf16(x f16, y f16) f16 { fmin.gen(x, y, false) }

/// Returns the value with smaller magnitude, propagating NaN.
$[fn.abi(c), link.name]
export fn fminimum_mag(x f64, y f64) f64 { fmin.mag_gen(x, y, true) }

/// Returns the single-precision value with smaller magnitude, propagating NaN.
$[fn.abi(c), link.name]
export fn fminimum_magf(x f32, y f32) f32 { fmin.mag_gen(x, y, true) }

/// Returns the half-precision value with smaller magnitude, propagating NaN.
$[fn.abi(c), link.name]
export fn fminimum_magf16(x f16, y f16) f16 { fmin.mag_gen(x, y, true) }

/// Returns the value with smaller magnitude, treating NaN as missing.
$[fn.abi(c), link.name]
export fn fminimum_mag_num(x f64, y f64) f64 { fmin.mag_gen(x, y, false) }

/// Returns the single-precision value with smaller magnitude, treating NaN as missing.
$[fn.abi(c), link.name]
export fn fminimum_mag_numf(x f32, y f32) f32 { fmin.mag_gen(x, y, false) }

/// Returns the half-precision value with smaller magnitude, treating NaN as missing.
$[fn.abi(c), link.name]
export fn fminimum_mag_numf16(x f16, y f16) f16 { fmin.mag_gen(x, y, false) }

/// Checks IEEE 754 totalOrder(`*x`, `*y`) for `double`.
$[fn.abi(c), link.name]
export fn totalorder(x *f64, y *f64) types.int { order.gen(*x, *y) }

/// Checks IEEE 754 totalOrder(`*x`, `*y`) for `float`.
$[fn.abi(c), link.name]
export fn totalorderf(x *f32, y *f32) types.int { order.gen(*x, *y) }

/// Checks IEEE 754 totalOrder(`*x`, `*y`) for `_Float16`.
$[fn.abi(c), link.name]
export fn totalorderf16(x *f16, y *f16) types.int { order.gen(*x, *y) }

/// Checks IEEE 754 totalOrderMag(`*x`, `*y`) for `double`.
$[fn.abi(c), link.name]
export fn totalordermag(x *f64, y *f64) types.int { order.mag_gen(*x, *y) }

/// Checks IEEE 754 totalOrderMag(`*x`, `*y`) for `float`.
$[fn.abi(c), link.name]
export fn totalordermagf(x *f32, y *f32) types.int { order.mag_gen(*x, *y) }

/// Checks IEEE 754 totalOrderMag(`*x`, `*y`) for `_Float16`.
$[fn.abi(c), link.name]
export fn totalordermagf16(x *f16, y *f16) types.int { order.mag_gen(*x, *y) }
