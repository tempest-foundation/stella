mod bind.libc.str;
import "./types.sl";

/// Returns the length of the NUL-terminated string `s`.
$[fn.abi(c), link.name, !diag.discard]
pub extern fn strlen(s *bind.libc.types.char) bind.libc.types.size;

/// Lexicographically compares two NUL-terminated strings.
$[fn.abi(c), link.name, !diag.discard]
pub extern fn strcmp(
	s1 *bind.libc.types.char,
	s2 *bind.libc.types.char
) bind.libc.types.int;

/// Copies NUL-terminated string `src` into `dst`.
$[fn.abi(c), link.name]
pub extern fn strcpy(
	$!mem.alias dst *mut bind.libc.types.char,
	$!mem.alias src *mut bind.libc.types.char
) *mut bind.libc.types.char;
