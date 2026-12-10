mod loader.arch.rt_math;

/// Freestanding 64-bit unsigned multiplication for RISC-V targets without the M extension.
$link.name
pub export fn __muldi3(a u64, b u64) u64 {
	let mut x = a;
	let mut y = b;
	let mut res u64 = 0;
	for y != 0 {
		if (y & 1) != 0 {
			res += x;
		}
		x <<= 1;
		y >>= 1;
	}
	res
}

fn udivmod64(num u64, den u64, want_rem bool) u64 {
	if den == 0 {
		return 0;
	}
	let mut q u64 = 0;
	let mut r u64 = 0;
	let mut i i32 = 63;
	for i >= 0 {
		r = (r << 1) | ((num >> (i cast u64)) & 1);
		if r >= den {
			r -= den;
			q |= (1 cast u64) << (i cast u64);
		}
		i -= 1;
	}
	if want_rem { r } else { q }
}

/// Freestanding 64-bit unsigned division for RISC-V targets without the M extension.
$link.name
pub export fn __udivdi3(a u64, b u64) u64 {
	udivmod64(a, b, false)
}

/// Freestanding 64-bit unsigned modulo for RISC-V targets without the M extension.
$link.name
pub export fn __umoddi3(a u64, b u64) u64 {
	udivmod64(a, b, true)
}
