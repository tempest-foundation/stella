mod std.mem;
import "std/err.sl";

/// Maximum value representable by `usize`.
pub export const let MAX_USIZE usize = (0 cast usize) -% 1;

mod word {
	pub const let SIZE usize = @of.size(usize);
	pub const let MASK usize = SIZE - 1;
}

$[opt.inline, fn.pure]
fn fill_word(value u8) usize {
	let mut p = value cast usize;
	p |= p << 8;
	p |= p << 16;
	const if @of.bits(usize) >= 64 {
		p |= p << 32;
	}
	p
}

/// Interface for memory allocators.
pub trait Allocator {
	/// Allocates `size` bytes aligned to `align` and returns a pointer or an error.
	fn alloc(self *mut Self, size usize, align usize) std.err.Result<*mut u8, std.err.Code>;
	/// Allocates `size` zero-initialized bytes aligned to `align`.
	fn alloc_zeroed(
		self *mut Self,
		size usize,
		align usize
	) std.err.Result<*mut u8, std.err.Code> {
		let p = std.err.try!(self.alloc(size, align));
		set(p cast _, 0, size);
		.Ok(p)
	}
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
$[opt.inline, fn.pure]
pub export fn is_valid_align(align usize) bool {
	if align == 0 {
		return false;
	}
	(align & (align -% 1)) == 0
}

/// Alignment helpers for unsigned sizes and addresses.
pub mod align {
	/// Rounds `value` up to the next multiple of `align`, or `None` on invalid alignment
	/// or overflow.
	$[opt.inline, fn.pure]
	pub export fn up(value usize, align usize) std.err.Option<usize> {
		if !is_valid_align(align) {
			return .None;
		}
		let mask = align -% 1;
		if value > MAX_USIZE - mask {
			return .None;
		}
		.Some((value + mask) & ~mask)
	}

	/// Rounds `value` down to a multiple of `align`, or `None` on invalid alignment.
	$[opt.inline, fn.pure]
	pub export fn down(value usize, align usize) std.err.Option<usize> {
		if !is_valid_align(align) {
			return .None;
		}
		let mask = align -% 1;
		.Some(value & ~mask)
	}
}

/// Returns a non-null, properly aligned, zero-length mutable slice for `T`.
$[opt.inline, fn.pure]
pub fn empty_slice<T>() []mut T {
	let raw ?[*]mut T = @of.align(T) cast _;
	if raw == null {
		unreachable;
	}
	raw[0..0]
}

/// Swaps the values stored at `a` and `b`.
$opt.inline
pub fn swap<T>(a *mut T, b *mut T) {
	let tmp = *a;
	*a = *b;
	*b = tmp;
}

/// Copies exactly `n` bytes from `src` to `dst`. Regions must not overlap.
pub export fn copy(dst [*]mut u8, src [*]u8, n usize) {
	if n == 0 || dst == (src mutcast) {
		return;
	}
	let mut i usize = 0;
	let d_addr usize = dst cast _;
	let s_addr usize = src cast _;
	if n >= word.SIZE * 2 && (d_addr & word.MASK) == (s_addr & word.MASK) {
		let lead = (word.SIZE - (d_addr & word.MASK)) & word.MASK;
		for i < lead {
			dst[i] = src[i];
			i += 1;
		}
		let dw [*]mut usize = (dst + i) cast _;
		let sw [*]usize = (src + i) cast _;
		let words = (n - i) / word.SIZE;
		let mut w usize = 0;
		for w + 4 <= words {
			dw[w] = sw[w];
			dw[w + 1] = sw[w + 1];
			dw[w + 2] = sw[w + 2];
			dw[w + 3] = sw[w + 3];
			w += 4;
		}
		for w < words {
			dw[w] = sw[w];
			w += 1;
		}
		i += words * word.SIZE;
	}
	for i < n {
		dst[i] = src[i];
		i += 1;
	}
}

/// Copies exactly `n` bytes from `src` to `dst`, safely handling overlapping regions.
pub export fn move(dst [*]mut u8, src [*]u8, n usize) {
	if n == 0 || dst == (src mutcast) {
		return;
	}
	let d usize = dst cast _;
	let s usize = src cast _;
	if d < s || d - s >= n {
		copy(dst, src, n);
		return;
	}
	let mut rem = n;
	if rem >= word.SIZE * 2 && ((d + rem) & word.MASK) == ((s + rem) & word.MASK) {
		let trail = (d + rem) & word.MASK;
		for let mut t usize = 0; t < trail; t += 1 {
			rem -= 1;
			dst[rem] = src[rem];
		}
		let words = rem / word.SIZE;
		let base = rem - words * word.SIZE;
		let dw [*]mut usize = (dst + base) cast _;
		let sw [*]usize = (src + base) cast _;
		let mut w = words;
		for w >= 4 {
			w -= 4;
			dw[w + 3] = sw[w + 3];
			dw[w + 2] = sw[w + 2];
			dw[w + 1] = sw[w + 1];
			dw[w] = sw[w];
		}
		for w > 0 {
			w -= 1;
			dw[w] = sw[w];
		}
		rem = base;
	}
	for rem > 0 {
		rem -= 1;
		dst[rem] = src[rem];
	}
}

/// Sets exactly `n` bytes of `dst` to `value`.
pub export fn set(dst [*]mut u8, value u8, n usize) {
	if n == 0 {
		return;
	}
	let mut i usize = 0;
	if n >= word.SIZE * 2 {
		let d_addr usize = dst cast _;
		let lead = (word.SIZE - (d_addr & word.MASK)) & word.MASK;
		for i < lead {
			dst[i] = value;
			i += 1;
		}
		let pattern = fill_word(value);
		let dw [*]mut usize = (dst + i) cast _;
		let words = (n - i) / word.SIZE;
		let mut w usize = 0;
		for w + 4 <= words {
			dw[w] = pattern;
			dw[w + 1] = pattern;
			dw[w + 2] = pattern;
			dw[w + 3] = pattern;
			w += 4;
		}
		for w < words {
			dw[w] = pattern;
			w += 1;
		}
		i += words * word.SIZE;
	}
	for i < n {
		dst[i] = value;
		i += 1;
	}
}

/// Zeroes `n` bytes starting at `dst`.
$opt.inline
pub export fn zero(dst [*]mut u8, n usize) {
	set(dst, 0, n);
}

/// Compares `n` bytes at `a` and `b`, returning `true` if all bytes are equal.
pub export fn eq(a [*]u8, b [*]u8, n usize) bool {
	if n == 0 || a == b {
		return true;
	}
	let mut i usize = 0;
	let a_addr usize = a cast _;
	let b_addr usize = b cast _;
	if n >= word.SIZE * 2 && (a_addr & word.MASK) == (b_addr & word.MASK) {
		let lead = (word.SIZE - (a_addr & word.MASK)) & word.MASK;
		for i < lead {
			if a[i] != b[i] {
				return false;
			}
			i += 1;
		}
		let aw [*]usize = (a + i) cast _;
		let bw [*]usize = (b + i) cast _;
		let words = (n - i) / word.SIZE;
		for let mut w usize = 0; w < words; w += 1 {
			if aw[w] != bw[w] {
				return false;
			}
		}
		i += words * word.SIZE;
	}
	for i < n {
		if a[i] != b[i] {
			return false;
		}
		i += 1;
	}
	true
}

/// Lexicographically compares `n` unsigned bytes at `a` and `b` (`-1`, `0`, or `1`).
pub export fn cmp(a [*]u8, b [*]u8, n usize) i32 {
	if n == 0 || a == b {
		return 0;
	}
	let mut i usize = 0;
	let a_addr usize = a cast _;
	let b_addr usize = b cast _;
	if n >= word.SIZE * 2 && (a_addr & word.MASK) == (b_addr & word.MASK) {
		let lead = (word.SIZE - (a_addr & word.MASK)) & word.MASK;
		for i < lead {
			if a[i] != b[i] {
				return if a[i] < b[i] { -1 } else { 1 };
			}
			i += 1;
		}
		let aw [*]usize = (a + i) cast _;
		let bw [*]usize = (b + i) cast _;
		let words = (n - i) / word.SIZE;
		let mut w usize = 0;
		for w < words {
			if aw[w] != bw[w] {
				break;
			}
			w += 1;
		}
		i += w * word.SIZE;
	}
	for i < n {
		if a[i] != b[i] {
			return if a[i] < b[i] { -1 } else { 1 };
		}
		i += 1;
	}
	0
}

/// Copies up to `dst.len` bytes from `src` into `dst` and returns the count copied.
$opt.inline
pub export fn copy_slice(dst []mut u8, src []u8) usize {
	let n = if dst.len < src.len { dst.len } else { src.len };
	move(dst.ptr, src.ptr, n);
	n
}

/// Sets all bytes in `dst` to `value`.
$opt.inline
pub export fn fill(dst []mut u8, value u8) {
	set(dst.ptr, value, dst.len);
}

/// Allocation helpers using an `Allocator`.
pub mod alloc {
	/// Allocates `size` zero-initialized bytes using `allocator`.
	$opt.inline
	pub fn zeroed<A Allocator>(
		allocator *mut A,
		size usize,
		align usize
	) std.err.Result<*mut u8, std.err.Code> {
		allocator.alloc_zeroed(size, align)
	}

	/// Allocates a mutable slice of `count` elements of type `T` using `allocator`.
	///
	/// Empty slices and zero-sized element types return an aligned sentinel slice
	/// without invoking the underlying allocator.
	pub fn slice_with<T, A Allocator>(
		allocator *mut A,
		count usize
	) std.err.Result<[]mut T, std.err.Code> {
		let elem_size = @of.size(T);
		if count == 0 || elem_size == 0 {
			let raw ?[*]mut T = @of.align(T) cast _;
			if raw == null {
				unreachable;
			}
			return .Ok(raw[0..count]);
		}
		if count > MAX_USIZE / elem_size {
			return .Err(.CannotAllocateMemory);
		}
		let total = count * elem_size;
		let p = std.err.try!(allocator.alloc(total, @of.align(T)));
		.Ok((p cast [*]mut T)[0..count])
	}

	/// Allocates a zero-initialized mutable slice of `count` elements of type `T`.
	pub fn slice_zeroed<T, A Allocator>(
		allocator *mut A,
		count usize
	) std.err.Result<[]mut T, std.err.Code> {
		let elem_size = @of.size(T);
		if count == 0 || elem_size == 0 {
			let raw ?[*]mut T = @of.align(T) cast _;
			if raw == null {
				unreachable;
			}
			return .Ok(raw[0..count]);
		}
		if count > MAX_USIZE / elem_size {
			return .Err(.CannotAllocateMemory);
		}
		let total = count * elem_size;
		let p = std.err.try!(allocator.alloc_zeroed(total, @of.align(T)));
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
	if old_size == 0 || new_size == 0 || !is_valid_align(align) {
		return .Err(.InvalidArgument);
	}
	if allocator.resize(ptr, old_size, new_size, align) {
		return .Ok(ptr);
	}
	let new_ptr = std.err.try!(allocator.alloc(new_size, align));
	let n = if old_size < new_size { old_size } else { new_size };
	copy(new_ptr cast _, ptr cast _, n);
	allocator.free(ptr, old_size, align);
	.Ok(new_ptr)
}

/// Allocates space for a single value of type `T` using `allocator`.
pub fn create<T, A Allocator>(allocator *mut A) std.err.Result<*mut T, std.err.Code> {
	let raw_size = @of.size(T);
	let alloc_size = if raw_size == 0 { 1 } else { raw_size };
	let p = std.err.try!(allocator.alloc(alloc_size, @of.align(T)));
	.Ok(p cast _)
}

/// Frees a single value of type `T` previously allocated with `create`.
pub fn destroy<T, A Allocator>(allocator *mut A, ptr *T) {
	let raw_size = @of.size(T);
	let alloc_size = if raw_size == 0 { 1 } else { raw_size };
	allocator.free(ptr cast _, alloc_size, @of.align(T));
}

/// Frees a slice previously allocated with `alloc.slice_with` or `alloc.slice_zeroed`.
pub fn free_slice_with<T, A Allocator>(allocator *mut A, slice []T) {
	let elem_size = @of.size(T);
	if slice.len == 0 || elem_size == 0 {
		return;
	}
	allocator.free(slice.ptr cast _, slice.len * elem_size, @of.align(T));
}

/// Allocates a copy of `src` using `allocator`.
pub fn dupe<T, A Allocator>(
	allocator *mut A,
	src []T
) std.err.Result<[]mut T, std.err.Code> {
	let dst = std.err.try!(alloc.slice_with<T, A>(allocator, src.len));
	let elem_size = @of.size(T);
	if src.len > 0 && elem_size > 0 {
		copy(dst.ptr cast _, src.ptr cast _, src.len * elem_size);
	}
	.Ok(dst)
}
