mod stdbit.pow2;
import "../types.sl";
import "./common.sl";

/// Returns the minimum number of bits needed to represent an `unsigned char`.
$[fn.abi(c), link.name]
export fn stdc_bit_width_uc(value types.uchar) types.uint { common.bit.width(value) }

/// Returns the minimum number of bits needed to represent an `unsigned short`.
$[fn.abi(c), link.name]
export fn stdc_bit_width_us(value types.ushort) types.uint { common.bit.width(value) }

/// Returns the minimum number of bits needed to represent an `unsigned int`.
$[fn.abi(c), link.name]
export fn stdc_bit_width_ui(value types.uint) types.uint { common.bit.width(value) }

/// Returns the minimum number of bits needed to represent an `unsigned long`.
$[fn.abi(c), link.name]
export fn stdc_bit_width_ul(value types.ulong) types.uint { common.bit.width(value) }

/// Returns the minimum number of bits needed to represent an `unsigned long long`.
$[fn.abi(c), link.name]
export fn stdc_bit_width_ull(value types.ulonglong) types.uint { common.bit.width(value) }

/// Returns the largest power of two not greater than `value` (`unsigned char`).
$[fn.abi(c), link.name]
export fn stdc_bit_floor_uc(value types.uchar) types.uchar { common.bit.floor(value) }

/// Returns the largest power of two not greater than `value` (`unsigned short`).
$[fn.abi(c), link.name]
export fn stdc_bit_floor_us(value types.ushort) types.ushort { common.bit.floor(value) }

/// Returns the largest power of two not greater than `value` (`unsigned int`).
$[fn.abi(c), link.name]
export fn stdc_bit_floor_ui(value types.uint) types.uint { common.bit.floor(value) }

/// Returns the largest power of two not greater than `value` (`unsigned long`).
$[fn.abi(c), link.name]
export fn stdc_bit_floor_ul(value types.ulong) types.ulong { common.bit.floor(value) }

/// Returns the largest power of two not greater than `value` (`unsigned long long`).
$[fn.abi(c), link.name]
export fn stdc_bit_floor_ull(value types.ulonglong) types.ulonglong { common.bit.floor(value) }

/// Returns the smallest power of two not less than `value` (`unsigned char`).
$[fn.abi(c), link.name]
export fn stdc_bit_ceil_uc(value types.uchar) types.uchar { common.bit.ceil(value) }

/// Returns the smallest power of two not less than `value` (`unsigned short`).
$[fn.abi(c), link.name]
export fn stdc_bit_ceil_us(value types.ushort) types.ushort { common.bit.ceil(value) }

/// Returns the smallest power of two not less than `value` (`unsigned int`).
$[fn.abi(c), link.name]
export fn stdc_bit_ceil_ui(value types.uint) types.uint { common.bit.ceil(value) }

/// Returns the smallest power of two not less than `value` (`unsigned long`).
$[fn.abi(c), link.name]
export fn stdc_bit_ceil_ul(value types.ulong) types.ulong { common.bit.ceil(value) }

/// Returns the smallest power of two not less than `value` (`unsigned long long`).
$[fn.abi(c), link.name]
export fn stdc_bit_ceil_ull(value types.ulonglong) types.ulonglong { common.bit.ceil(value) }
