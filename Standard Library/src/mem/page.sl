mod std.mem.page;
import "./allocator.sl";
import "std/arch/mem.sl";
import "std/err.sl";

/// Virtual memory page size in bytes.
pub export const let SIZE usize = 4096;

/// Stateless allocator backed directly by OS virtual memory pages.
pub struct Allocator;

impl Allocator {
	/// Returns a new page `Allocator` instance.
	pub export fn init() Allocator {
		.{}
	}
}

impl std.mem.Allocator for Allocator {
	/// Allocates at least `size` bytes aligned to `align` using OS page mappings.
	pub export fn alloc(
		_ *mut Self,
		size usize,
		align usize
	) std.err.Result<*mut u8, std.err.Code> {
		if size == 0 || !std.mem.is_valid_align(align) {
			return .Err(.InvalidArgument);
		}
		let mut aligned_size usize = 0;
		match std.mem.align.up(size, SIZE) {
			.Some(v) => aligned_size = v,
			.None => return .Err(.CannotAllocateMemory)
		}
		if align <= SIZE {
			let raw ?*mut u8 = std.arch.mem.alloc(aligned_size);
			if raw == null {
				return .Err(.CannotAllocateMemory);
			}
			return .Ok(raw);
		}
		let max_size = (0 cast usize) -% 1;
		if aligned_size > max_size - align {
			return .Err(.CannotAllocateMemory);
		}
		let total = aligned_size + align;
		let raw ?*mut u8 = std.arch.mem.alloc(total);
		if raw == null {
			return .Err(.CannotAllocateMemory);
		}
		let base usize = raw cast _;
		let mut aligned_addr usize = 0;
		match std.mem.align.up(base, align) {
			.Some(v) => aligned_addr = v,
			.None => {
				std.arch.mem.free(raw, total);
				return .Err(.CannotAllocateMemory);
			}
		}
		let prefix = aligned_addr - base;
		if prefix > 0 {
			std.arch.mem.free(raw, prefix);
		}
		let tail_start = aligned_addr + aligned_size;
		let end = base + total;
		if end > tail_start {
			let tail_ptr *u8 = ((raw cast [*]u8) + (tail_start - base)) cast _;
			std.arch.mem.free(tail_ptr, end - tail_start);
		}
		.Ok(((raw cast [*]mut u8) + prefix) cast _)
	}

	/// Shrinks page-backed allocations in place or succeeds if page count is unchanged.
	pub export fn resize(
		_ *mut Self,
		ptr *mut u8,
		old_size usize,
		new_size usize,
		align usize
	) bool {
		if old_size == 0 || new_size == 0 || !std.mem.is_valid_align(align) {
			return false;
		}
		let mut old_aligned usize = 0;
		match std.mem.align.up(old_size, SIZE) {
			.Some(v) => old_aligned = v,
			.None => return false
		}
		let mut new_aligned usize = 0;
		match std.mem.align.up(new_size, SIZE) {
			.Some(v) => new_aligned = v,
			.None => return false
		}
		if new_aligned == old_aligned {
			return true;
		}
		if new_aligned < old_aligned {
			let tail *u8 = ((ptr cast [*]u8) + new_aligned) cast _;
			std.arch.mem.free(tail, old_aligned - new_aligned);
			return true;
		}
		false
	}

	/// Unmaps the pages backing `ptr`.
	pub export fn free(_ *mut Self, ptr *u8, size usize, align usize) {
		if size == 0 || !std.mem.is_valid_align(align) {
			return;
		}
		match std.mem.align.up(size, SIZE) {
			.Some(aligned_size) => std.arch.mem.free(ptr, aligned_size),
			.None => {}
		}
	}
}
