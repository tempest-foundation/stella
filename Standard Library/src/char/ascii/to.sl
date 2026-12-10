mod std.char.ascii.to;
import "./is.sl";

/// Converts an uppercase ASCII letter to lowercase, leaving other bytes unchanged.
pub export fn lower(c u8) u8 {
	if std.char.ascii.is.upper(c) { c + 32 } else { c }
}

/// Converts a lowercase ASCII letter to uppercase, leaving other bytes unchanged.
pub export fn upper(c u8) u8 {
	if std.char.ascii.is.lower(c) { c - 32 } else { c }
}

/// Masks `c` to a 7-bit ASCII value.
pub export fn ascii(c u8) u8 {
	c & 0x7f
}
