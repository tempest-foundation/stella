mod std.bit.rotate;

/// Rotates an unsigned integer left by `amount` bits.
pub fn left<T u>(x T, amount usize) T {
	let bits T = @of.bits(T) cast _;
	let shift T = (amount % (bits cast usize)) cast _;

	if shift == 0 {
		return x;
	}

	(x << shift) | (x >> (bits - shift))
}

/// Rotates an unsigned integer right by `amount` bits.
pub fn right<T u>(x T, amount usize) T {
	let bits T = @of.bits(T) cast _;
	let shift T = (amount % (bits cast usize)) cast _;

	if shift == 0 {
		return x;
	}

	(x >> shift) | (x << (bits - shift))
}
