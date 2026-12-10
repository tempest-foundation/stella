mod f16_rt;

mod bits {
	pub fn f16_to_f32(h u16) u32 {
		let sign = ((h & 0x8000) cast u32) << 16;
		let exp = (h >> 10) & 0x1f;
		let mant = h & 0x03ff;
		if exp == 0 {
			if mant == 0 {
				return sign;
			}
			let mut e u32 = 113;
			let mut m = mant cast u32;
			for (m & 0x0400) == 0 {
				m <<= 1;
				e -= 1;
			}
			m &= 0x03ff;
			return sign | (e << 23) | (m << 13);
		}
		if exp == 0x1f {
			return sign | 0x7f800000 | ((mant cast u32) << 13);
		}
		sign | (((exp cast u32) + 112) << 23) | ((mant cast u32) << 13)
	}

	pub fn f32_to_f16(f u32) u16 {
		let sign = ((f >> 16) & 0x8000) cast u16;
		let exp = ((f >> 23) & 0xff) cast i32;
		let mant = f & 0x007fffff;
		if exp == 0xff {
			if mant == 0 {
				return sign | 0x7c00;
			}
			let m = ((mant >> 13) | 0x0200) cast u16;
			return sign | 0x7c00 | m;
		}
		let new_exp = exp - 112;
		if new_exp >= 31 {
			return sign | 0x7c00;
		}
		if new_exp <= 0 {
			if new_exp < -10 {
				return sign;
			}
			let m = (mant | 0x00800000) >> ((14 - new_exp) cast u32);
			return sign | (m cast u16);
		}
		sign | ((new_exp cast u16) << 10) | ((mant >> 13) cast u16)
	}
}

/// Converts IEEE 754 binary16 `x` to binary32 (LLVM compiler-rt helper).
$[fn.abi(c), link.name]
export fn __extendhfsf2(x f16) f32 {
	let mut v = x;
	let h = *((&v) cast *u16);
	bits.f16_to_f32(h) bitcast f32
}

/// Converts IEEE 754 binary32 `x` to binary16 (LLVM compiler-rt helper).
$[fn.abi(c), link.name]
export fn __truncsfhf2(x f32) f16 {
	let h = bits.f32_to_f16(x bitcast u32);
	let mut out f16 = 0.0 cast _;
	*((&out) cast *mut u16) = h;
	out
}

/// Converts IEEE 754 binary16 `x` to binary64 (LLVM compiler-rt helper).
$[fn.abi(c), link.name]
export fn __extendhfdf2(x f16) f64 {
	__extendhfsf2(x) cast f64
}

/// Converts IEEE 754 binary64 `x` to binary16 (LLVM compiler-rt helper).
$[fn.abi(c), link.name]
export fn __truncdfhf2(x f64) f16 {
	__truncsfhf2(x cast f32)
}
