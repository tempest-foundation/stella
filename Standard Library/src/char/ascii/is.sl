mod std.char.ascii.is;

/// Reports whether `c` is an ASCII decimal digit (`'0'`..`'9'`).
$[opt.inline, fn.pure]
pub export fn digit(c u8) bool {
	(c -% ('0' cast u8)) < 10
}

/// Reports whether `c` is a lowercase ASCII letter (`'a'`..`'z'`).
$[opt.inline, fn.pure]
pub export fn lower(c u8) bool {
	(c -% ('a' cast u8)) < 26
}

/// Reports whether `c` is an uppercase ASCII letter (`'A'`..`'Z'`).
$[opt.inline, fn.pure]
pub export fn upper(c u8) bool {
	(c -% ('A' cast u8)) < 26
}

/// Reports whether `c` is an ASCII alphabetic character.
$[opt.inline, fn.pure]
pub export fn alpha(c u8) bool {
	((c | 0x20) -% ('a' cast u8)) < 26
}

/// Reports whether `c` is an ASCII alphabetic or decimal digit character.
$[opt.inline, fn.pure]
pub export fn alnum(c u8) bool {
	alpha(c) || digit(c)
}

/// Reports whether `c` is an ASCII blank character (`' '` or `'\t'`).
$[opt.inline, fn.pure]
pub export fn blank(c u8) bool {
	c == (' ' cast u8) || c == ('\t' cast u8)
}

/// Reports whether `c` is an ASCII control character (`0x00..=0x1f` or `0x7f`).
$[opt.inline, fn.pure]
pub export fn cntrl(c u8) bool {
	c < 0x20 || c == 0x7f
}

/// Reports whether `c` is any printable ASCII character except space (`0x21..=0x7e`).
$[opt.inline, fn.pure]
pub export fn graph(c u8) bool {
	(c -% 0x21) < 94
}

/// Reports whether `c` is any printable ASCII character including space (`0x20..=0x7e`).
$[opt.inline, fn.pure]
pub export fn print(c u8) bool {
	(c -% 0x20) < 95
}

/// Reports whether `c` is an ASCII punctuation character.
$[opt.inline, fn.pure]
pub export fn punct(c u8) bool {
	graph(c) && !alnum(c)
}

/// Reports whether `c` is an ASCII whitespace character (`' '`, `'\t'`..`'\r'`).
$[opt.inline, fn.pure]
pub export fn space(c u8) bool {
	c == (' ' cast u8) || (c -% 0x09) < 5
}

/// Reports whether `c` is an ASCII hexadecimal digit.
$[opt.inline, fn.pure]
pub export fn xdigit(c u8) bool {
	digit(c) || ((c | 0x20) -% ('a' cast u8)) < 6
}

/// Reports whether `c` is a 7-bit ASCII value (`0x00..=0x7f`).
$[opt.inline, fn.pure]
pub export fn ascii(c u8) bool {
	c < 0x80
}
