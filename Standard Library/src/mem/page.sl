mod std.mem.page;
import "./allocator.sl";
import "std/err.sl";
import "std/os/mem.sl";
import "std/start.sl";

/// Returns the OS virtual memory page size in bytes (`AT_PAGESZ`, defaulting to 4096).
$opt.inline
pub export fn size() usize {
	std.start.page_size()
}

/// Stateless allocator backed directly by OS virtual memory pages.
pub struct Allocator;

impl Allocator {
	/// Returns a new page `Allocator` instance.
	$opt.inline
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
		let page_sz = std.start.page_size();
		let aligned_size = match std.mem.align.up(size, page_sz) {
			.Some(v) => v,
			.None => return .Err(.CannotAllocateMemory)
		};
		if align <= page_sz {
			let raw ?*mut u8 = std.os.mem.alloc(aligned_size);
			if raw == null {
				return .Err(.CannotAllocateMemory);
			}
			return .Ok(raw);
		}
		// OS mappings are already page-aligned, so at most `align - page_sz` slack is needed.
		let extra = align - page_sz;
		if aligned_size > std.mem.MAX_USIZE - extra {
			return .Err(.CannotAllocateMemory);
		}
		let total = aligned_size + extra;
		let raw ?*mut u8 = std.os.mem.alloc(total);
		if raw == null {
			return .Err(.CannotAllocateMemory);
		}
		let base usize = raw cast _;
		let aligned_addr = match std.mem.align.up(base, align) {
			.Some(v) => v,
			.None => {
				std.os.mem.free(raw, total);
				return .Err(.CannotAllocateMemory);
			}
		};
		let prefix = aligned_addr - base;
		if prefix > 0 {
			std.os.mem.free(raw, prefix);
		}
		let tail_start = aligned_addr + aligned_size;
		let end = base + total;
		if end > tail_start {
			let tail_ptr *u8 = ((raw cast [*]u8) + (tail_start - base)) cast _;
			std.os.mem.free(tail_ptr, end - tail_start);
		}
		.Ok(((raw cast [*]mut u8) + prefix) cast _)
	}

	/// Allocates zero-initialized OS pages without redundant zeroing.
	pub export fn alloc_zeroed(
		self *mut Self,
		size usize,
		align usize
	) std.err.Result<*mut u8, std.err.Code> {
		self.alloc(size, align)
	}

	/// Resizes page-backed allocations in place (no-op within page, `munmap` on shrink,
	/// in-place `mremap` on growth).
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
		let page_sz = std.start.page_size();
		let old_aligned = match std.mem.align.up(old_size, page_sz) {
			.Some(v) => v,
			.None => return false
		};
		let new_aligned = match std.mem.align.up(new_size, page_sz) {
			.Some(v) => v,
			.None => return false
		};
		if new_aligned == old_aligned {
			return true;
		}
		if new_aligned < old_aligned {
			let tail *u8 = ((ptr cast [*]u8) + new_aligned) cast _;
			std.os.mem.free(tail, old_aligned - new_aligned);
			return true;
		}
		match std.os.mem.mremap(ptr, old_aligned, new_aligned, 0) {
			.Ok(p) => (p cast usize) == (ptr cast usize),
			.Err(_) => false
		}
	}

	/// Unmaps the pages backing `ptr`.
	pub export fn free(_ *mut Self, ptr *u8, size usize, align usize) {
		if size == 0 || !std.mem.is_valid_align(align) {
			return;
		}
		match std.mem.align.up(size, std.start.page_size()) {
			.Some(aligned_size) => std.os.mem.free(ptr, aligned_size),
			.None => {}
		}
	}
}
