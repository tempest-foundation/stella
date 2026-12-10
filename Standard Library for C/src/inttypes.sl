mod inttypes;
import "./stdlib/conv.sl";
import "./types.sl";
import "./wchar/conv.sl";
import "std/math/abs.sl";

/// Quotient and remainder returned by `imaxdiv`.
$mem.repr(c)
pub struct IMaxDivT {
	quot types.intmax_t,
	rem types.intmax_t
}

/// Computes the absolute value of an `intmax_t` integer.
$[fn.abi(c), link.name]
export fn imaxabs(j types.intmax_t) types.intmax_t {
	std.math.abs(j)
}

/// Computes quotient and remainder of `numer / denom` for `intmax_t`.
$[fn.abi(c), link.name]
export fn imaxdiv(numer types.intmax_t, denom types.intmax_t) IMaxDivT {
	.{ quot = numer / denom, rem = numer % denom }
}

/// Converts the initial portion of `nptr` to `intmax_t`.
$[fn.abi(c), link.name]
export fn strtoimax(
	nptr [*]u8,
	endptr ?*mut ?[*]mut u8,
	base types.int
) types.intmax_t {
	stdlib.conv.strtoll(nptr, endptr, base)
}

/// Converts the initial portion of `nptr` to `uintmax_t`.
$[fn.abi(c), link.name]
export fn strtoumax(
	nptr [*]u8,
	endptr ?*mut ?[*]mut u8,
	base types.int
) types.uintmax_t {
	stdlib.conv.strtoull(nptr, endptr, base)
}

/// Converts the initial portion of wide string `nptr` to `intmax_t`.
$[fn.abi(c), link.name]
export fn wcstoimax(
	nptr [*]types.wchar_t,
	endptr ?*mut ?[*]mut types.wchar_t,
	base types.int
) types.intmax_t {
	wchar.conv.wcstoll(nptr, endptr, base)
}

/// Converts the initial portion of wide string `nptr` to `uintmax_t`.
$[fn.abi(c), link.name]
export fn wcstoumax(
	nptr [*]types.wchar_t,
	endptr ?*mut ?[*]mut types.wchar_t,
	base types.int
) types.uintmax_t {
	wchar.conv.wcstoull(nptr, endptr, base)
}
