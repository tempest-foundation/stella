mod std.mem.fixed;
import "./allocator.sl";
import "std/err.sl";

/// Bump allocator operating over a caller-owned byte slice without heap allocation.
pub struct Allocator {
	buffer []mut u8,
	offset usize,
	last_offset usize
}

impl Allocator {
	/// Initializes a fixed-buffer `Allocator` backed by `buffer`.
	pub export fn init(buffer []mut u8) Allocator {
		.{
			buffer = buffer,
			offset = 0,
			last_offset = 0
		}
	}

	/// Captures the current bump offset for a later `rewind`.
	$opt.inline
	pub export fn mark(self *Self) usize {
		self.offset
	}

	/// Rewinds the bump offset back to a previously captured `mark`.
	pub export fn rewind(self *mut Self, mark usize) {
		if mark <= self.offset {
			self.offset = mark;
			self.last_offset = mark;
		}
	}

	/// Resets the bump offset to zero, invalidating all prior allocations.
	pub export fn reset(self *mut Self) {
		self.offset = 0;
		self.last_offset = 0;
	}

	/// Returns the number of bytes currently consumed from the backing buffer.
	$opt.inline
	pub export fn used(self *Self) usize {
		self.offset
	}

	/// Returns the number of unused bytes remaining in the backing buffer.
	$opt.inline
	pub export fn remaining(self *Self) usize {
		if self.offset >= self.buffer.len {
			return 0;
		}
		self.buffer.len - self.offset
	}

	/// Returns `true` if `ptr` points within the backing buffer.
	$opt.inline
	pub export fn owns(self *Self, ptr *u8) bool {
		let base usize = self.buffer.ptr cast _;
		let addr usize = ptr cast _;
		addr >= base && addr - base < self.buffer.len
	}
}

impl std.mem.Allocator for Allocator {
	/// Allocates `size` bytes aligned to `align` from the remaining buffer capacity.
	pub export fn alloc(
		self *mut Self,
		size usize,
		align usize
	) std.err.Result<*mut u8, std.err.Code> {
		if size == 0 || !std.mem.is_valid_align(align) {
			return .Err(.InvalidArgument);
		}
		if self.offset > self.buffer.len {
			return .Err(.InvalidArgument);
		}
		let base usize = self.buffer.ptr cast _;
		if self.offset > std.mem.MAX_USIZE - base {
			return .Err(.CannotAllocateMemory);
		}
		let current = base + self.offset;
		let aligned = match std.mem.align.up(current, align) {
			.Some(v) => v,
			.None => return .Err(.CannotAllocateMemory)
		};
		let padding = aligned - current;
		let avail = self.buffer.len - self.offset;
		if padding > avail || size > avail - padding {
			return .Err(.CannotAllocateMemory);
		}
		self.last_offset = self.offset;
		self.offset += padding + size;
		.Ok((self.buffer.ptr + (aligned - base)) cast _)
	}

	/// Resizes an allocation in place when it is the most recent allocation or shrinking.
	pub export fn resize(
		self *mut Self,
		ptr *mut u8,
		old_size usize,
		new_size usize,
		align usize
	) bool {
		if old_size == 0 || new_size == 0 || !std.mem.is_valid_align(align) {
			return false;
		}
		if ((ptr cast usize) & (align - 1)) != 0 || !self.owns(ptr cast _) {
			return false;
		}
		let base usize = self.buffer.ptr cast _;
		let rel = (ptr cast usize) - base;
		if rel > self.offset || old_size > self.offset - rel {
			return false;
		}
		if rel + old_size == self.offset {
			if new_size <= old_size {
				self.offset -= old_size - new_size;
				return true;
			}
			let extra = new_size - old_size;
			if extra > self.buffer.len - self.offset {
				return false;
			}
			self.offset += extra;
			return true;
		}
		new_size <= old_size
	}

	/// Reclaims `ptr` (including alignment padding) if it was the most recent allocation.
	pub export fn free(self *mut Self, ptr *u8, size usize, align usize) {
		if size == 0 || !std.mem.is_valid_align(align) {
			return;
		}
		if ((ptr cast usize) & (align - 1)) != 0 || !self.owns(ptr) {
			return;
		}
		let base usize = self.buffer.ptr cast _;
		let rel = (ptr cast usize) - base;
		if rel <= self.offset && size <= self.offset - rel && rel + size == self.offset {
			let next_offset = if self.last_offset <= rel { self.last_offset } else { rel };
			self.offset = next_offset;
			self.last_offset = next_offset;
		}
	}
}
