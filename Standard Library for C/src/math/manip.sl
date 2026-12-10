mod math.manip;
import "../types.sl";
import "std/math/abs.sl";
import "std/math/is.sl";
import "std/math/round.sl";

mod fp {
	pub const let ILOGB0 types.int = -0x7fffffff - 1;
	pub const let ILOGBNAN types.int = -0x7fffffff - 1;
	pub const let LLOGB0 types.long = -0x7fffffffffffffff - 1;
	pub const let LLOGBNAN types.long = -0x7fffffffffffffff - 1;
}

mod gen {
	pub fn frexp<T f>(x T, exp *mut types.int) T {
		if @of.bits(T) == 16 {
			return std.math.round.frexp(x cast f32, exp) cast _;
		}
		std.math.round.frexp(x, exp)
	}

	pub fn ldexp<T f>(x T, exp types.int) T {
		if @of.bits(T) == 16 {
			return std.math.round.ldexp(x cast f32, exp) cast _;
		}
		std.math.round.ldexp(x, exp)
	}

	pub fn modf<T f>(x T, iptr *mut T) T {
		if x != x {
			*iptr = x;
			return x;
		}
		if std.math.is.inf(x) {
			*iptr = x;
			return std.math.copysign(0.0 cast T, x);
		}
		let t = if @of.bits(T) == 16 {
			std.math.round.trunc(x cast f32) cast T
		} else {
			std.math.round.trunc(x)
		};
		*iptr = t;
		std.math.copysign(x - t, x)
	}

	pub fn ilogb<T f>(x T) types.int {
		if x == (0.0 cast T) {
			return fp.ILOGB0;
		}
		if x != x {
			return fp.ILOGBNAN;
		}
		if std.math.is.inf(x) {
			return 0x7fffffff;
		}
		let mut e types.int = 0;
		let _ = frexp(x, &e);
		e - 1
	}

	pub fn logb<T f>(x T) T {
		if x == (0.0 cast T) {
			return (-1.0 cast T) / (0.0 cast T);
		}
		if x != x {
			return x;
		}
		if std.math.is.inf(x) {
			return std.math.abs(x);
		}
		ilogb(x) cast _
	}

	pub fn nextafter<T f>(x T, y T) T {
		if x != x || y != y {
			return x + y;
		}
		if x == y {
			return y;
		}
		float_ops.step(x, y > x)
	}

	pub fn getpayload<T f>(x T) T {
		if x == x {
			return -1.0 cast _;
		}
		let b = u64_bits.from_float(x);
		if @of.bits(T) == 16 {
			return (b & 0x01ff) cast _;
		}
		if @of.bits(T) == 32 {
			return (b & 0x003fffff) cast _;
		}
		(b & 0x0007ffffffffffff) cast _
	}

	pub fn setpayload<T f>(res *mut T, pl T, signaling bool) types.int {
		if pl != pl || pl < (0.0 cast T) {
			*res = 0.0 cast _;
			return 1;
		}
		let u = pl cast u64;
		if (u cast T) != pl {
			*res = 0.0 cast _;
			return 1;
		}
		if @of.bits(T) == 16 {
			if u > 0x01ff || (signaling && u == 0) {
				*res = 0.0 cast _;
				return 1;
			}
			let qbit u64 = if signaling { 0 } else { 0x0200 };
			*res = float_ops.from_u64(0x7c00 | qbit | u);
			return 0;
		}
		if @of.bits(T) == 32 {
			if u > 0x003fffff || (signaling && u == 0) {
				*res = 0.0 cast _;
				return 1;
			}
			let qbit u64 = if signaling { 0 } else { 0x00400000 };
			*res = float_ops.from_u64(0x7f800000 | qbit | u);
			return 0;
		}
		if u > 0x0007ffffffffffff || (signaling && u == 0) {
			*res = 0.0 cast _;
			return 1;
		}
		let qbit u64 = if signaling { 0 } else { 0x0008000000000000 };
		*res = float_ops.from_u64(0x7ff0000000000000 | qbit | u);
		0
	}
}

/// Bit-level u64 float helpers.
pub mod u64_bits {
	/// Converts a floating-point value's bit representation into a 64-bit unsigned integer.
	pub fn from_float<T f>(x T) u64 {
		let v = x;
		if @of.bits(T) == 16 {
			return (*((&v) cast *u16)) cast _;
		}
		if @of.bits(T) == 32 {
			return (*((&v) cast *u32)) cast _;
		}
		*((&v) cast *u64)
	}

	/// Helper `next`.
	pub fn next(bits u64, up bool, sign_bit u64) u64 {
		let mag = bits & (~sign_bit);
		if mag == 0 {
			if up { return 1; }
			return sign_bit | 1;
		}
		let neg = (bits & sign_bit) != 0;
		if (up && !neg) || (!up && neg) {
			return bits + 1;
		}
		bits - 1
	}
}

mod float_ops {
	pub fn from_u64<T f>(b u64) T {
		let mut v T = 0.0 cast _;
		if @of.bits(T) == 16 {
			*((&v) cast *mut u16) = b cast _;
			return v;
		}
		if @of.bits(T) == 32 {
			*((&v) cast *mut u32) = b cast _;
			return v;
		}
		*((&v) cast *mut u64) = b;
		v
	}

	pub fn step<T f>(x T, up bool) T {
		if x != x {
			return x;
		}
		let b = u64_bits.from_float(x);
		if @of.bits(T) == 16 {
			if (b & 0x7fff) == 0x7c00 && ((b & 0x8000) != 0) == !up {
				return x;
			}
			return from_u64(u64_bits.next(b, up, 0x8000));
		}
		if @of.bits(T) == 32 {
			if (b & 0x7fffffff) == 0x7f800000 && ((b & 0x80000000) != 0) == !up {
				return x;
			}
			return from_u64(u64_bits.next(b, up, 0x80000000));
		}
		if (b & 0x7fffffffffffffff) == 0x7ff0000000000000
			&& ((b & 0x8000000000000000) != 0) == !up {
			return x;
		}
		from_u64(u64_bits.next(b, up, 0x8000000000000000))
	}
}

/// Breaks `x` into normalized fraction and integral power of 2.
$[fn.abi(c), link.name]
export fn frexp(x f64, exp *mut types.int) f64 { gen.frexp(x, exp) }

/// Breaks single-precision `x` into normalized fraction and integral power of 2.
$[fn.abi(c), link.name]
export fn frexpf(x f32, exp *mut types.int) f32 { gen.frexp(x, exp) }

/// Breaks half-precision `x` into normalized fraction and integral power of 2.
$[fn.abi(c), link.name]
export fn frexpf16(x f16, exp *mut types.int) f16 { gen.frexp(x, exp) }

/// Multiplies `x` by `2^exp`.
$[fn.abi(c), link.name]
export fn ldexp(x f64, exp types.int) f64 { gen.ldexp(x, exp) }

/// Multiplies single-precision `x` by `2^exp`.
$[fn.abi(c), link.name]
export fn ldexpf(x f32, exp types.int) f32 { gen.ldexp(x, exp) }

/// Multiplies half-precision `x` by `2^exp`.
$[fn.abi(c), link.name]
export fn ldexpf16(x f16, exp types.int) f16 { gen.ldexp(x, exp) }

/// Multiplies `x` by `2^exp`.
$[fn.abi(c), link.name]
export fn scalbn(x f64, exp types.int) f64 { gen.ldexp(x, exp) }

/// Multiplies single-precision `x` by `2^exp`.
$[fn.abi(c), link.name]
export fn scalbnf(x f32, exp types.int) f32 { gen.ldexp(x, exp) }

/// Multiplies half-precision `x` by `2^exp`.
$[fn.abi(c), link.name]
export fn scalbnf16(x f16, exp types.int) f16 { gen.ldexp(x, exp) }

/// Multiplies `x` by `2^exp` (`long` exponent).
$[fn.abi(c), link.name]
export fn scalbln(x f64, exp types.long) f64 { gen.ldexp(x, exp cast types.int) }

/// Multiplies single-precision `x` by `2^exp` (`long` exponent).
$[fn.abi(c), link.name]
export fn scalblnf(x f32, exp types.long) f32 { gen.ldexp(x, exp cast types.int) }

/// Multiplies half-precision `x` by `2^exp` (`long` exponent).
$[fn.abi(c), link.name]
export fn scalblnf16(x f16, exp types.long) f16 { gen.ldexp(x, exp cast types.int) }

/// Splits `x` into integral (`*iptr`) and fractional parts.
$[fn.abi(c), link.name]
export fn modf(x f64, iptr *mut f64) f64 { gen.modf(x, iptr) }

/// Splits single-precision `x` into integral (`*iptr`) and fractional parts.
$[fn.abi(c), link.name]
export fn modff(x f32, iptr *mut f32) f32 { gen.modf(x, iptr) }

/// Splits half-precision `x` into integral (`*iptr`) and fractional parts.
$[fn.abi(c), link.name]
export fn modff16(x f16, iptr *mut f16) f16 { gen.modf(x, iptr) }

/// Extracts the unbiased exponent of `x` as an `int`.
$[fn.abi(c), link.name]
export fn ilogb(x f64) types.int { gen.ilogb(x) }

/// Extracts the unbiased exponent of single-precision `x` as an `int`.
$[fn.abi(c), link.name]
export fn ilogbf(x f32) types.int { gen.ilogb(x) }

/// Extracts the unbiased exponent of half-precision `x` as an `int`.
$[fn.abi(c), link.name]
export fn ilogbf16(x f16) types.int { gen.ilogb(x) }

/// Extracts the unbiased exponent of `x` as a `long`.
$[fn.abi(c), link.name]
export fn llogb(x f64) types.long {
	if x == 0.0 { return fp.LLOGB0; }
	if x != x { return fp.LLOGBNAN; }
	if std.math.is.inf(x) { return 0x7fffffffffffffff; }
	gen.ilogb(x) cast _
}

/// Extracts the unbiased exponent of single-precision `x` as a `long`.
$[fn.abi(c), link.name]
export fn llogbf(x f32) types.long {
	if x == 0.0 { return fp.LLOGB0; }
	if x != x { return fp.LLOGBNAN; }
	if std.math.is.inf(x) { return 0x7fffffffffffffff; }
	gen.ilogb(x) cast _
}

/// Extracts the unbiased exponent of half-precision `x` as a `long`.
$[fn.abi(c), link.name]
export fn llogbf16(x f16) types.long {
	if x == 0.0 { return fp.LLOGB0; }
	if x != x { return fp.LLOGBNAN; }
	if std.math.is.inf(x) { return 0x7fffffffffffffff; }
	gen.ilogb(x) cast _
}

/// Extracts the unbiased exponent of `x` as a floating-point value.
$[fn.abi(c), link.name]
export fn logb(x f64) f64 { gen.logb(x) }

/// Extracts the unbiased exponent of single-precision `x`.
$[fn.abi(c), link.name]
export fn logbf(x f32) f32 { gen.logb(x) }

/// Extracts the unbiased exponent of half-precision `x`.
$[fn.abi(c), link.name]
export fn logbf16(x f16) f16 { gen.logb(x) }

/// Returns the next representable `double` from `x` toward `y`.
$[fn.abi(c), link.name]
export fn nextafter(x f64, y f64) f64 { gen.nextafter(x, y) }

/// Returns the next representable `float` from `x` toward `y`.
$[fn.abi(c), link.name]
export fn nextafterf(x f32, y f32) f32 { gen.nextafter(x, y) }

/// Returns the next representable `_Float16` from `x` toward `y`.
$[fn.abi(c), link.name]
export fn nextafterf16(x f16, y f16) f16 { gen.nextafter(x, y) }

/// Returns the next representable `double` greater than `x`.
$[fn.abi(c), link.name]
export fn nextup(x f64) f64 { float_ops.step(x, true) }

/// Returns the next representable `float` greater than `x`.
$[fn.abi(c), link.name]
export fn nextupf(x f32) f32 { float_ops.step(x, true) }

/// Returns the next representable `_Float16` greater than `x`.
$[fn.abi(c), link.name]
export fn nextupf16(x f16) f16 { float_ops.step(x, true) }

/// Returns the next representable `double` less than `x`.
$[fn.abi(c), link.name]
export fn nextdown(x f64) f64 { float_ops.step(x, false) }

/// Returns the next representable `float` less than `x`.
$[fn.abi(c), link.name]
export fn nextdownf(x f32) f32 { float_ops.step(x, false) }

/// Returns the next representable `_Float16` less than `x`.
$[fn.abi(c), link.name]
export fn nextdownf16(x f16) f16 { float_ops.step(x, false) }

/// Returns the next representable `double` from `x` toward `y`.
$[fn.abi(c), link.name]
export fn nexttoward(x f64, y f64) f64 { gen.nextafter(x, y) }

/// Returns the next representable `float` from `x` toward `y`.
$[fn.abi(c), link.name]
export fn nexttowardf(x f32, y f64) f32 {
	if x != x || y != y {
		return (x cast f64 + y) cast _;
	}
	let xf = x cast f64;
	if xf == y {
		return y cast _;
	}
	float_ops.step(x, y > xf)
}

/// Returns the next representable `_Float16` from `x` toward `y`.
$[fn.abi(c), link.name]
export fn nexttowardf16(x f16, y f64) f16 {
	if x != x || y != y {
		return (x cast f64 + y) cast _;
	}
	let xf = x cast f64;
	if xf == y {
		return y cast _;
	}
	float_ops.step(x, y > xf)
}

/// Canonicalizes `*x` into `*cx`.
$[fn.abi(c), link.name]
export fn canonicalize(cx *mut f64, x *f64) types.int {
	*cx = *x;
	0
}

/// Canonicalizes single-precision `*x` into `*cx`.
$[fn.abi(c), link.name]
export fn canonicalizef(cx *mut f32, x *f32) types.int {
	*cx = *x;
	0
}

/// Canonicalizes half-precision `*x` into `*cx`.
$[fn.abi(c), link.name]
export fn canonicalizef16(cx *mut f16, x *f16) types.int {
	*cx = *x;
	0
}

/// Extracts the NaN payload of `*x`, or `-1.0` if not NaN.
$[fn.abi(c), link.name]
export fn getpayload(x *f64) f64 { gen.getpayload(*x) }

/// Extracts the NaN payload of single-precision `*x`, or `-1.0f` if not NaN.
$[fn.abi(c), link.name]
export fn getpayloadf(x *f32) f32 { gen.getpayload(*x) }

/// Extracts the NaN payload of half-precision `*x`, or `-1.0` if not NaN.
$[fn.abi(c), link.name]
export fn getpayloadf16(x *f16) f16 { gen.getpayload(*x) }

/// Encodes a quiet NaN with payload `pl` into `*res`.
$[fn.abi(c), link.name]
export fn setpayload(res *mut f64, pl f64) types.int { gen.setpayload(res, pl, false) }

/// Encodes a single-precision quiet NaN with payload `pl` into `*res`.
$[fn.abi(c), link.name]
export fn setpayloadf(res *mut f32, pl f32) types.int { gen.setpayload(res, pl, false) }

/// Encodes a half-precision quiet NaN with payload `pl` into `*res`.
$[fn.abi(c), link.name]
export fn setpayloadf16(res *mut f16, pl f16) types.int { gen.setpayload(res, pl, false) }

/// Encodes a signaling NaN with payload `pl` into `*res`.
$[fn.abi(c), link.name]
export fn setpayloadsig(res *mut f64, pl f64) types.int { gen.setpayload(res, pl, true) }

/// Encodes a single-precision signaling NaN with payload `pl` into `*res`.
$[fn.abi(c), link.name]
export fn setpayloadsigf(res *mut f32, pl f32) types.int { gen.setpayload(res, pl, true) }

/// Encodes a half-precision signaling NaN with payload `pl` into `*res`.
$[fn.abi(c), link.name]
export fn setpayloadsigf16(res *mut f16, pl f16) types.int { gen.setpayload(res, pl, true) }
