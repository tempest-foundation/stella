mod stdfix.bits;
import "../stdbit/common.sl";
import "../types.sl";

mod countls {
	pub fn u<T u>(x T) types.int {
		let bits = @of.bits(T) cast types.int;
		if x == 0 {
			return bits;
		}
		let lz = stdbit.common.clz64(x cast u64) cast types.int;
		lz - (64 - bits)
	}

	pub fn s<T i>(x T) types.int {
		let bits = @of.bits(T) cast types.int;
		let u = if x < 0 { ~x } else { x };
		let shift = 64 - bits;
		let mask = (~0 cast u64) >> (shift cast u64);
		let v = (u cast u64) & mask;
		if v == 0 {
			return bits - 1;
		}
		let lz = (stdbit.common.clz64(v) cast types.int) - shift;
		lz - 1
	}
}

/// Returns the number of leading sign bits of `short _Fract` `f`.
$[fn.abi(c), link.name]
export fn countlshr(f i8) types.int { countls.s(f) }

/// Returns the number of leading sign bits of `_Fract` `f`.
$[fn.abi(c), link.name]
export fn countlsr(f i16) types.int { countls.s(f) }

/// Returns the number of leading sign bits of `long _Fract` `f`.
$[fn.abi(c), link.name]
export fn countlslr(f i32) types.int { countls.s(f) }

/// Returns the number of leading sign bits of `short _Accum` `f`.
$[fn.abi(c), link.name]
export fn countlshk(f i16) types.int { countls.s(f) }

/// Returns the number of leading sign bits of `_Accum` `f`.
$[fn.abi(c), link.name]
export fn countlsk(f i32) types.int { countls.s(f) }

/// Returns the number of leading sign bits of `long _Accum` `f`.
$[fn.abi(c), link.name]
export fn countlslk(f i64) types.int { countls.s(f) }

/// Returns the number of leading zero bits of `unsigned short _Fract` `f`.
$[fn.abi(c), link.name]
export fn countlsuhr(f u8) types.int { countls.u(f) }

/// Returns the number of leading zero bits of `unsigned _Fract` `f`.
$[fn.abi(c), link.name]
export fn countlsur(f u16) types.int { countls.u(f) }

/// Returns the number of leading zero bits of `unsigned long _Fract` `f`.
$[fn.abi(c), link.name]
export fn countlsulr(f u32) types.int { countls.u(f) }

/// Returns the number of leading zero bits of `unsigned short _Accum` `f`.
$[fn.abi(c), link.name]
export fn countlsuhk(f u16) types.int { countls.u(f) }

/// Returns the number of leading zero bits of `unsigned _Accum` `f`.
$[fn.abi(c), link.name]
export fn countlsuk(f u32) types.int { countls.u(f) }

/// Returns the number of leading zero bits of `unsigned long _Accum` `f`.
$[fn.abi(c), link.name]
export fn countlsulk(f u64) types.int { countls.u(f) }

/// Converts `short _Fract` `f` to its underlying integer representation.
$[fn.abi(c), link.name]
export fn bitshr(f i8) i8 { f }

/// Converts `_Fract` `f` to its underlying integer representation.
$[fn.abi(c), link.name]
export fn bitsr(f i16) i16 { f }

/// Converts `long _Fract` `f` to its underlying integer representation.
$[fn.abi(c), link.name]
export fn bitslr(f i32) i32 { f }

/// Converts `short _Accum` `f` to its underlying integer representation.
$[fn.abi(c), link.name]
export fn bitshk(f i16) i16 { f }

/// Converts `_Accum` `f` to its underlying integer representation.
$[fn.abi(c), link.name]
export fn bitsk(f i32) i32 { f }

/// Converts `long _Accum` `f` to its underlying integer representation.
$[fn.abi(c), link.name]
export fn bitslk(f i64) i64 { f }

/// Converts `unsigned short _Fract` `f` to its underlying integer representation.
$[fn.abi(c), link.name]
export fn bitsuhr(f u8) u8 { f }

/// Converts `unsigned _Fract` `f` to its underlying integer representation.
$[fn.abi(c), link.name]
export fn bitsur(f u16) u16 { f }

/// Converts `unsigned long _Fract` `f` to its underlying integer representation.
$[fn.abi(c), link.name]
export fn bitsulr(f u32) u32 { f }

/// Converts `unsigned short _Accum` `f` to its underlying integer representation.
$[fn.abi(c), link.name]
export fn bitsuhk(f u16) u16 { f }

/// Converts `unsigned _Accum` `f` to its underlying integer representation.
$[fn.abi(c), link.name]
export fn bitsuk(f u32) u32 { f }

/// Converts `unsigned long _Accum` `f` to its underlying integer representation.
$[fn.abi(c), link.name]
export fn bitsulk(f u64) u64 { f }

/// Constructs a `short _Fract` from raw integer bits `n`.
$[fn.abi(c), link.name]
export fn hrbits(n i8) i8 { n }

/// Constructs a `_Fract` from raw integer bits `n`.
$[fn.abi(c), link.name]
export fn rbits(n i16) i16 { n }

/// Constructs a `long _Fract` from raw integer bits `n`.
$[fn.abi(c), link.name]
export fn lrbits(n i32) i32 { n }

/// Constructs a `short _Accum` from raw integer bits `n`.
$[fn.abi(c), link.name]
export fn hkbits(n i16) i16 { n }

/// Constructs a `_Accum` from raw integer bits `n`.
$[fn.abi(c), link.name]
export fn kbits(n i32) i32 { n }

/// Constructs a `long _Accum` from raw integer bits `n`.
$[fn.abi(c), link.name]
export fn lkbits(n i64) i64 { n }

/// Constructs an `unsigned short _Fract` from raw integer bits `n`.
$[fn.abi(c), link.name]
export fn uhrbits(n u8) u8 { n }

/// Constructs an `unsigned _Fract` from raw integer bits `n`.
$[fn.abi(c), link.name]
export fn urbits(n u16) u16 { n }

/// Constructs an `unsigned long _Fract` from raw integer bits `n`.
$[fn.abi(c), link.name]
export fn ulrbits(n u32) u32 { n }

/// Constructs an `unsigned short _Accum` from raw integer bits `n`.
$[fn.abi(c), link.name]
export fn uhkbits(n u16) u16 { n }

/// Constructs an `unsigned _Accum` from raw integer bits `n`.
$[fn.abi(c), link.name]
export fn ukbits(n u32) u32 { n }

/// Constructs an `unsigned long _Accum` from raw integer bits `n`.
$[fn.abi(c), link.name]
export fn ulkbits(n u64) u64 { n }
