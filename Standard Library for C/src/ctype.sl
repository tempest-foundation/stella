mod ctype;
import "./types.sl";
import "std/char/ascii/is.sl";
import "std/char/ascii/to.sl";

fn is_valid_ascii(c types.int) bool {
	c >= 0 && c <= 127
}

fn to_bool_int(cond bool) types.int {
	if cond { 1 } else { 0 }
}

/// Checks for an alphabetic or numeric ASCII character.
$[fn.abi(c), link.name]
pub export fn isalnum(c types.int) types.int {
	to_bool_int(is_valid_ascii(c) && std.char.ascii.is.alnum(c cast u8))
}

/// Checks for an alphabetic ASCII character.
$[fn.abi(c), link.name]
pub export fn isalpha(c types.int) types.int {
	to_bool_int(is_valid_ascii(c) && std.char.ascii.is.alpha(c cast u8))
}

/// Checks for a blank ASCII character (`' '` or `'\t'`).
$[fn.abi(c), link.name]
pub export fn isblank(c types.int) types.int {
	to_bool_int(is_valid_ascii(c) && std.char.ascii.is.blank(c cast u8))
}

/// Checks for an ASCII control character.
$[fn.abi(c), link.name]
pub export fn iscntrl(c types.int) types.int {
	to_bool_int(is_valid_ascii(c) && std.char.ascii.is.cntrl(c cast u8))
}

/// Checks for an ASCII decimal digit.
$[fn.abi(c), link.name]
pub export fn isdigit(c types.int) types.int {
	to_bool_int(is_valid_ascii(c) && std.char.ascii.is.digit(c cast u8))
}

/// Checks for any printable ASCII character except space.
$[fn.abi(c), link.name]
pub export fn isgraph(c types.int) types.int {
	to_bool_int(is_valid_ascii(c) && std.char.ascii.is.graph(c cast u8))
}

/// Checks for a lowercase ASCII letter.
$[fn.abi(c), link.name]
pub export fn islower(c types.int) types.int {
	to_bool_int(is_valid_ascii(c) && std.char.ascii.is.lower(c cast u8))
}

/// Checks for any printable ASCII character including space.
$[fn.abi(c), link.name]
pub export fn isprint(c types.int) types.int {
	to_bool_int(is_valid_ascii(c) && std.char.ascii.is.print(c cast u8))
}

/// Checks for an ASCII punctuation character.
$[fn.abi(c), link.name]
pub export fn ispunct(c types.int) types.int {
	to_bool_int(is_valid_ascii(c) && std.char.ascii.is.punct(c cast u8))
}

/// Checks for an ASCII whitespace character.
$[fn.abi(c), link.name]
pub export fn isspace(c types.int) types.int {
	to_bool_int(is_valid_ascii(c) && std.char.ascii.is.space(c cast u8))
}

/// Checks for an uppercase ASCII letter.
$[fn.abi(c), link.name]
pub export fn isupper(c types.int) types.int {
	to_bool_int(is_valid_ascii(c) && std.char.ascii.is.upper(c cast u8))
}

/// Checks for an ASCII hexadecimal digit.
$[fn.abi(c), link.name]
pub export fn isxdigit(c types.int) types.int {
	to_bool_int(is_valid_ascii(c) && std.char.ascii.is.xdigit(c cast u8))
}

/// Converts an uppercase ASCII letter to lowercase.
$[fn.abi(c), link.name]
pub export fn tolower(c types.int) types.int {
	if is_valid_ascii(c) {
		return (std.char.ascii.to.lower(c cast u8)) cast types.int;
	}
	c
}

/// Converts a lowercase ASCII letter to uppercase.
$[fn.abi(c), link.name]
pub export fn toupper(c types.int) types.int {
	if is_valid_ascii(c) {
		return (std.char.ascii.to.upper(c cast u8)) cast types.int;
	}
	c
}

/// Checks whether `c` is a 7-bit ASCII value.
$[fn.abi(c), link.name]
pub export fn isascii(c types.int) types.int {
	to_bool_int(is_valid_ascii(c) && std.char.ascii.is.ascii(c cast u8))
}

/// Masks `c` to a 7-bit ASCII value.
$[fn.abi(c), link.name]
pub export fn toascii(c types.int) types.int {
	(std.char.ascii.to.ascii(c cast u8)) cast types.int
}
