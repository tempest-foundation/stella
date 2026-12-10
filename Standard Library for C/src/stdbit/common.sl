mod stdbit.common;
import "../types.sl";

/// Counts leading zero bits in a 64-bit unsigned integer.
pub fn clz64(val u64) u32 {
	if val == 0 {
		return 64;
	}
	let mut v = val;
	let mut n u32 = 0;
	if (v >> 32) == 0 {
		n += 32;
		v <<= 32;
	}
	if (v >> 48) == 0 {
		n += 16;
		v <<= 16;
	}
	if (v >> 56) == 0 {
		n += 8;
		v <<= 8;
	}
	if (v >> 60) == 0 {
		n += 4;
		v <<= 4;
	}
	if (v >> 62) == 0 {
		n += 2;
		v <<= 2;
	}
	if (v >> 63) == 0 {
		n += 1;
	}
	n
}

fn ctz64(val u64) u32 {
	if val == 0 {
		return 64;
	}
	let mut v = val;
	let mut n u32 = 0;
	if (v & 0xffffffff) == 0 {
		n += 32;
		v >>= 32;
	}
	if (v & 0xffff) == 0 {
		n += 16;
		v >>= 16;
	}
	if (v & 0xff) == 0 {
		n += 8;
		v >>= 8;
	}
	if (v & 0xf) == 0 {
		n += 4;
		v >>= 4;
	}
	if (v & 0x3) == 0 {
		n += 2;
		v >>= 2;
	}
	if (v & 0x1) == 0 {
		n += 1;
	}
	n
}

fn popcnt64(val u64) u32 {
	let mut x = val;
	x = x - ((x >> 1) & 0x5555555555555555);
	x = (x & 0x3333333333333333) + ((x >> 2) & 0x3333333333333333);
	x = (x + (x >> 4)) & 0x0f0f0f0f0f0f0f0f;
	((x *% 0x0101010101010101) >> 56) cast _
}

/// Leading bit helpers.
pub mod leading {
	/// Counts leading zero bits in an unsigned integer.
	pub fn zeros<T u>(value T) types.uint {
		let width = @of.bits(T) cast u32;
		if value == 0 {
			return width cast _;
		}
		(clz64(value cast u64) - (64 - width)) cast _
	}

	/// Counts leading one bits in an unsigned integer.
	pub fn ones<T u>(value T) types.uint {
		zeros<T>(~value)
	}
}

/// Trailing bit helpers.
pub mod trailing {
	/// Counts trailing zero bits in an unsigned integer.
	pub fn zeros<T u>(value T) types.uint {
		if value == 0 {
			return @of.bits(T) cast _;
		}
		ctz64(value cast u64) cast _
	}

	/// Counts trailing one bits in an unsigned integer.
	pub fn ones<T u>(value T) types.uint {
		zeros<T>(~value)
	}
}

/// First-bit-position helpers.
pub mod first {
	/// Leading first-bit-position helpers.
	pub mod lead {
		/// Returns the 1-based index of the first leading one bit.
		pub fn one<T u>(value T) types.uint {
			let bits = @of.bits(T) cast types.uint;
			let lz = leading.zeros(value);
			if lz == bits { 0 } else { lz + 1 }
		}

		/// Returns the 1-based index of the first leading zero bit.
		pub fn zero<T u>(value T) types.uint {
			one(~value)
		}
	}

	/// Trailing first-bit-position helpers.
	pub mod trail {
		/// Returns the 1-based index of the first trailing one bit.
		pub fn one<T u>(value T) types.uint {
			let bits = @of.bits(T) cast types.uint;
			let tz = trailing.zeros(value);
			if tz == bits { 0 } else { tz + 1 }
		}

		/// Returns the 1-based index of the first trailing zero bit.
		pub fn zero<T u>(value T) types.uint {
			one(~value)
		}
	}
}

/// Bit counting helpers.
pub mod count {
	/// Counts one bits in an unsigned integer.
	pub fn ones<T u>(value T) types.uint {
		popcnt64(value cast u64) cast _
	}

	/// Counts zero bits in an unsigned integer.
	pub fn zeros<T u>(value T) types.uint {
		((@of.bits(T) cast u32) - popcnt64(value cast u64)) cast _
	}
}

/// Checks whether an unsigned integer is an integral power of two.
pub fn has_single_bit<T u>(value T) bool {
	value != 0 && (value & (value - 1)) == 0
}

/// Bit width and power-of-two helpers.
pub mod bit {
	/// Returns the minimum bit width needed to represent `value`.
	pub fn width<T u>(value T) types.uint {
		if value == 0 {
			return 0;
		}
		(@of.bits(T) cast types.uint) - leading.zeros<T>(value)
	}

	/// Returns the largest power of two not greater than `value`.
	pub fn floor<T u>(value T) T {
		let w = width<T>(value);
		if w == 0 {
			return 0;
		}
		(1 cast T) << ((w - 1) cast _)
	}

	/// Returns the smallest power of two not less than `value`.
	pub fn ceil<T u>(value T) T {
		if value <= 1 {
			return 1;
		}
		let w = width<T>(value - 1);
		if w >= (@of.bits(T) cast types.uint) {
			return 0;
		}
		(1 cast T) << (w cast _)
	}
}
