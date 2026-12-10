mod std.mem.arena;
import "./allocator.sl";
import "std/err.sl";

/// Default slab size in bytes for `Allocator`.
pub export const let DEFAULT_SLAB_SIZE usize = 4096;

struct Slab {
	next ?*mut Self,
	size usize,
	align usize,
	used usize
}

/// Region-based bump allocator backed by any `std.mem.Allocator`, freeing all slabs on `deinit`.
pub struct Allocator<A std.mem.Allocator> {
	backing *mut A,
	head ?*mut Slab,
	default_slab_size usize
}

impl<A std.mem.Allocator> Allocator<A> {
	/// Initializes an arena `Allocator` with at least `slab_size` bytes per slab.
	pub fn init(
		backing *mut A,
		slab_size usize = DEFAULT_SLAB_SIZE
	) Allocator<A> {
		let min_slab = @of.size(Slab);
		let effective_size usize = if slab_size > min_slab { slab_size } else { min_slab };
		.{
			backing = backing,
			head = null,
			default_slab_size = effective_size
		}
	}

	fn free_slabs(self *mut Self, mut slab ?*mut Slab) {
		for {
			let current ?*mut Slab = slab;
			if current == null {
				break;
			}
			slab = current.next;
			self.backing.free(current cast *u8, current.size, current.align);
		}
	}

	/// Releases all slabs except the active slab, resetting it for reuse.
	pub fn reset(self *mut Self) {
		let head ?*mut Slab = self.head;
		if head == null {
			return;
		}
		self.free_slabs(head.next);
		head.next = null;
		head.used = @of.size(Slab);
	}

	/// Releases all memory allocated by this arena back to its backing allocator.
	pub fn deinit(self *mut Self) {
		self.free_slabs(self.head);
		self.head = null;
	}
}

impl<A std.mem.Allocator> std.mem.Allocator for Allocator<A> {
	/// Allocates `size` bytes aligned to `align` from the arena.
	pub fn alloc(
		self *mut Self,
		size usize,
		align usize
	) std.err.Result<*mut u8, std.err.Code> {
		if size == 0 || !std.mem.is_valid_align(align) {
			return .Err(.InvalidArgument);
		}
		let max_size = (0 cast usize) -% 1;
		let head ?*mut Slab = self.head;
		if head != null {
			let base = head cast usize;
			if head.used <= head.size && head.used <= max_size - base {
				let current = base + head.used;
				match std.mem.align.up(current, align) {
					.Some(aligned) => {
						let padding = aligned - current;
						let avail = head.size - head.used;
						if padding <= avail && size <= avail - padding {
							head.used += padding + size;
							let bytes [*]mut u8 = head cast [*]mut u8;
							return .Ok(&bytes[aligned - base]);
						}
					}
					.None => {}
				}
			}
		}
		let header_size = @of.size(Slab);
		let header_align = @of.align(Slab);
		let slab_align usize = if align > header_align { align } else { header_align };
		let mut data_offset usize = 0;
		match std.mem.align.up(header_size, align) {
			.Some(v) => { data_offset = v; }
			.None => return .Err(.CannotAllocateMemory)
		}
		if size > max_size - data_offset {
			return .Err(.CannotAllocateMemory);
		}
		let min_needed = data_offset + size;
		let base_slab usize = if self.default_slab_size > header_size {
			self.default_slab_size
		} else {
			DEFAULT_SLAB_SIZE
		};
		let slab_size usize = if min_needed > base_slab { min_needed } else { base_slab };
		let raw = std.err.try!(self.backing.alloc(slab_size, slab_align));
		let slab *mut Slab = raw cast _;
		slab.next = self.head;
		slab.size = slab_size;
		slab.align = slab_align;
		slab.used = min_needed;
		self.head = slab;
		let bytes [*]mut u8 = raw cast [*]mut u8;
		.Ok(&bytes[data_offset])
	}

	/// Resizes an allocation in place if it was the most recent allocation in the active slab.
	pub fn resize(
		self *mut Self,
		ptr *mut u8,
		old_size usize,
		new_size usize,
		align usize
	) bool {
		if old_size == 0 || new_size == 0 || !std.mem.is_valid_align(align) {
			return false;
		}
		let head ?*mut Slab = self.head;
		if head == null {
			return false;
		}
		let base = head cast usize;
		let addr usize = ptr cast _;
		let header_size = @of.size(Slab);
		if addr < base + header_size {
			return false;
		}
		let rel = addr - base;
		if rel > head.used || old_size > head.used - rel {
			return false;
		}
		if rel + old_size == head.used {
			if new_size <= old_size {
				head.used -= old_size - new_size;
				return true;
			}
			let extra = new_size - old_size;
			if extra > head.size - head.used {
				return false;
			}
			head.used += extra;
			return true;
		}
		new_size <= old_size
	}

	/// Reclaims `ptr` if it was the most recent allocation in the active slab.
	pub fn free(self *mut Self, ptr *u8, size usize, align usize) {
		let head ?*mut Slab = self.head;
		if size == 0 || !std.mem.is_valid_align(align) || head == null {
			return;
		}
		let base = head cast usize;
		let addr usize = ptr cast _;
		let header_size = @of.size(Slab);
		if addr < base + header_size {
			return;
		}
		let rel = addr - base;
		if rel <= head.used
			&& size <= head.used - rel
			&& rel + size == head.used {
			head.used -= size;
		}
	}
}
