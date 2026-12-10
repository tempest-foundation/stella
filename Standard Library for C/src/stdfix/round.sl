mod stdfix.round;
import "../types.sl";

fn abs_s<T i>(f T) T {
	let min_val = (1 cast T) << ((@of.bits(T) - 1) cast T);
	if f == min_val {
		return ~min_val;
	}
	if f < 0 { -f } else { f }
}

mod round {
	pub fn s<T i>(f T, n types.int, fbit types.int) T {
		if n >= fbit {
			return f;
		}
		let shift = if n < 0 { fbit } else { fbit - n };
		let half = (1 cast u64) << ((shift - 1) cast u64);
		let mask = ~(((1 cast u64) << (shift cast u64)) - 1);
		let bits = @of.bits(T) cast types.int;
		let max_u = if bits == 64 {
			0x7fffffffffffffff
		} else {
			((1 cast u64) << ((bits - 1) cast u64)) - 1
		};
		if f >= 0 {
			let v = f cast u64;
			let rounded = (v + half) & mask;
			if rounded > max_u {
				return max_u cast T;
			}
			return rounded cast T;
		}
		let mag = (-(f cast i64)) cast u64;
		let rounded = (mag + half) & mask;
		let min_mag = max_u + 1;
		if rounded >= min_mag {
			return ((1 cast T) << ((bits - 1) cast T));
		}
		(-(rounded cast i64)) cast T
	}

	pub fn u<T u>(f T, n types.int, fbit types.int) T {
		if n >= fbit {
			return f;
		}
		let shift = if n < 0 { fbit } else { fbit - n };
		let half = (1 cast u64) << ((shift - 1) cast u64);
		let mask = ~(((1 cast u64) << (shift cast u64)) - 1);
		let bits = @of.bits(T) cast types.int;
		let max_u = if bits == 64 { ~0 cast u64 } else { ((1 cast u64) << (bits cast u64)) - 1 };
		let v = f cast u64;
		if v > max_u - half {
			return max_u cast T;
		}
		let rounded = (v + half) & mask;
		if rounded > max_u {
			return max_u cast T;
		}
		rounded cast T
	}
}

/// Returns the saturating absolute value of `short _Fract` `f`.
$[fn.abi(c), link.name]
export fn abshr(f i8) i8 { abs_s(f) }

/// Returns the saturating absolute value of `_Fract` `f`.
$[fn.abi(c), link.name]
export fn absr(f i16) i16 { abs_s(f) }

/// Returns the saturating absolute value of `long _Fract` `f`.
$[fn.abi(c), link.name]
export fn abslr(f i32) i32 { abs_s(f) }

/// Returns the saturating absolute value of `short _Accum` `f`.
$[fn.abi(c), link.name]
export fn abshk(f i16) i16 { abs_s(f) }

/// Returns the saturating absolute value of `_Accum` `f`.
$[fn.abi(c), link.name]
export fn absk(f i32) i32 { abs_s(f) }

/// Returns the saturating absolute value of `long _Accum` `f`.
$[fn.abi(c), link.name]
export fn abslk(f i64) i64 { abs_s(f) }

/// Rounds `short _Fract` `f` to `n` fractional bits.
$[fn.abi(c), link.name]
export fn roundhr(f i8, n types.int) i8 { round.s(f, n, 7) }

/// Rounds `_Fract` `f` to `n` fractional bits.
$[fn.abi(c), link.name]
export fn roundr(f i16, n types.int) i16 { round.s(f, n, 15) }

/// Rounds `long _Fract` `f` to `n` fractional bits.
$[fn.abi(c), link.name]
export fn roundlr(f i32, n types.int) i32 { round.s(f, n, 31) }

/// Rounds `short _Accum` `f` to `n` fractional bits.
$[fn.abi(c), link.name]
export fn roundhk(f i16, n types.int) i16 { round.s(f, n, 7) }

/// Rounds `_Accum` `f` to `n` fractional bits.
$[fn.abi(c), link.name]
export fn roundk(f i32, n types.int) i32 { round.s(f, n, 15) }

/// Rounds `long _Accum` `f` to `n` fractional bits.
$[fn.abi(c), link.name]
export fn roundlk(f i64, n types.int) i64 { round.s(f, n, 31) }

/// Rounds `unsigned short _Fract` `f` to `n` fractional bits.
$[fn.abi(c), link.name]
export fn rounduhr(f u8, n types.int) u8 { round.u(f, n, 8) }

/// Rounds `unsigned _Fract` `f` to `n` fractional bits.
$[fn.abi(c), link.name]
export fn roundur(f u16, n types.int) u16 { round.u(f, n, 16) }

/// Rounds `unsigned long _Fract` `f` to `n` fractional bits.
$[fn.abi(c), link.name]
export fn roundulr(f u32, n types.int) u32 { round.u(f, n, 32) }

/// Rounds `unsigned short _Accum` `f` to `n` fractional bits.
$[fn.abi(c), link.name]
export fn rounduhk(f u16, n types.int) u16 { round.u(f, n, 8) }

/// Rounds `unsigned _Accum` `f` to `n` fractional bits.
$[fn.abi(c), link.name]
export fn rounduk(f u32, n types.int) u32 { round.u(f, n, 16) }

/// Rounds `unsigned long _Accum` `f` to `n` fractional bits.
$[fn.abi(c), link.name]
export fn roundulk(f u64, n types.int) u64 { round.u(f, n, 32) }
