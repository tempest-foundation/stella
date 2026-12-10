mod stdbit.leading;
import "../types.sl";
import "./common.sl";

/// Counts leading zero bits in an `unsigned char`.
$[fn.abi(c), link.name]
export fn stdc_leading_zeros_uc(value types.uchar) types.uint { common.leading.zeros(value) }

/// Counts leading zero bits in an `unsigned short`.
$[fn.abi(c), link.name]
export fn stdc_leading_zeros_us(value types.ushort) types.uint { common.leading.zeros(value) }

/// Counts leading zero bits in an `unsigned int`.
$[fn.abi(c), link.name]
export fn stdc_leading_zeros_ui(value types.uint) types.uint { common.leading.zeros(value) }

/// Counts leading zero bits in an `unsigned long`.
$[fn.abi(c), link.name]
export fn stdc_leading_zeros_ul(value types.ulong) types.uint { common.leading.zeros(value) }

/// Counts leading zero bits in an `unsigned long long`.
$[fn.abi(c), link.name]
export fn stdc_leading_zeros_ull(value types.ulonglong) types.uint { common.leading.zeros(value) }

/// Counts leading one bits in an `unsigned char`.
$[fn.abi(c), link.name]
export fn stdc_leading_ones_uc(value types.uchar) types.uint { common.leading.ones(value) }

/// Counts leading one bits in an `unsigned short`.
$[fn.abi(c), link.name]
export fn stdc_leading_ones_us(value types.ushort) types.uint { common.leading.ones(value) }

/// Counts leading one bits in an `unsigned int`.
$[fn.abi(c), link.name]
export fn stdc_leading_ones_ui(value types.uint) types.uint { common.leading.ones(value) }

/// Counts leading one bits in an `unsigned long`.
$[fn.abi(c), link.name]
export fn stdc_leading_ones_ul(value types.ulong) types.uint { common.leading.ones(value) }

/// Counts leading one bits in an `unsigned long long`.
$[fn.abi(c), link.name]
export fn stdc_leading_ones_ull(value types.ulonglong) types.uint { common.leading.ones(value) }

/// Returns the 1-based MSB index of the first zero bit in an `unsigned char`.
$[fn.abi(c), link.name]
export fn stdc_first_leading_zero_uc(value types.uchar) types.uint {
	common.first.lead.zero(value)
}

/// Returns the 1-based MSB index of the first zero bit in an `unsigned short`.
$[fn.abi(c), link.name]
export fn stdc_first_leading_zero_us(value types.ushort) types.uint {
	common.first.lead.zero(value)
}

/// Returns the 1-based MSB index of the first zero bit in an `unsigned int`.
$[fn.abi(c), link.name]
export fn stdc_first_leading_zero_ui(value types.uint) types.uint {
	common.first.lead.zero(value)
}

/// Returns the 1-based MSB index of the first zero bit in an `unsigned long`.
$[fn.abi(c), link.name]
export fn stdc_first_leading_zero_ul(value types.ulong) types.uint {
	common.first.lead.zero(value)
}

/// Returns the 1-based MSB index of the first zero bit in an `unsigned long long`.
$[fn.abi(c), link.name]
export fn stdc_first_leading_zero_ull(value types.ulonglong) types.uint {
	common.first.lead.zero(value)
}

/// Returns the 1-based MSB index of the first one bit in an `unsigned char`.
$[fn.abi(c), link.name]
export fn stdc_first_leading_one_uc(value types.uchar) types.uint {
	common.first.lead.one(value)
}

/// Returns the 1-based MSB index of the first one bit in an `unsigned short`.
$[fn.abi(c), link.name]
export fn stdc_first_leading_one_us(value types.ushort) types.uint {
	common.first.lead.one(value)
}

/// Returns the 1-based MSB index of the first one bit in an `unsigned int`.
$[fn.abi(c), link.name]
export fn stdc_first_leading_one_ui(value types.uint) types.uint {
	common.first.lead.one(value)
}

/// Returns the 1-based MSB index of the first one bit in an `unsigned long`.
$[fn.abi(c), link.name]
export fn stdc_first_leading_one_ul(value types.ulong) types.uint {
	common.first.lead.one(value)
}

/// Returns the 1-based MSB index of the first one bit in an `unsigned long long`.
$[fn.abi(c), link.name]
export fn stdc_first_leading_one_ull(value types.ulonglong) types.uint {
	common.first.lead.one(value)
}
