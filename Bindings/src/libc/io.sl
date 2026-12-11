mod bind.libc.io;
import "./types.sl";

struct FILE;

/// Writes a character to standard output.
$[fn.abi(c), link.name, diag.discard]
pub extern fn putchar(c bind.libc.types.int) bind.libc.types.int;

/// Writes a NUL-terminated string and trailing newline to standard output.
$[fn.abi(c), link.name, diag.discard]
pub extern fn puts(s [*]u8) bind.libc.types.int;

/// Writes a NUL-terminated string to `stream`.
$[fn.abi(c), link.name, diag.discard]
pub extern fn fputs(s [*]u8, stream *FILE) bind.libc.types.int;

/// Formats and writes output to standard output.
$[fn.abi(c), link.name, diag.discard]
pub extern fn printf(format [*]u8, ...) bind.libc.types.int;

/// Formats and writes output to `stream`.
$[fn.abi(c), link.name, diag.discard]
pub extern fn fprintf(stream *FILE, format [*]u8, ...) bind.libc.types.int;
