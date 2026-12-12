mod std.char.ascii.to;
import "./is.sl";
import "std/err.sl";

/// Converts an uppercase ASCII letter to lowercase, leaving other bytes unchanged.
$[opt.inline, fn.pure]
pub export fn lower(c u8) u8 {
	if std.char.ascii.is.upper(c) { c | 0x20 } else { c }
}

/// Converts a lowercase ASCII letter to uppercase, leaving other bytes unchanged.
$[opt.inline, fn.pure]
pub export fn upper(c u8) u8 {
	if std.char.ascii.is.lower(c) { c & ~(0x20 cast u8) } else { c }
}

/// Masks `c` to a 7-bit ASCII value.
$[opt.inline, fn.pure]
pub export fn ascii(c u8) u8 {
	c & 0x7f
}

/// Parses an ASCII decimal digit (`'0'`..`'9'`) into `0..9`.
$[opt.inline, fn.pure]
pub export fn digit_value(c u8) std.err.Option<u8> {
	let d = c -% ('0' cast u8);
	if d < 10 { .Some(d) } else { .None }
}

/// Parses an ASCII hexadecimal digit (`'0'`..`'9'`, `'a'`..`'f'`, `'A'`..`'F'`) into `0..15`.
$[opt.inline, fn.pure]
pub export fn hex_value(c u8) std.err.Option<u8> {
	let d = c -% ('0' cast u8);
	if d < 10 {
		return .Some(d);
	}
	let h = (c | 0x20) -% ('a' cast u8);
	if h < 6 {
		return .Some(h + 10);
	}
	.None
}
