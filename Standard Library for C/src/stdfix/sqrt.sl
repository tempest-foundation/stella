mod stdfix.sqrt;

fn isqrt_u128(hi u64, lo u64) u64 {
	let mut cur_hi = hi;
	let mut cur_lo = lo;
	let mut rem_hi u64 = 0;
	let mut rem_lo u64 = 0;
	let mut root u64 = 0;
	let mut i u64 = 64;
	for i > 0 {
		i -= 1;
		let top = (cur_hi >> 62) & 3;
		cur_hi = (cur_hi << 2) | (cur_lo >> 62);
		cur_lo <<= 2;
		rem_hi = (rem_hi << 2) | (rem_lo >> 62);
		rem_lo = (rem_lo << 2) | top;
		let cand_lo = (root << 2) | 1;
		let cand_hi = root >> 62;
		root <<= 1;
		if rem_hi > cand_hi || (rem_hi == cand_hi && rem_lo >= cand_lo) {
			if rem_lo < cand_lo {
				rem_hi -= 1;
			}
			rem_lo -= cand_lo;
			rem_hi -= cand_hi;
			root |= 1;
		}
	}
	root
}

fn sqrt_fixed(x u64, fbit u64) u64 {
	let hi = x >> (64 - fbit);
	let lo = x << fbit;
	isqrt_u128(hi, lo)
}

/// Returns the square root of `unsigned short _Fract` `x`.
$[fn.abi(c), link.name]
export fn sqrtuhr(x u8) u8 { sqrt_fixed(x cast u64, 8) cast _ }

/// Returns the square root of `unsigned _Fract` `x`.
$[fn.abi(c), link.name]
export fn sqrtur(x u16) u16 { sqrt_fixed(x cast u64, 16) cast _ }

/// Returns the square root of `unsigned long _Fract` `x`.
$[fn.abi(c), link.name]
export fn sqrtulr(x u32) u32 { sqrt_fixed(x cast u64, 32) cast _ }

/// Returns the square root of `unsigned short _Accum` `x`.
$[fn.abi(c), link.name]
export fn sqrtuhk(x u16) u16 { sqrt_fixed(x cast u64, 8) cast _ }

/// Returns the square root of `unsigned _Accum` `x`.
$[fn.abi(c), link.name]
export fn sqrtuk(x u32) u32 { sqrt_fixed(x cast u64, 16) cast _ }

/// Returns the square root of `unsigned long _Accum` `x`.
$[fn.abi(c), link.name]
export fn sqrtulk(x u64) u64 { sqrt_fixed(x, 32) }

/// Returns the square root of `unsigned short` `x` as `unsigned short _Accum`.
$[fn.abi(c), link.name]
export fn uhksqrtus(x u16) u16 { isqrt_u128(0, (x cast u64) << 16) cast _ }

/// Returns the square root of `unsigned int` `x` as `unsigned _Accum`.
$[fn.abi(c), link.name]
export fn uksqrtui(x u32) u32 { isqrt_u128(0, (x cast u64) << 32) cast _ }
