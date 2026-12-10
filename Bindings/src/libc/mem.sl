mod bind.libc.mem;
import "./types.sl";

/// Allocates `size` bytes of uninitialized memory.
$[fn.abi(c), link.name, !diag.discard("store or free allocated pointer")]
pub extern fn malloc(size bind.libc.types.size) *mut opaque;

/// Frees a block previously returned by `malloc`, `calloc`, or `realloc`.
$[fn.abi(c), link.name]
pub extern fn free(p *mut opaque);

/// Allocates zero-initialized memory for `n` elements of `size` bytes.
$[fn.abi(c), link.name, !diag.discard("store or free allocated pointer")]
pub extern fn calloc(n bind.libc.types.size, size bind.libc.types.size) *mut opaque;

/// Resizes an allocated memory block to `size` bytes.
$[fn.abi(c), link.name, !diag.discard("store or free reallocated pointer")]
pub extern fn realloc(p *mut opaque, size bind.libc.types.size) *mut opaque;

/// Resizes an allocated memory block for `n` elements of `size` bytes with overflow checking.
$[fn.abi(c), link.name, !diag.discard("store or free reallocated pointer")]
pub extern fn reallocarray(
	p *mut opaque, n bind.libc.types.size,
	size bind.libc.types.size
) *mut opaque;
