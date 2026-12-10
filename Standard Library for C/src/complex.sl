mod complex;
import "std/math/exp.sl";
import "std/math/is.sl";
import "std/math/trig.sl";

$mem.repr(c)
struct Complex<T f> {
	re T,
	im T
}

mod gen {
	pub fn conj<T f>(z Complex<T>) Complex<T> {
		.{ re = z.re, im = -z.im }
	}

	pub fn cproj<T f>(z Complex<T>) Complex<T> {
		if std.math.is.inf(z.re) || std.math.is.inf(z.im) {
			let inf = (1.0 cast T) / (0.0 cast T);
			return .{ re = inf, im = std.math.copysign(0.0 cast T, z.im) };
		}
		z
	}
}

/// Returns the complex absolute value (magnitude) of `z`.
$[fn.abi(c), link.name]
export fn cabs(z Complex<f64>) f64 { std.math.exp.hypot(z.re, z.im) }

/// Returns the single-precision complex absolute value of `z`.
$[fn.abi(c), link.name]
export fn cabsf(z Complex<f32>) f32 { std.math.exp.hypot(z.re, z.im) }

/// Returns the phase angle (argument) of `z`.
$[fn.abi(c), link.name]
export fn carg(z Complex<f64>) f64 { std.math.trig.atan2(z.im, z.re) }

/// Returns the single-precision phase angle of `z`.
$[fn.abi(c), link.name]
export fn cargf(z Complex<f32>) f32 { std.math.trig.atan2(z.im, z.re) }

/// Returns the imaginary part of `z`.
$[fn.abi(c), link.name]
export fn cimag(z Complex<f64>) f64 { z.im }

/// Returns the single-precision imaginary part of `z`.
$[fn.abi(c), link.name]
export fn cimagf(z Complex<f32>) f32 { z.im }

/// Returns the half-precision imaginary part of `z`.
$[fn.abi(c), link.name]
export fn cimagf16(z Complex<f16>) f16 { z.im }

/// Returns the real part of `z`.
$[fn.abi(c), link.name]
export fn creal(z Complex<f64>) f64 { z.re }

/// Returns the single-precision real part of `z`.
$[fn.abi(c), link.name]
export fn crealf(z Complex<f32>) f32 { z.re }

/// Returns the half-precision real part of `z`.
$[fn.abi(c), link.name]
export fn crealf16(z Complex<f16>) f16 { z.re }

/// Returns the complex conjugate of `z`.
$[fn.abi(c), link.name]
export fn conj(z Complex<f64>) Complex<f64> { gen.conj(z) }

/// Returns the single-precision complex conjugate of `z`.
$[fn.abi(c), link.name]
export fn conjf(z Complex<f32>) Complex<f32> { gen.conj(z) }

/// Returns the half-precision complex conjugate of `z`.
$[fn.abi(c), link.name]
export fn conjf16(z Complex<f16>) Complex<f16> { gen.conj(z) }

/// Returns the projection of `z` onto the Riemann sphere.
$[fn.abi(c), link.name]
export fn cproj(z Complex<f64>) Complex<f64> { gen.cproj(z) }

/// Returns the single-precision projection of `z` onto the Riemann sphere.
$[fn.abi(c), link.name]
export fn cprojf(z Complex<f32>) Complex<f32> { gen.cproj(z) }

/// Returns the half-precision projection of `z` onto the Riemann sphere.
$[fn.abi(c), link.name]
export fn cprojf16(z Complex<f16>) Complex<f16> { gen.cproj(z) }
