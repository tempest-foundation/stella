mod bind.libc.str;
import "./types.sl";

/// Returns the length of the NUL-terminated string `s`.
$[fn.abi(c), link.name, !diag.discard]
pub extern fn strlen(s [*]u8) bind.libc.types.size;

/// Lexicographically compares two NUL-terminated strings.
$[fn.abi(c), link.name, !diag.discard]
pub extern fn strcmp(s1 [*]u8, s2 [*]u8) bind.libc.types.int;

/// Copies NUL-terminated string `src` into `dst`.
$[fn.abi(c), link.name, diag.discard]
pub extern fn strcpy(dst [*]mut u8, src [*]u8) [*]mut u8;
