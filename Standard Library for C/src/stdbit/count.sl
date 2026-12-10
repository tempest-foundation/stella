mod stdbit.count;
import "../types.sl";
import "./common.sl";

/// Counts zero bits in an `unsigned char`.
$[fn.abi(c), link.name]
export fn stdc_count_zeros_uc(value types.uchar) types.uint { common.count.zeros(value) }

/// Counts zero bits in an `unsigned short`.
$[fn.abi(c), link.name]
export fn stdc_count_zeros_us(value types.ushort) types.uint { common.count.zeros(value) }

/// Counts zero bits in an `unsigned int`.
$[fn.abi(c), link.name]
export fn stdc_count_zeros_ui(value types.uint) types.uint { common.count.zeros(value) }

/// Counts zero bits in an `unsigned long`.
$[fn.abi(c), link.name]
export fn stdc_count_zeros_ul(value types.ulong) types.uint { common.count.zeros(value) }

/// Counts zero bits in an `unsigned long long`.
$[fn.abi(c), link.name]
export fn stdc_count_zeros_ull(value types.ulonglong) types.uint { common.count.zeros(value) }

/// Counts one bits in an `unsigned char`.
$[fn.abi(c), link.name]
export fn stdc_count_ones_uc(value types.uchar) types.uint { common.count.ones(value) }

/// Counts one bits in an `unsigned short`.
$[fn.abi(c), link.name]
export fn stdc_count_ones_us(value types.ushort) types.uint { common.count.ones(value) }

/// Counts one bits in an `unsigned int`.
$[fn.abi(c), link.name]
export fn stdc_count_ones_ui(value types.uint) types.uint { common.count.ones(value) }

/// Counts one bits in an `unsigned long`.
$[fn.abi(c), link.name]
export fn stdc_count_ones_ul(value types.ulong) types.uint { common.count.ones(value) }

/// Counts one bits in an `unsigned long long`.
$[fn.abi(c), link.name]
export fn stdc_count_ones_ull(value types.ulonglong) types.uint { common.count.ones(value) }

/// Checks whether an `unsigned char` is an integral power of two.
$[fn.abi(c), link.name]
export fn stdc_has_single_bit_uc(value types.uchar) bool { common.has_single_bit(value) }

/// Checks whether an `unsigned short` is an integral power of two.
$[fn.abi(c), link.name]
export fn stdc_has_single_bit_us(value types.ushort) bool { common.has_single_bit(value) }

/// Checks whether an `unsigned int` is an integral power of two.
$[fn.abi(c), link.name]
export fn stdc_has_single_bit_ui(value types.uint) bool { common.has_single_bit(value) }

/// Checks whether an `unsigned long` is an integral power of two.
$[fn.abi(c), link.name]
export fn stdc_has_single_bit_ul(value types.ulong) bool { common.has_single_bit(value) }

/// Checks whether an `unsigned long long` is an integral power of two.
$[fn.abi(c), link.name]
export fn stdc_has_single_bit_ull(value types.ulonglong) bool { common.has_single_bit(value) }
