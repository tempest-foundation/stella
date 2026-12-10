mod std.mem;
import "std/err.sl";

/// Maximum value representable by `usize`.
pub export const let MAX_USIZE usize = (0 cast usize) -% 1;

/// Interface for memory allocators.
pub trait Allocator {
	/// Allocates `size` bytes aligned to `align` and returns a pointer or an error.
	fn alloc(self *mut Self, size usize, align usize) std.err.Result<*mut u8, std.err.Code>;
	/// Attempts to resize an existing allocation in place without moving `ptr`.
	fn resize(
		self *mut Self,
		ptr *mut u8,
		old_size usize,
		new_size usize,
		align usize
	) bool;
	/// Releases a previous allocation of `size` bytes with alignment `align`.
	fn free(self *mut Self, ptr *u8, size usize, align usize);
}

/// Returns `true` when `align` is a non-zero power of two.
pub export fn is_valid_align(align usize) bool {
	align != 0 && (align & (align - 1)) == 0
}

/// Alignment helpers for unsigned sizes and addresses.
pub mod align {
	/// Rounds `value` up to the next multiple of `align`, or `None` on invalid alignment
	/// or overflow.
	pub export fn up(value usize, align usize) std.err.Option<usize> {
		if !is_valid_align(align) {
			return .None;
		}
		let mask = align - 1;
		if value > MAX_USIZE - mask {
			return .None;
		}
		.Some((value + mask) & ~mask)
	}

	/// Rounds `value` down to a multiple of `align`, or `None` on invalid alignment.
	pub export fn down(value usize, align usize) std.err.Option<usize> {
		if !is_valid_align(align) {
			return .None;
		}
		let mask = align - 1;
		.Some(value & ~mask)
	}
}

/// Copies exactly `n` bytes from `src` to `dst`. Regions must not overlap.
pub export fn copy(dst [*]mut u8, src [*]u8, n usize) {
	if n == 0 || dst == (src mutcast) {
		return;
	}
	for let mut i usize = 0; i < n; i += 1 {
		dst[i] = src[i];
	}
}

/// Copies exactly `n` bytes from `src` to `dst`, safely handling overlapping regions.
pub export fn move(dst [*]mut u8, src [*]u8, n usize) {
	if n == 0 || dst == (src mutcast) {
		return;
	}
	let d usize = dst cast _;
	let s usize = src cast _;
	if d < s {
		for let mut i usize = 0; i < n; i += 1 {
			dst[i] = src[i];
		}
		return;
	}
	let mut i = n;
	for i > 0 {
		i -= 1;
		dst[i] = src[i];
	}
}

/// Sets exactly `n` bytes of `dst` to `value`.
pub export fn set(dst [*]mut u8, value u8, n usize) {
	if n == 0 {
		return;
	}
	for let mut i usize = 0; i < n; i += 1 {
		dst[i] = value;
	}
}

/// Compares `n` bytes at `a` and `b`, returning `true` if all bytes are equal.
pub export fn eq(a [*]u8, b [*]u8, n usize) bool {
	if n == 0 || a == b {
		return true;
	}
	for let mut i usize = 0; i < n; i += 1 {
		if a[i] != b[i] {
			return false;
		}
	}
	true
}

/// Copies up to `dst.len` bytes from `src` into `dst` and returns the count copied.
pub export fn copy_slice(dst []mut u8, src []u8) usize {
	let n usize = if dst.len < src.len { dst.len } else { src.len };
	move(dst.ptr, src.ptr, n);
	n
}

/// Sets all bytes in `dst` to `value`.
pub export fn fill(dst []mut u8, value u8) {
	set(dst.ptr, value, dst.len);
}

/// Allocation helpers using an `Allocator`.
pub mod alloc {
	/// Allocates `size` zero-initialized bytes using `allocator`.
	pub fn zeroed<A Allocator>(
		allocator *mut A,
		size usize,
		align usize
	) std.err.Result<*mut u8, std.err.Code> {
		let p = std.err.try!(allocator.alloc(size, align));
		set(p cast [*]mut u8, 0, size);
		.Ok(p)
	}

	/// Allocates a mutable slice of `count` elements of type `T` using `allocator`.
	pub fn slice_with<T, A Allocator>(
		allocator *mut A,
		count usize
	) std.err.Result<[]mut T, std.err.Code> {
		if count == 0 {
			return .Err(.InvalidArgument);
		}
		let elem_size = @of.size(T);
		let mut total usize = 1;
		if elem_size > 0 {
			if count > MAX_USIZE / elem_size {
				return .Err(.CannotAllocateMemory);
			}
			total = count * elem_size;
		}
		let p = std.err.try!(allocator.alloc(total, @of.align(T)));
		.Ok((p cast [*]mut T)[0..count])
	}
}

/// Resizes an allocation, moving its contents to a new allocation if in-place resize fails.
pub fn realloc<A Allocator>(
	allocator *mut A,
	ptr ?*mut u8,
	old_size usize,
	new_size usize,
	align usize
) std.err.Result<*mut u8, std.err.Code> {
	if ptr == null {
		if old_size != 0 {
			return .Err(.InvalidArgument);
		}
		return allocator.alloc(new_size, align);
	}
	if new_size == 0 || !is_valid_align(align) {
		return .Err(.InvalidArgument);
	}
	if allocator.resize(ptr, old_size, new_size, align) {
		return .Ok(ptr);
	}
	let new_ptr = std.err.try!(allocator.alloc(new_size, align));
	let n usize = if old_size < new_size { old_size } else { new_size };
	copy(new_ptr cast [*]mut u8, ptr cast [*]u8, n);
	allocator.free(ptr, old_size, align);
	.Ok(new_ptr)
}

/// Allocates space for a single value of type `T` using `allocator`.
pub fn create<T, A Allocator>(allocator *mut A) std.err.Result<*mut T, std.err.Code> {
	let raw_size = @of.size(T);
	let alloc_size usize = if raw_size == 0 { 1 } else { raw_size };
	let p = std.err.try!(allocator.alloc(alloc_size, @of.align(T)));
	.Ok(p cast _)
}

/// Frees a single value of type `T` previously allocated with `create`.
pub fn destroy<T, A Allocator>(allocator *mut A, ptr *T) {
	let raw_size = @of.size(T);
	let alloc_size usize = if raw_size == 0 { 1 } else { raw_size };
	allocator.free(ptr cast _, alloc_size, @of.align(T));
}

/// Frees a slice previously allocated with `alloc.slice_with`.
pub fn free_slice_with<T, A Allocator>(allocator *mut A, slice []T) {
	if slice.len == 0 {
		return;
	}
	let elem_size = @of.size(T);
	let total usize = if elem_size == 0 { 1 } else { slice.len * elem_size };
	allocator.free(slice.ptr cast _, total, @of.align(T));
}

/// Allocates a copy of `src` using `allocator`.
pub fn dupe<T, A Allocator>(
	allocator *mut A,
	src []T
) std.err.Result<[]mut T, std.err.Code> {
	let dst = std.err.try!(alloc.slice_with<T, A>(allocator, src.len));
	let elem_size = @of.size(T);
	if elem_size > 0 {
		copy(dst.ptr cast [*]mut u8, src.ptr cast [*]u8, src.len * elem_size);
	}
	.Ok(dst)
}
