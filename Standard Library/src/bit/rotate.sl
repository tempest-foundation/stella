mod std.bit.rotate;

/// Rotates an unsigned integer left by `amount` bits without shift-width UB.
$[opt.inline, fn.pure]
pub fn left<T u>(x T, amount usize) T {
	const if (@of.bits(T) & (@of.bits(T) - 1)) == 0 {
		let mask usize = @of.bits(T) - 1;
		let shift usize = amount & mask;
		let inv usize = (0 -% shift) & mask;
		(x << (shift cast T)) | (x >> (inv cast T))
	} else {
		let bits usize = @of.bits(T);
		let shift usize = amount % bits;
		if shift == 0 {
			return x;
		}
		(x << (shift cast T)) | (x >> ((bits - shift) cast T))
	}
}

/// Rotates an unsigned integer right by `amount` bits without shift-width UB.
$[opt.inline, fn.pure]
pub fn right<T u>(x T, amount usize) T {
	const if (@of.bits(T) & (@of.bits(T) - 1)) == 0 {
		let mask usize = @of.bits(T) - 1;
		let shift usize = amount & mask;
		let inv usize = (0 -% shift) & mask;
		(x >> (shift cast T)) | (x << (inv cast T))
	} else {
		let bits usize = @of.bits(T);
		let shift usize = amount % bits;
		if shift == 0 {
			return x;
		}
		(x >> (shift cast T)) | (x << ((bits - shift) cast T))
	}
}
