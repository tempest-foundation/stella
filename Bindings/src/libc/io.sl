mod bind.libc.io;
import "./types.sl";

struct FILE;

/// Writes a character to standard output.
$[fn.abi(c), link.name]
pub extern fn putchar(c bind.libc.types.int) bind.libc.types.int;

/// Writes a NUL-terminated string and trailing newline to standard output.
$[fn.abi(c), link.name]
pub extern fn puts(s *bind.libc.types.char) bind.libc.types.int;

/// Writes a NUL-terminated string to `stream`.
$[fn.abi(c), link.name]
pub extern fn fputs(
	$!mem.alias s *bind.libc.types.char,
	$!mem.alias stream *FILE
) bind.libc.types.int;

/// Formats and writes output to standard output.
$[fn.abi(c), link.name]
pub extern fn printf($!mem.alias format *bind.libc.types.char, ...) bind.libc.types.int;

/// Formats and writes output to `stream`.
$[fn.abi(c), link.name]
pub extern fn fprintf(
	$!mem.alias stream *FILE,
	$!mem.alias format *bind.libc.types.char,
	...
) bind.libc.types.int;
