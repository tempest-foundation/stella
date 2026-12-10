mod stdfix.arith;
import "../types.sl";
import "std/math/exp.sl";

mod mul {
	pub fn u64_128(a u64, b u64, out_hi *mut u64) u64 {
		let a0 = a & 0xffffffff;
		let a1 = a >> 32;
		let b0 = b & 0xffffffff;
		let b1 = b >> 32;
		let p00 = a0 * b0;
		let p01 = a0 * b1;
		let p10 = a1 * b0;
		let p11 = a1 * b1;
		let mid = (p00 >> 32) + (p01 & 0xffffffff) + (p10 & 0xffffffff);
		let lo = (p00 & 0xffffffff) | (mid << 32);
		*out_hi = p11 + (p01 >> 32) + (p10 >> 32) + (mid >> 32);
		lo
	}

	mod shr {
		pub fn u<A u, B u>(a A, b B, fbit u64) u64 {
			let mut hi u64 = 0;
			let lo = u64_128(a cast u64, b cast u64, &hi);
			(hi << (64 - fbit)) | (lo >> fbit)
		}

		pub fn s<A i, B i>(a A, b B, fbit u64) i64 {
			let neg = (a < 0) != (b < 0);
			let res = u(u64_ops.abs_i64(a cast i64), u64_ops.abs_i64(b cast i64), fbit);
			if neg { -(res cast i64) } else { res cast i64 }
		}
	}
}

mod u64_ops {
	pub fn abs_i64(x i64) u64 {
		if x < 0 { (-(x + 1)) cast u64 + 1 } else { x cast u64 }
	}

	pub fn div_u128(hi u64, lo u64, d u64) u64 {
		if d == 0 {
			return 0;
		}
		if hi == 0 {
			return lo / d;
		}
		let mut r = hi % d;
		let mut q u64 = 0;
		let mut i u64 = 64;
		for i > 0 {
			i -= 1;
			let bit = (lo >> i) & 1;
			let carry = r >> 63;
			r = (r << 1) | bit;
			if carry != 0 || r >= d {
				r -= d;
				q |= (1 cast u64) << i;
			}
		}
		q
	}
}

mod shl_div {
	pub fn u<A u, B u>(a A, b B, fbit u64) u64 {
		let ua = a cast u64;
		let hi = ua >> (64 - fbit);
		let lo = ua << fbit;
		u64_ops.div_u128(hi, lo, b cast u64)
	}

	pub fn s<A i, B i>(a A, b B, fbit u64) i64 {
		if b == 0 {
			return 0;
		}
		let neg = (a < 0) != (b < 0);
		let res = u(u64_ops.abs_i64(a cast i64), u64_ops.abs_i64(b cast i64), fbit);
		if neg { -(res cast i64) } else { res cast i64 }
	}
}

mod exp_fixed {
	pub fn s<T i>(x T, fbit u64, min_v i64, max_v i64) i64 {
		let scale = ((1 cast u64) << fbit) cast f64;
		let y = std.math.exp.exp((x cast f64) / scale) * scale;
		if y >= (max_v cast f64) {
			return max_v;
		}
		if y <= (min_v cast f64) {
			return min_v;
		}
		y cast i64
	}

	pub fn u<T u>(x T, fbit u64, max_v u64) u64 {
		let scale = ((1 cast u64) << fbit) cast f64;
		let y = std.math.exp.exp((x cast f64) / scale) * scale;
		if y >= (max_v cast f64) {
			return max_v;
		}
		y cast u64
	}
}

/// Multiplies `int` `i` by `_Fract` `x` and returns `int`.
$[fn.abi(c), link.name]
export fn mulir(i types.int, x i16) types.int { mul.shr.s(i, x, 15) cast _ }

/// Multiplies `long` `i` by `long _Fract` `x` and returns `long`.
$[fn.abi(c), link.name]
export fn mulilr(i types.long, x i32) types.long { mul.shr.s(i, x, 31) cast _ }

/// Multiplies `int` `i` by `_Accum` `x` and returns `int`.
$[fn.abi(c), link.name]
export fn mulik(i types.int, x i32) types.int { mul.shr.s(i, x, 15) cast _ }

/// Multiplies `long` `i` by `long _Accum` `x` and returns `long`.
$[fn.abi(c), link.name]
export fn mulilk(i types.long, x i64) types.long { mul.shr.s(i, x, 31) cast _ }

/// Multiplies `unsigned int` `i` by `unsigned _Fract` `x`.
$[fn.abi(c), link.name]
export fn muliur(i types.uint, x u16) types.uint { mul.shr.u(i, x, 16) cast _ }

/// Multiplies `unsigned long` `i` by `unsigned long _Fract` `x`.
$[fn.abi(c), link.name]
export fn muliulr(i types.ulong, x u32) types.ulong { mul.shr.u(i, x, 32) cast _ }

/// Multiplies `unsigned int` `i` by `unsigned _Accum` `x`.
$[fn.abi(c), link.name]
export fn muliuk(i types.uint, x u32) types.uint { mul.shr.u(i, x, 16) cast _ }

/// Multiplies `unsigned long` `i` by `unsigned long _Accum` `x`.
$[fn.abi(c), link.name]
export fn muliulk(i types.ulong, x u64) types.ulong { mul.shr.u(i, x, 32) cast _ }

/// Divides `int` `i` by `_Fract` `x` and returns `int`.
$[fn.abi(c), link.name]
export fn divir(i types.int, x i16) types.int { shl_div.s(i, x, 15) cast _ }

/// Divides `long` `i` by `long _Fract` `x` and returns `long`.
$[fn.abi(c), link.name]
export fn divilr(i types.long, x i32) types.long { shl_div.s(i, x, 31) cast _ }

/// Divides `int` `i` by `_Accum` `x` and returns `int`.
$[fn.abi(c), link.name]
export fn divik(i types.int, x i32) types.int { shl_div.s(i, x, 15) cast _ }

/// Divides `long` `i` by `long _Accum` `x` and returns `long`.
$[fn.abi(c), link.name]
export fn divilk(i types.long, x i64) types.long { shl_div.s(i, x, 31) cast _ }

/// Divides `unsigned int` `i` by `unsigned _Fract` `x`.
$[fn.abi(c), link.name]
export fn diviur(i types.uint, x u16) types.uint { shl_div.u(i, x, 16) cast _ }

/// Divides `unsigned long` `i` by `unsigned long _Fract` `x`.
$[fn.abi(c), link.name]
export fn diviulr(i types.ulong, x u32) types.ulong { shl_div.u(i, x, 32) cast _ }

/// Divides `unsigned int` `i` by `unsigned _Accum` `x`.
$[fn.abi(c), link.name]
export fn diviuk(i types.uint, x u32) types.uint { shl_div.u(i, x, 16) cast _ }

/// Divides `unsigned long` `i` by `unsigned long _Accum` `x`.
$[fn.abi(c), link.name]
export fn diviulk(i types.ulong, x u64) types.ulong { shl_div.u(i, x, 32) cast _ }

/// Divides `int` `i` by `int` `j`, returning `_Fract`.
$[fn.abi(c), link.name]
export fn rdivi(i types.int, j types.int) i16 { shl_div.s(i, j, 15) cast _ }

/// Divides `long` `i` by `long` `j`, returning `long _Fract`.
$[fn.abi(c), link.name]
export fn lrdivi(i types.long, j types.long) i32 { shl_div.s(i, j, 31) cast _ }

/// Divides `int` `i` by `int` `j`, returning `_Accum`.
$[fn.abi(c), link.name]
export fn kdivi(i types.int, j types.int) i32 { shl_div.s(i, j, 15) cast _ }

/// Divides `long` `i` by `long` `j`, returning `long _Accum`.
$[fn.abi(c), link.name]
export fn lkdivi(i types.long, j types.long) i64 { shl_div.s(i, j, 31) cast _ }

/// Divides `unsigned int` `i` by `j`, returning `unsigned _Fract`.
$[fn.abi(c), link.name]
export fn urdivi(i types.uint, j types.uint) u16 { shl_div.u(i, j, 16) cast _ }

/// Divides `unsigned long` `i` by `j`, returning `unsigned long _Fract`.
$[fn.abi(c), link.name]
export fn ulrdivi(i types.ulong, j types.ulong) u32 { shl_div.u(i, j, 32) cast _ }

/// Divides `unsigned int` `i` by `j`, returning `unsigned _Accum`.
$[fn.abi(c), link.name]
export fn ukdivi(i types.uint, j types.uint) u32 { shl_div.u(i, j, 16) cast _ }

/// Divides `unsigned long` `i` by `j`, returning `unsigned long _Accum`.
$[fn.abi(c), link.name]
export fn ulkdivi(i types.ulong, j types.ulong) u64 { shl_div.u(i, j, 32) cast _ }

/// Divides `_Fract` `x` by `_Fract` `y`, returning `int`.
$[fn.abi(c), link.name]
export fn idivr(x i16, y i16) types.int { if y == 0 { 0 } else { (x / y) cast _ } }

/// Divides `long _Fract` `x` by `long _Fract` `y`, returning `long`.
$[fn.abi(c), link.name]
export fn idivlr(x i32, y i32) types.long { if y == 0 { 0 } else { (x / y) cast _ } }

/// Divides `_Accum` `x` by `_Accum` `y`, returning `int`.
$[fn.abi(c), link.name]
export fn idivk(x i32, y i32) types.int { if y == 0 { 0 } else { (x / y) cast _ } }

/// Divides `long _Accum` `x` by `long _Accum` `y`, returning `long`.
$[fn.abi(c), link.name]
export fn idivlk(x i64, y i64) types.long { if y == 0 { 0 } else { (x / y) cast _ } }

/// Divides `unsigned _Fract` `x` by `y`, returning `unsigned int`.
$[fn.abi(c), link.name]
export fn idivur(x u16, y u16) types.uint { if y == 0 { 0 } else { (x / y) cast _ } }

/// Divides `unsigned long _Fract` `x` by `y`, returning `unsigned long`.
$[fn.abi(c), link.name]
export fn idivulr(x u32, y u32) types.ulong { if y == 0 { 0 } else { (x / y) cast _ } }

/// Divides `unsigned _Accum` `x` by `y`, returning `unsigned int`.
$[fn.abi(c), link.name]
export fn idivuk(x u32, y u32) types.uint { if y == 0 { 0 } else { (x / y) cast _ } }

/// Divides `unsigned long _Accum` `x` by `y`, returning `unsigned long`.
$[fn.abi(c), link.name]
export fn idivulk(x u64, y u64) types.ulong { if y == 0 { 0 } else { (x / y) cast _ } }

/// Returns the exponential `e^x` for `short _Accum`.
$[fn.abi(c), link.name]
export fn exphk(x i16) i16 { exp_fixed.s(x, 7, -32768, 32767) cast _ }

/// Returns the exponential `e^x` for `_Accum`.
$[fn.abi(c), link.name]
export fn expk(x i32) i32 { exp_fixed.s(x, 15, -2147483648, 2147483647) cast _ }

/// Returns the exponential `e^x` for `unsigned short _Accum`.
$[fn.abi(c), link.name]
export fn expuhk(x u16) u16 { exp_fixed.u(x, 8, 65535) cast _ }

/// Returns the exponential `e^x` for `unsigned _Accum`.
$[fn.abi(c), link.name]
export fn expuk(x u32) u32 { exp_fixed.u(x, 16, 4294967295) cast _ }
