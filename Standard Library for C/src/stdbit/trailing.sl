mod stdbit.trailing;
import "../types.sl";
import "./common.sl";

/// Counts trailing zero bits in an `unsigned char`.
$[fn.abi(c), link.name]
export fn stdc_trailing_zeros_uc(value types.uchar) types.uint { common.trailing.zeros(value) }

/// Counts trailing zero bits in an `unsigned short`.
$[fn.abi(c), link.name]
export fn stdc_trailing_zeros_us(value types.ushort) types.uint { common.trailing.zeros(value) }

/// Counts trailing zero bits in an `unsigned int`.
$[fn.abi(c), link.name]
export fn stdc_trailing_zeros_ui(value types.uint) types.uint { common.trailing.zeros(value) }

/// Counts trailing zero bits in an `unsigned long`.
$[fn.abi(c), link.name]
export fn stdc_trailing_zeros_ul(value types.ulong) types.uint { common.trailing.zeros(value) }

/// Counts trailing zero bits in an `unsigned long long`.
$[fn.abi(c), link.name]
export fn stdc_trailing_zeros_ull(value types.ulonglong) types.uint { common.trailing.zeros(value) }

/// Counts trailing one bits in an `unsigned char`.
$[fn.abi(c), link.name]
export fn stdc_trailing_ones_uc(value types.uchar) types.uint { common.trailing.ones(value) }

/// Counts trailing one bits in an `unsigned short`.
$[fn.abi(c), link.name]
export fn stdc_trailing_ones_us(value types.ushort) types.uint { common.trailing.ones(value) }

/// Counts trailing one bits in an `unsigned int`.
$[fn.abi(c), link.name]
export fn stdc_trailing_ones_ui(value types.uint) types.uint { common.trailing.ones(value) }

/// Counts trailing one bits in an `unsigned long`.
$[fn.abi(c), link.name]
export fn stdc_trailing_ones_ul(value types.ulong) types.uint { common.trailing.ones(value) }

/// Counts trailing one bits in an `unsigned long long`.
$[fn.abi(c), link.name]
export fn stdc_trailing_ones_ull(value types.ulonglong) types.uint { common.trailing.ones(value) }

/// Returns the 1-based LSB index of the first zero bit in an `unsigned char`.
$[fn.abi(c), link.name]
export fn stdc_first_trailing_zero_uc(value types.uchar) types.uint {
	common.first.trail.zero(value)
}

/// Returns the 1-based LSB index of the first zero bit in an `unsigned short`.
$[fn.abi(c), link.name]
export fn stdc_first_trailing_zero_us(value types.ushort) types.uint {
	common.first.trail.zero(value)
}

/// Returns the 1-based LSB index of the first zero bit in an `unsigned int`.
$[fn.abi(c), link.name]
export fn stdc_first_trailing_zero_ui(value types.uint) types.uint {
	common.first.trail.zero(value)
}

/// Returns the 1-based LSB index of the first zero bit in an `unsigned long`.
$[fn.abi(c), link.name]
export fn stdc_first_trailing_zero_ul(value types.ulong) types.uint {
	common.first.trail.zero(value)
}

/// Returns the 1-based LSB index of the first zero bit in an `unsigned long long`.
$[fn.abi(c), link.name]
export fn stdc_first_trailing_zero_ull(value types.ulonglong) types.uint {
	common.first.trail.zero(value)
}

/// Returns the 1-based LSB index of the first one bit in an `unsigned char`.
$[fn.abi(c), link.name]
export fn stdc_first_trailing_one_uc(value types.uchar) types.uint {
	common.first.trail.one(value)
}

/// Returns the 1-based LSB index of the first one bit in an `unsigned short`.
$[fn.abi(c), link.name]
export fn stdc_first_trailing_one_us(value types.ushort) types.uint {
	common.first.trail.one(value)
}

/// Returns the 1-based LSB index of the first one bit in an `unsigned int`.
$[fn.abi(c), link.name]
export fn stdc_first_trailing_one_ui(value types.uint) types.uint {
	common.first.trail.one(value)
}

/// Returns the 1-based LSB index of the first one bit in an `unsigned long`.
$[fn.abi(c), link.name]
export fn stdc_first_trailing_one_ul(value types.ulong) types.uint {
	common.first.trail.one(value)
}

/// Returns the 1-based LSB index of the first one bit in an `unsigned long long`.
$[fn.abi(c), link.name]
export fn stdc_first_trailing_one_ull(value types.ulonglong) types.uint {
	common.first.trail.one(value)
}
