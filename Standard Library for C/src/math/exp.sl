mod math.exp;
import "std/math/abs.sl";
import "std/math/exp.sl";
import "std/math/pow.sl";
import "std/math/trig.sl";

const let LN10 f64 = 2.302585092994046~;

const let LOG_SQRT_2PI f64 = 0.9189385332046727~;

const let PI f64 = 3.1415926535897932~;

mod gen {
	pub fn erf(x f64) f64 {
		let ax = std.math.abs(x);
		let c f64 = 0.3275911~;
		let one f64 = 1.0;
		let t = one / (one + c * ax);
		let a1 f64 = 0.254829592~;
		let a2 f64 = -0.284496736~;
		let a3 f64 = 1.421413741~;
		let a4 f64 = -1.453152027~;
		let a5 f64 = 1.061405429~;
		let poly = ((((a5 * t + a4) * t + a3) * t + a2) * t + a1) * t;
		let y = 1.0 - poly * std.math.exp.exp(-ax * ax);
		if x < 0.0 { -y } else { y }
	}

	pub fn lgamma(x f64) f64 {
		if x != x {
			return x;
		}
		if x <= 0.0 {
			let f = x - (x cast i64 cast f64);
			if f == 0.0 {
				return 1.0 / 0.0;
			}
		}
		if x < 0.5 {
			let s = std.math.trig.sin(PI * x);
			let abs_s = std.math.abs(s);
			return std.math.exp.log(PI / abs_s) - lgamma(1.0 - x);
		}
		let z = x - 1.0;
		let mut acc f64 = 0.9999999999998099~;
		let c1 f64 = 676.5203681218851~;
		let c2 f64 = -1259.1392167224028~;
		let c3 f64 = 771.3234287776531~;
		let c4 f64 = -176.6150291621406~;
		let c5 f64 = 12.507343278686905~;
		let c6 f64 = -0.13857109526572012~;
		let c7 f64 = 0.000009984369578019572~;
		let c8 f64 = 0.00000015056327351493116~;
		acc += c1 / (z + 1.0);
		acc += c2 / (z + 2.0);
		acc += c3 / (z + 3.0);
		acc += c4 / (z + 4.0);
		acc += c5 / (z + 5.0);
		acc += c6 / (z + 6.0);
		acc += c7 / (z + 7.0);
		acc += c8 / (z + 8.0);
		let t = z + 7.5;
		LOG_SQRT_2PI + (z + 0.5) * std.math.exp.log(t) - t + std.math.exp.log(acc)
	}
}

/// Returns the base-e exponential of `x`.
$[fn.abi(c), link.name]
export fn exp(x f64) f64 { std.math.exp.exp(x) }

/// Returns the single-precision base-e exponential of `x`.
$[fn.abi(c), link.name]
export fn expf(x f32) f32 { std.math.exp.exp(x) }

/// Returns the half-precision base-e exponential of `x`.
$[fn.abi(c), link.name]
export fn expf16(x f16) f16 { std.math.exp.exp(x cast f32) cast _ }

/// Returns `2` raised to the power `x`.
$[fn.abi(c), link.name]
export fn exp2(x f64) f64 { std.math.exp.exp2(x) }

/// Returns single-precision `2` raised to the power `x`.
$[fn.abi(c), link.name]
export fn exp2f(x f32) f32 { std.math.exp.exp2(x) }

/// Returns half-precision `2` raised to the power `x`.
$[fn.abi(c), link.name]
export fn exp2f16(x f16) f16 { std.math.exp.exp2(x cast f32) cast _ }

/// Returns `10` raised to the power `x`.
$[fn.abi(c), link.name]
export fn exp10(x f64) f64 { std.math.pow(10.0, x) }

/// Returns single-precision `10` raised to the power `x`.
$[fn.abi(c), link.name]
export fn exp10f(x f32) f32 { std.math.pow(10.0 cast f32, x) }

/// Returns half-precision `10` raised to the power `x`.
$[fn.abi(c), link.name]
export fn exp10f16(x f16) f16 { std.math.pow(10.0 cast f32, x cast f32) cast _ }

/// Returns `exp(x) - 1` accurately for small `x`.
$[fn.abi(c), link.name]
export fn expm1(x f64) f64 { std.math.exp.expm1(x) }

/// Returns single-precision `exp(x) - 1` accurately for small `x`.
$[fn.abi(c), link.name]
export fn expm1f(x f32) f32 { std.math.exp.expm1(x) }

/// Returns half-precision `exp(x) - 1` accurately for small `x`.
$[fn.abi(c), link.name]
export fn expm1f16(x f16) f16 { std.math.exp.expm1(x cast f32) cast _ }

/// Returns `2^x - 1` for `float`.
$[fn.abi(c), link.name]
export fn exp2m1f(x f32) f32 { (std.math.exp.exp2(x cast f64) - 1.0) cast _ }

/// Returns `2^x - 1` for `_Float16`.
$[fn.abi(c), link.name]
export fn exp2m1f16(x f16) f16 { (std.math.exp.exp2(x cast f64) - 1.0) cast _ }

/// Returns `10^x - 1` for `float`.
$[fn.abi(c), link.name]
export fn exp10m1f(x f32) f32 { std.math.exp.expm1((x cast f64) * LN10) cast _ }

/// Returns `10^x - 1` for `_Float16`.
$[fn.abi(c), link.name]
export fn exp10m1f16(x f16) f16 { std.math.exp.expm1((x cast f64) * LN10) cast _ }

/// Returns the natural logarithm of `x`.
$[fn.abi(c), link.name]
export fn log(x f64) f64 { std.math.exp.log(x) }

/// Returns the single-precision natural logarithm of `x`.
$[fn.abi(c), link.name]
export fn logf(x f32) f32 { std.math.exp.log(x) }

/// Returns the half-precision natural logarithm of `x`.
$[fn.abi(c), link.name]
export fn logf16(x f16) f16 { std.math.exp.log(x cast f32) cast _ }

/// Returns the base-2 logarithm of `x`.
$[fn.abi(c), link.name]
export fn log2(x f64) f64 { std.math.exp.log2(x) }

/// Returns the single-precision base-2 logarithm of `x`.
$[fn.abi(c), link.name]
export fn log2f(x f32) f32 { std.math.exp.log2(x) }

/// Returns the half-precision base-2 logarithm of `x`.
$[fn.abi(c), link.name]
export fn log2f16(x f16) f16 { std.math.exp.log2(x cast f32) cast _ }

/// Returns `log2(1 + x)` for `_Float16`.
$[fn.abi(c), link.name]
export fn log2p1f16(x f16) f16 {
	(std.math.exp.log1p(x cast f64) / std.math.exp.log(2.0)) cast _
}

/// Returns the base-10 logarithm of `x`.
$[fn.abi(c), link.name]
export fn log10(x f64) f64 { std.math.exp.log10(x) }

/// Returns the single-precision base-10 logarithm of `x`.
$[fn.abi(c), link.name]
export fn log10f(x f32) f32 { std.math.exp.log10(x) }

/// Returns the half-precision base-10 logarithm of `x`.
$[fn.abi(c), link.name]
export fn log10f16(x f16) f16 { std.math.exp.log10(x cast f32) cast _ }

/// Returns `log10(1 + x)` for `_Float16`.
$[fn.abi(c), link.name]
export fn log10p1f16(x f16) f16 { (std.math.exp.log1p(x cast f64) / LN10) cast _ }

/// Returns `log(1 + x)` accurately for small `x`.
$[fn.abi(c), link.name]
export fn log1p(x f64) f64 { std.math.exp.log1p(x) }

/// Returns single-precision `log(1 + x)` accurately for small `x`.
$[fn.abi(c), link.name]
export fn log1pf(x f32) f32 { std.math.exp.log1p(x) }

/// Returns half-precision `log(1 + x)` accurately for small `x`.
$[fn.abi(c), link.name]
export fn log1pf16(x f16) f16 { std.math.exp.log1p(x cast f32) cast _ }

/// Returns the error function `erf(x)` for `float`.
$[fn.abi(c), link.name]
export fn erff(x f32) f32 { gen.erf(x cast f64) cast _ }

/// Returns the error function `erf(x)` for `_Float16`.
$[fn.abi(c), link.name]
export fn erff16(x f16) f16 { gen.erf(x cast f64) cast _ }

/// Returns the complementary error function `erfc(x)` for `_Float16`.
$[fn.abi(c), link.name]
export fn erfcf16(x f16) f16 { (1.0 - gen.erf(x cast f64)) cast _ }

/// Returns `ln(|Gamma(x)|)` for `double`.
$[fn.abi(c), link.name]
export fn lgamma(x f64) f64 { gen.lgamma(x) }

/// Returns `ln(|Gamma(x)|)` for `float`.
$[fn.abi(c), link.name]
export fn lgammaf(x f32) f32 { gen.lgamma(x cast f64) cast _ }

/// Returns `ln(|Gamma(x)|)` for `_Float16`.
$[fn.abi(c), link.name]
export fn lgammaf16(x f16) f16 { gen.lgamma(x cast f64) cast _ }
