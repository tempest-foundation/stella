mod errno;
import "./types.sl";

let mut g_errno types.int = 0;

/// Returns a pointer to the `errno` storage.
$[fn.abi(c), link.name]
pub export fn __errno_location() *mut types.int {
	&g_errno
}
