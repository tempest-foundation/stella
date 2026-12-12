mod std.bit;
import "std/err.sl";

$[opt.inline, fn.pure]
fn popcount_u64(v u64) usize {
	let mut x = v;
	x = x - ((x >> 1) & 0x5555555555555555);
	x = (x & 0x3333333333333333) + ((x >> 2) & 0x3333333333333333);
	x = (x + (x >> 4)) & 0x0f0f0f0f0f0f0f0f;
	((x *% 0x0101010101010101) >> 56) cast usize
}

/// Returns the number of `1` bits in `x`.
$[opt.inline, fn.pure]
pub fn count_ones<T u>(x T) usize {
	const if @of.bits(T) <= 64 {
		popcount_u64(x cast u64)
	} else if @of.bits(T) == 128 {
		let lo = (x cast u64);
		let hi = ((x >> (64 cast T)) cast u64);
		popcount_u64(lo) + popcount_u64(hi)
	} else {
		let mut v = x;
		let mut n usize = 0;
		for v != 0 {
			v &= v - 1;
			n += 1;
		}
		n
	}
}

/// Returns the number of `0` bits in `x`.
$[opt.inline, fn.pure]
pub fn count_zeros<T u>(x T) usize {
	@of.bits(T) - count_ones(x)
}

$[opt.inline, fn.pure]
fn clz_u64(v u64) usize {
	if v == 0 {
		return 64;
	}
	let mut x = v;
	let mut n usize = 0;
	if (x >> 32) == 0 {
		n += 32;
		x <<= 32;
	}
	if (x >> 48) == 0 {
		n += 16;
		x <<= 16;
	}
	if (x >> 56) == 0 {
		n += 8;
		x <<= 8;
	}
	if (x >> 60) == 0 {
		n += 4;
		x <<= 4;
	}
	if (x >> 62) == 0 {
		n += 2;
		x <<= 2;
	}
	if (x >> 63) == 0 {
		n += 1;
	}
	n
}

/// Returns the number of leading `0` bits in `x` (`@of.bits(T)` if `x == 0`).
$[opt.inline, fn.pure]
pub fn leading_zeros<T u>(x T) usize {
	if x == 0 {
		return @of.bits(T);
	}
	const if @of.bits(T) <= 64 {
		clz_u64(x cast u64) - (64 - @of.bits(T))
	} else if @of.bits(T) == 128 {
		let hi = (x >> (64 cast T)) cast u64;
		if hi != 0 {
			clz_u64(hi)
		} else {
			64 + clz_u64(x cast u64)
		}
	} else {
		let mut n usize = 0;
		let mut bit usize = @of.bits(T);
		for bit > 0 {
			bit -= 1;
			if ((x >> (bit cast T)) & 1) != 0 {
				return n;
			}
			n += 1;
		}
		n
	}
}

$[opt.inline, fn.pure]
fn ctz_u64(v u64) usize {
	if v == 0 {
		return 64;
	}
	let mut x = v;
	let mut n usize = 0;
	if (x & 0xffffffff) == 0 {
		n += 32;
		x >>= 32;
	}
	if (x & 0xffff) == 0 {
		n += 16;
		x >>= 16;
	}
	if (x & 0xff) == 0 {
		n += 8;
		x >>= 8;
	}
	if (x & 0xf) == 0 {
		n += 4;
		x >>= 4;
	}
	if (x & 0x3) == 0 {
		n += 2;
		x >>= 2;
	}
	if (x & 0x1) == 0 {
		n += 1;
	}
	n
}

/// Returns the number of trailing `0` bits in `x` (`@of.bits(T)` if `x == 0`).
$[opt.inline, fn.pure]
pub fn trailing_zeros<T u>(x T) usize {
	if x == 0 {
		return @of.bits(T);
	}
	const if @of.bits(T) <= 64 {
		ctz_u64(x cast u64)
	} else if @of.bits(T) == 128 {
		let lo = x cast u64;
		if lo != 0 {
			ctz_u64(lo)
		} else {
			64 + ctz_u64((x >> (64 cast T)) cast u64)
		}
	} else {
		let mut v = x;
		let mut n usize = 0;
		for (v & 1) == 0 {
			v >>= 1;
			n += 1;
		}
		n
	}
}

/// Returns the number of leading `1` bits in `x`.
$[opt.inline, fn.pure]
pub fn leading_ones<T u>(x T) usize {
	leading_zeros(~x)
}

/// Returns the number of trailing `1` bits in `x`.
$[opt.inline, fn.pure]
pub fn trailing_ones<T u>(x T) usize {
	trailing_zeros(~x)
}

/// Returns the minimum number of bits required to represent `x` (`0` for `0`).
$[opt.inline, fn.pure]
pub fn bit_width<T u>(x T) usize {
	@of.bits(T) - leading_zeros(x)
}

/// Reports whether `x` is an exact power of two.
$[opt.inline, fn.pure]
pub fn is_power_of_two<T u>(x T) bool {
	if x == 0 {
		return false;
	}
	(x & (x -% 1)) == 0
}

/// Returns the smallest power of two `>= x`, or `.None` if it does not fit in `T`.
$[opt.inline, fn.pure]
pub fn next_power_of_two<T u>(x T) std.err.Option<T> {
	if x <= 1 {
		return .Some(1);
	}
	let shift = @of.bits(T) - leading_zeros(x -% 1);
	if shift >= @of.bits(T) {
		return .None;
	}
	.Some((1 cast T) << (shift cast T))
}

mod swar {
	$[opt.inline, fn.pure]
	pub fn swap16(x u16) u16 {
		(x >> 8) | (x << 8)
	}

	$[opt.inline, fn.pure]
	pub fn swap32(x u32) u32 {
		((x & 0x000000ff) << 24)
			| ((x & 0x0000ff00) << 8)
			| ((x & 0x00ff0000) >> 8)
			| ((x & 0xff000000) >> 24)
	}

	$[opt.inline, fn.pure]
	pub fn swap64(x u64) u64 {
		let lo = swap32(x cast u32) cast u64;
		let hi = swap32((x >> 32) cast u32) cast u64;
		(lo << 32) | hi
	}

	$[opt.inline, fn.pure]
	pub fn bitrev64(v u64) u64 {
		let mut x = swap64(v);
		x = ((x & 0x0f0f0f0f0f0f0f0f) << 4) | ((x >> 4) & 0x0f0f0f0f0f0f0f0f);
		x = ((x & 0x3333333333333333) << 2) | ((x >> 2) & 0x3333333333333333);
		((x & 0x5555555555555555) << 1) | ((x >> 1) & 0x5555555555555555)
	}
}

/// Reverses the byte order of an unsigned integer whose bit width is a multiple of 8.
$[opt.inline, fn.pure]
pub fn swap_bytes<T u>(x T) T {
	const if @of.bits(T) == 8 {
		x
	} else if @of.bits(T) == 16 {
		swar.swap16(x cast u16) cast T
	} else if @of.bits(T) == 32 {
		swar.swap32(x cast u32) cast T
	} else if @of.bits(T) == 64 {
		swar.swap64(x cast u64) cast T
	} else if @of.bits(T) == 128 {
		let lo = swar.swap64(x cast u64) cast T;
		let hi = swar.swap64((x >> (64 cast T)) cast u64) cast T;
		(lo << (64 cast T)) | hi
	} else {
		let bytes usize = @of.bits(T) / 8;
		let mut out T = 0;
		for let mut i usize = 0; i < bytes; i += 1 {
			let b = (x >> ((i * 8) cast T)) & 0xff;
			out |= b << (((bytes - 1 - i) * 8) cast T);
		}
		out
	}
}

/// Reverses the bit order of `x`.
$[opt.inline, fn.pure]
pub fn reverse_bits<T u>(x T) T {
	const if @of.bits(T) <= 64 {
		(swar.bitrev64(x cast u64) >> ((64 - @of.bits(T)) cast u64)) cast T
	} else if @of.bits(T) == 128 {
		let lo = swar.bitrev64(x cast u64) cast T;
		let hi = swar.bitrev64((x >> (64 cast T)) cast u64) cast T;
		(lo << (64 cast T)) | hi
	} else {
		let bits usize = @of.bits(T);
		let mut out T = 0;
		for let mut i usize = 0; i < bits; i += 1 {
			out = (out << 1) | ((x >> (i cast T)) & 1);
		}
		out
	}
}
