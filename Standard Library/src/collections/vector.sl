mod std.collections;
import "std/err.sl";
import "std/io/io.sl";
import "std/math/sort.sl";
import "std/math/sort/default.sl";
import "std/math/sort/search.sl";
import "std/mem.sl";

/// Default initial element capacity allocated when growing an empty `Vector`.
pub export const let DEFAULT_INITIAL_CAPACITY usize = 8;

/// Growable contiguous array backed by an explicit `Allocator`.
pub struct Vector<T, A Allocator> {
	allocator *mut A,
	ptr ?[*]mut T,
	len usize,
	cap usize
}

impl<T, A Allocator> Vector<T, A> {
	/// Initializes an empty `Vector` without allocating memory.
	pub fn init(allocator *mut A) Vector<T, A> {
		.{
			allocator = allocator,
			ptr = null,
			len = 0,
			cap = 0
		}
	}

	/// Initializes a `Vector` with space for at least `capacity` elements.
	pub fn init_with_capacity(
		allocator *mut A,
		capacity usize
	) std.err.Result<Vector<T, A>, std.err.Code> {
		let mut vec Vector<T, A> = init(allocator);
		if capacity > 0 {
			let err = vec.reserve_exact(capacity);
			if err != .Success {
				return .Err(err);
			}
		}
		.Ok(vec)
	}

	/// Initializes a `Vector` by copying all elements from `slice`.
	pub fn from_slice(allocator *mut A, slice []T) std.err.Result<Vector<T, A>, std.err.Code> {
		let mut vec Vector<T, A> = init(allocator);
		if slice.len > 0 {
			let err = vec.extend_from_slice(slice);
			if err != .Success {
				vec.deinit();
				return .Err(err);
			}
		}
		.Ok(vec)
	}

	/// Releases the backing buffer and resets the vector to empty.
	pub fn deinit(self *mut Self) {
		let elem_size = @of.size(T);
		let p ?[*]mut T = self.ptr;
		if elem_size > 0 && p != null && self.cap > 0 {
			self.allocator.free(p cast _, self.cap * elem_size, @of.align(T));
		}
		self.ptr = null;
		self.len = 0;
		self.cap = 0;
	}

	/// Returns an independent copy of this vector using the same allocator.
	pub fn clone(self *Self) std.err.Result<Vector<T, A>, std.err.Code> {
		from_slice(self.allocator, self.as_slice())
	}

	/// Returns the number of elements currently stored.
	pub fn len(self *Self) usize {
		self.len
	}

	/// Returns the number of elements the backing buffer can hold without reallocating.
	pub fn capacity(self *Self) usize {
		if @of.size(T) == 0 {
			return std.mem.MAX_USIZE;
		}
		self.cap
	}

	/// Returns `true` when the vector contains no elements.
	pub fn is_empty(self *Self) bool {
		self.len == 0
	}

	fn reallocate(self *mut Self, new_cap usize) std.err.Code {
		let elem_size = @of.size(T);
		if elem_size == 0 {
			return .Success;
		}
		if new_cap == 0 {
			let p ?[*]mut T = self.ptr;
			if p != null && self.cap > 0 {
				self.allocator.free(p cast _, self.cap * elem_size, @of.align(T));
			}
			self.ptr = null;
			self.cap = 0;
			return .Success;
		}
		if new_cap > std.mem.MAX_USIZE / elem_size {
			return .CannotAllocateMemory;
		}
		let old_bytes = self.cap * elem_size;
		let new_bytes = new_cap * elem_size;
		let p ?[*]mut T = self.ptr;
		let raw_old ?*mut u8 = if p != null { (p cast ?*mut u8) } else { null };
		match std.mem.realloc<A>(
			self.allocator,
			raw_old,
			old_bytes,
			new_bytes,
			@of.align(T)
		) {
			.Ok(raw) => {
				self.ptr = raw cast ?[*]mut T;
				self.cap = new_cap;
				return .Success;
			}
			.Err(e) => return e
		}
	}

	fn ensure_total_capacity(self *mut Self, min_cap usize) std.err.Code {
		let elem_size = @of.size(T);
		if elem_size == 0 {
			return .Success;
		}
		if min_cap <= self.cap {
			return .Success;
		}
		let max_elems = std.mem.MAX_USIZE / elem_size;
		if min_cap > max_elems {
			return .CannotAllocateMemory;
		}
		let mut grown usize = if self.cap == 0 {
			DEFAULT_INITIAL_CAPACITY
		} else if self.cap > max_elems / 2 {
			max_elems
		} else {
			self.cap * 2
		};
		if grown > max_elems {
			grown = max_elems;
		}
		let new_cap usize = if grown > min_cap { grown } else { min_cap };
		self.reallocate(new_cap)
	}

	/// Ensures capacity for at least `additional` more elements using amortized growth.
	pub fn reserve(self *mut Self, additional usize) std.err.Code {
		if additional == 0 {
			return .Success;
		}
		if additional > std.mem.MAX_USIZE - self.len {
			return .CannotAllocateMemory;
		}
		self.ensure_total_capacity(self.len + additional)
	}

	/// Ensures capacity for at least `additional` more elements without over-allocating.
	pub fn reserve_exact(self *mut Self, additional usize) std.err.Code {
		if additional == 0 {
			return .Success;
		}
		if additional > std.mem.MAX_USIZE - self.len {
			return .CannotAllocateMemory;
		}
		let target = self.len + additional;
		if target <= self.cap {
			return .Success;
		}
		self.reallocate(target)
	}

	/// Shrinks the backing allocation to match `len`, freeing it if empty.
	pub fn shrink_to_fit(self *mut Self) std.err.Code {
		if @of.size(T) == 0 || self.len == self.cap {
			return .Success;
		}
		self.reallocate(self.len)
	}

	/// Sets the length to zero while retaining the allocated capacity.
	pub fn clear(self *mut Self) {
		self.len = 0;
	}

	/// Shortens the vector to `new_len` elements if `new_len < len`.
	pub fn truncate(self *mut Self, new_len usize) {
		if new_len >= self.len {
			return;
		}
		self.len = new_len;
	}

	/// Resizes the vector to `new_len`, filling any new slots with `fill_value`.
	pub fn resize(self *mut Self, new_len usize, fill_value T) std.err.Code {
		if new_len <= self.len {
			self.len = new_len;
			return .Success;
		}
		let err = self.ensure_total_capacity(new_len);
		if err != .Success {
			return err;
		}
		if @of.size(T) > 0 {
			let ptr ?[*]mut T = self.ptr;
			if ptr == null {
				return .CannotAllocateMemory;
			}
			for let mut i usize = self.len; i < new_len; i += 1 {
				ptr[i] = fill_value;
			}
		}
		self.len = new_len;
		.Success
	}

	/// Returns a copy of the element at `index`, or `None` if out of bounds.
	pub fn get(self *Self, index usize) std.err.Option<T> {
		if index >= self.len {
			return .None;
		}
		if @of.size(T) == 0 {
			let mut zst [1]T;
			return .Some(zst[0]);
		}
		let p ?[*]mut T = self.ptr;
		if p == null {
			return .None;
		}
		.Some(p[index])
	}

	/// Returns a read-only pointer to the element at `index`, or `null` if out of bounds.
	pub fn get_ptr(self *Self, index usize) ?*T {
		if index >= self.len {
			return null;
		}
		if @of.size(T) == 0 {
			let mut zst [1]T;
			return (&zst[0]) cast *T;
		}
		let p ?[*]mut T = self.ptr;
		if p == null {
			return null;
		}
		&p[index]
	}

	/// Returns a mutable pointer to the element at `index`, or `null` if out of bounds.
	pub fn get_mut(self *mut Self, index usize) ?*mut T {
		if index >= self.len {
			return null;
		}
		if @of.size(T) == 0 {
			let mut zst [1]T;
			return (&zst[0]) cast *mut T;
		}
		let p ?[*]mut T = self.ptr;
		if p == null {
			return null;
		}
		&p[index]
	}

	/// Overwrites the element at `index` with `value`, returning `false` if out of bounds.
	pub fn set(self *mut Self, index usize, value T) bool {
		if index >= self.len {
			return false;
		}
		if @of.size(T) > 0 {
			let p ?[*]mut T = self.ptr;
			if p == null {
				return false;
			}
			p[index] = value;
		}
		true
	}

	/// Returns the first element, or `None` if the vector is empty.
	pub fn first(self *Self) std.err.Option<T> {
		self.get(0)
	}

	/// Returns the last element, or `None` if the vector is empty.
	pub fn last(self *Self) std.err.Option<T> {
		if self.len == 0 {
			return .None;
		}
		self.get(self.len - 1)
	}

	/// Returns an immutable slice viewing all active elements.
	pub fn as_slice(self *Self) []T {
		if self.len == 0 {
			let mut empty [0]T;
			return empty[0..0];
		}
		if @of.size(T) == 0 {
			let mut zst [0]T;
			return zst[0..self.len];
		}
		let p ?[*]mut T = self.ptr;
		if p == null {
			let mut empty [0]T;
			return empty[0..0];
		}
		p[0..self.len]
	}

	/// Returns a mutable slice viewing all active elements.
	pub fn as_mut_slice(self *mut Self) []mut T {
		if self.len == 0 {
			let mut empty [0]T;
			return empty[0..0];
		}
		if @of.size(T) == 0 {
			let mut zst [0]T;
			return zst[0..self.len];
		}
		let p ?[*]mut T = self.ptr;
		if p == null {
			let mut empty [0]T;
			return empty[0..0];
		}
		p[0..self.len]
	}

	/// Returns a read-only pointer to the start of the buffer, or `null` if unallocated.
	pub fn as_ptr(self *Self) ?[*]T {
		if @of.size(T) == 0 && self.len > 0 {
			let mut zst [0]T;
			return zst[..].ptr;
		}
		self.ptr
	}

	/// Returns a mutable pointer to the start of the buffer, or `null` if unallocated.
	pub fn as_mut_ptr(self *mut Self) ?[*]mut T {
		if @of.size(T) == 0 && self.len > 0 {
			let mut zst [0]T;
			return zst[..].ptr;
		}
		self.ptr
	}

	/// Appends `value` to the end of the vector, growing capacity if needed.
	pub fn push(self *mut Self, value T) std.err.Code {
		let err = self.reserve(1);
		if err != .Success {
			return err;
		}
		if @of.size(T) > 0 {
			let p ?[*]mut T = self.ptr;
			if p == null {
				return .InvalidArgument;
			}
			p[self.len] = value;
		}
		self.len += 1;
		.Success
	}

	/// Removes and returns the last element, or `None` if the vector is empty.
	pub fn pop(self *mut Self) std.err.Option<T> {
		if self.len == 0 {
			return .None;
		}
		self.len -= 1;
		if @of.size(T) == 0 {
			let mut zst [1]T;
			return .Some(zst[0]);
		}
		let p ?[*]mut T = self.ptr;
		if p == null {
			return .None;
		}
		.Some(p[self.len])
	}

	/// Inserts `value` at `index`, shifting subsequent elements right.
	pub fn insert(self *mut Self, index usize, value T) std.err.Code {
		if index > self.len {
			return .InvalidArgument;
		}
		let err = self.reserve(1);
		if err != .Success {
			return err;
		}
		let elem_size = @of.size(T);
		if elem_size > 0 {
			let p ?[*]mut T = self.ptr;
			if p == null {
				return .InvalidArgument;
			}
			let tail_count = self.len - index;
			if tail_count > 0 {
				std.mem.move(
					(&p[index + 1]) cast _,
					(&p[index]) cast _,
					tail_count * elem_size
				);
			}
			p[index] = value;
		}
		self.len += 1;
		.Success
	}

	/// Removes and returns the element at `index`, shifting subsequent elements left.
	pub fn remove(self *mut Self, index usize) std.err.Option<T> {
		if index >= self.len {
			return .None;
		}
		let elem_size = @of.size(T);
		if elem_size == 0 {
			self.len -= 1;
			let mut zst [1]T;
			return .Some(zst[0]);
		}
		let p ?[*]mut T = self.ptr;
		if p == null {
			return .None;
		}
		let value = p[index];
		let tail_count = self.len - index - 1;
		if tail_count > 0 {
			std.mem.move(
				(&p[index]) cast _,
				(&p[index + 1]) cast _,
				tail_count * elem_size
			);
		}
		self.len -= 1;
		.Some(value)
	}

	/// Removes and returns the element at `index` in O(1) time by swapping with the last element.
	pub fn swap_remove(self *mut Self, index usize) std.err.Option<T> {
		if index >= self.len {
			return .None;
		}
		self.len -= 1;
		if @of.size(T) == 0 {
			let mut zst [1]T;
			return .Some(zst[0]);
		}
		let p ?[*]mut T = self.ptr;
		if p == null {
			return .None;
		}
		let value = p[index];
		if index != self.len {
			p[index] = p[self.len];
		}
		.Some(value)
	}

	/// Appends all elements from `slice` to the end of the vector.
	pub fn extend_from_slice(self *mut Self, slice []T) std.err.Code {
		if slice.len == 0 {
			return .Success;
		}
		let err = self.reserve(slice.len);
		if err != .Success {
			return err;
		}
		let elem_size = @of.size(T);
		if elem_size > 0 {
			let p ?[*]mut T = self.ptr;
			if p == null {
				return .InvalidArgument;
			}
			std.mem.copy(
				(&p[self.len]) cast _,
				slice.ptr cast _,
				slice.len * elem_size
			);
		}
		self.len += slice.len;
		.Success
	}

	/// Retains only the elements for which `pred` returns `true`, preserving order.
	pub fn retain(self *mut Self, pred fn(*T) bool) {
		if self.len == 0 || @of.size(T) == 0 {
			return;
		}
		let p ?[*]mut T = self.ptr;
		if p == null {
			return;
		}
		let mut write usize = 0;
		for let mut read usize = 0; read < self.len; read += 1 {
			if pred(&p[read]) {
				if write != read {
					p[write] = p[read];
				}
				write += 1;
			}
		}
		self.len = write;
	}

	/// Reverses the order of elements in place.
	pub fn reverse(self *mut Self) {
		if self.len < 2 || @of.size(T) == 0 {
			return;
		}
		let mut left usize = 0;
		let mut right = self.len - 1;
		for left < right {
			let _ = self.swap(left, right);
			left += 1;
			right -= 1;
		}
	}

	/// Swaps the elements at indices `a` and `b`, returning `false` if either is out of bounds.
	pub fn swap(self *mut Self, a usize, b usize) bool {
		if a >= self.len || b >= self.len {
			return false;
		}
		if a == b || @of.size(T) == 0 {
			return true;
		}
		let p ?[*]mut T = self.ptr;
		if p == null {
			return false;
		}
		let tmp = p[a];
		p[a] = p[b];
		p[b] = tmp;
		true
	}
}

impl<T Ord, A Allocator> Vector<T, A> {
	/// Sorts the vector in place using an unstable O(n log n) sort.
	pub fn sort(self *mut Self) {
		if self.len < 2 {
			return;
		}
		std.math.sort.unstable<T>(self.as_mut_slice());
	}

	/// Sorts the vector in place using a stable O(n log n) sort.
	pub fn sort_stable(self *mut Self) {
		if self.len < 2 {
			return;
		}
		std.math.sort.stable<T>(self.as_mut_slice());
	}

	/// Searches a sorted vector for `key`, returning its index or `None`.
	pub fn binary_search(self *Self, key *T) std.err.Option<usize> {
		if self.len == 0 {
			return .None;
		}
		std.math.sort.binary_search<T>(self.as_slice(), key)
	}

	/// Returns the first index in a sorted vector whose element is not less than `key`.
	pub fn lower_bound(self *Self, key *T) usize {
		if self.len == 0 {
			return 0;
		}
		std.math.sort.lower_bound<T>(self.as_slice(), key)
	}
}

impl<A Allocator> std.io.Writer for Vector<u8, A> {
	/// Appends all bytes from `buffer` to the byte vector.
	pub fn write(self *mut Self, buffer []u8) std.err.Result<usize, std.err.Code> {
		let err = self.extend_from_slice(buffer);
		if err != .Success {
			return .Err(err);
		}
		.Ok(buffer.len)
	}
}
