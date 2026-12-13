mod std.mem.arena;
import "./allocator.sl";
import "std/err.sl";

/// Default slab size in bytes for `Allocator`.
pub export const let DEFAULT_SLAB_SIZE usize = 4096;

struct Slab {
	next ?*mut Self,
	size usize,
	align usize,
	used usize,
	last_used usize
}

/// Saved position within an arena `Allocator` for scoped `rewind`.
pub struct Mark {
	slab ?*mut Slab,
	slab_next ?*mut Slab,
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
		let effective_size = if slab_size > min_slab { slab_size } else { min_slab };
		.{
			backing = backing,
			head = null,
			default_slab_size = effective_size
		}
	}

	fn free_slabs_until(self *mut Self, mut slab ?*mut Slab, stop ?*mut Slab) {
		for {
			let current = slab;
			if current == stop || current == null {
				break;
			}
			slab = current.next;
			self.backing.free(current cast _, current.size, current.align);
		}
	}

	/// Captures the current arena position for a later `rewind`.
	pub fn mark(self *Self) Mark {
		let head = self.head;
		if head == null {
			return .{ slab = null, slab_next = null, used = 0 };
		}
		.{
			slab = head,
			slab_next = head.next,
			used = head.used
		}
	}

	/// Rewinds the arena to a previously captured `Mark`, releasing newer slabs.
	pub fn rewind(self *mut Self, m Mark) {
		let target = m.slab;
		if target == null {
			self.free_slabs_until(self.head, null);
			self.head = null;
			return;
		}
		// Verify `target` is still live in the slab chain before freeing anything.
		let mut probe = self.head;
		let mut found = false;
		for {
			let cur = probe;
			if cur == null {
				break;
			}
			if cur == target {
				found = true;
				break;
			}
			probe = cur.next;
		}
		if !found {
			return;
		}
		self.free_slabs_until(self.head, target);
		self.head = target;
		// Release any oversized slabs linked behind `target` after `mark`.
		self.free_slabs_until(target.next, m.slab_next);
		target.next = m.slab_next;
		let min_used = @of.size(Slab);
		let clamped = if m.used < min_used {
			min_used
		} else if m.used > target.size {
			target.size
		} else {
			m.used
		};
		target.used = clamped;
		target.last_used = clamped;
	}

	/// Releases all slabs except the active slab, resetting it for reuse.
	pub fn reset(self *mut Self) {
		let head = self.head;
		if head == null {
			return;
		}
		self.free_slabs_until(head.next, null);
		head.next = null;
		head.used = @of.size(Slab);
		head.last_used = @of.size(Slab);
	}

	/// Releases all memory allocated by this arena back to its backing allocator.
	pub fn deinit(self *mut Self) {
		self.free_slabs_until(self.head, null);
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
		let head = self.head;
		if head != null {
			let base = head cast usize;
			if head.used <= head.size && head.used <= std.mem.MAX_USIZE - base {
				let current = base + head.used;
				match std.mem.align.up(current, align) {
					.Some(aligned) => {
						let padding = aligned - current;
						let avail = head.size - head.used;
						if padding <= avail && size <= avail - padding {
							head.last_used = head.used;
							head.used += padding + size;
							let bytes [*]mut u8 = head cast _;
							return .Ok(&bytes[aligned - base]);
						}
					}
					.None => {}
				}
			}
		}
		let header_size = @of.size(Slab);
		let header_align = @of.align(Slab);
		let slab_align = if align > header_align { align } else { header_align };
		let data_offset = match std.mem.align.up(header_size, align) {
			.Some(v) => v,
			.None => return .Err(.CannotAllocateMemory)
		};
		if size > std.mem.MAX_USIZE - data_offset {
			return .Err(.CannotAllocateMemory);
		}
		let min_needed = data_offset + size;
		let base_slab = if self.default_slab_size > header_size {
			self.default_slab_size
		} else {
			DEFAULT_SLAB_SIZE
		};
		let slab_size = if min_needed > base_slab { min_needed } else { base_slab };
		let raw = std.err.try!(self.backing.alloc(slab_size, slab_align));
		let slab *mut Slab = raw cast _;
		slab.size = slab_size;
		slab.align = slab_align;
		slab.used = min_needed;
		slab.last_used = header_size;
		// Avoid stranding remaining free space in `head` when allocating a dedicated large slab.
		if head != null && slab_size - min_needed < head.size - head.used {
			slab.next = head.next;
			head.next = slab;
		} else {
			slab.next = head;
			self.head = slab;
		}
		let bytes [*]mut u8 = raw cast _;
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
		if ((ptr cast usize) & (align - 1)) != 0 {
			return false;
		}
		let head = self.head;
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

	/// Reclaims `ptr` (including its alignment padding) if it was the most recent allocation.
	pub fn free(self *mut Self, ptr *u8, size usize, align usize) {
		let head = self.head;
		if size == 0 || !std.mem.is_valid_align(align) || head == null {
			return;
		}
		if ((ptr cast usize) & (align - 1)) != 0 {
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
			let next_used = if head.last_used <= rel { head.last_used } else { rel };
			head.used = next_used;
			head.last_used = next_used;
		}
	}
}
