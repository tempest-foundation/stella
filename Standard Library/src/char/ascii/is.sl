mod std.char.ascii.is;

/// Reports whether `c` is an ASCII alphabetic or decimal digit character.
pub export fn alnum(c u8) bool {
	alpha(c) || digit(c)
}

/// Reports whether `c` is an ASCII alphabetic character.
pub export fn alpha(c u8) bool {
	lower(c) || upper(c)
}

/// Reports whether `c` is an ASCII blank character (`' '` or `'\t'`).
pub export fn blank(c u8) bool {
	c == (' ' cast u8) || c == ('\t' cast u8)
}

/// Reports whether `c` is an ASCII control character.
pub export fn cntrl(c u8) bool {
	c < 0x20 || c == 0x7f
}

/// Reports whether `c` is an ASCII decimal digit (`'0'`..`'9'`).
pub export fn digit(c u8) bool {
	c >= ('0' cast u8) && c <= ('9' cast u8)
}

/// Reports whether `c` is any printable ASCII character except space.
pub export fn graph(c u8) bool {
	c >= 0x21 && c <= 0x7e
}

/// Reports whether `c` is a lowercase ASCII letter (`'a'`..`'z'`).
pub export fn lower(c u8) bool {
	c >= ('a' cast u8) && c <= ('z' cast u8)
}

/// Reports whether `c` is any printable ASCII character including space.
pub export fn print(c u8) bool {
	c >= 0x20 && c <= 0x7e
}

/// Reports whether `c` is an ASCII punctuation character.
pub export fn punct(c u8) bool {
	graph(c) && !alnum(c)
}

/// Reports whether `c` is an ASCII whitespace character.
pub export fn space(c u8) bool {
	c == (' ' cast u8)
		|| c == ('\t' cast u8)
		|| c == ('\n' cast u8)
		|| c == ('\r' cast u8)
		|| c == 0x0b
		|| c == 0x0c
}

/// Reports whether `c` is an uppercase ASCII letter (`'A'`..`'Z'`).
pub export fn upper(c u8) bool {
	c >= ('A' cast u8) && c <= ('Z' cast u8)
}

/// Reports whether `c` is an ASCII hexadecimal digit.
pub export fn xdigit(c u8) bool {
	digit(c)
		|| (c >= ('a' cast u8) && c <= ('f' cast u8))
		|| (c >= ('A' cast u8) && c <= ('F' cast u8))
}

/// Reports whether `c` is a 7-bit ASCII value.
pub export fn ascii(c u8) bool {
	c <= 0x7f
}
