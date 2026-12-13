mod std.mem.heap;
import "./allocator.sl";
import "std/bit.sl";
import "std/err.sl";

/// Default backing chunk size in bytes for `Allocator`.
pub export const let DEFAULT_CHUNK_SIZE usize = 65536;

/// Minimum alignment guaranteed for heap allocations.
pub export const let ALIGN usize = @of.align(u128);

mod flag {
	pub const let FREE usize = 1;
	pub const let LAST usize = 2;
	pub const let MASK usize = ALIGN - 1;
}

mod bin {
	pub const let COUNT usize = 32;
	pub const let SMALL usize = 16;
}

struct Chunk {
	next ?*mut Self,
	size usize,
	align usize
}

/// Compact 2-word block header; free-list links live intrusively in free payloads.
struct Block {
	size_and_flags usize,
	prev ?*mut Self
}

struct FreeNode {
	prev ?*mut Block,
	next ?*mut Block
}

mod layout {
	$opt.inline
	pub fn block_hdr() usize {
		std.mem.align.up(@of.size(Block), ALIGN).unwrap_or(@of.size(Block))
	}

	$opt.inline
	pub fn chunk_hdr() usize {
		std.mem.align.up(@of.size(Chunk), ALIGN).unwrap_or(@of.size(Chunk))
	}

	$opt.inline
	pub fn min_payload() usize {
		std.mem.align.up(@of.size(FreeNode), ALIGN).unwrap_or(@of.size(FreeNode))
	}
}

impl Block {
	$opt.inline
	fn payload_size(self *Self) usize {
		self.size_and_flags & ~flag.MASK
	}

	$opt.inline
	fn is_free(self *Self) bool {
		(self.size_and_flags & flag.FREE) != 0
	}

	$opt.inline
	fn is_last(self *Self) bool {
		(self.size_and_flags & flag.LAST) != 0
	}

	$opt.inline
	fn set_header(self *mut Self, payload usize, free bool, last bool) {
		let mut bits = payload & ~flag.MASK;
		if free {
			bits |= flag.FREE;
		}
		if last {
			bits |= flag.LAST;
		}
		self.size_and_flags = bits;
	}

	$opt.inline
	fn set_free(self *mut Self, free bool) {
		if free {
			self.size_and_flags |= flag.FREE;
		} else {
			self.size_and_flags &= ~flag.FREE;
		}
	}

	$opt.inline
	fn payload_ptr(self *mut Self) [*]mut u8 {
		(self cast [*]mut u8) + layout.block_hdr()
	}

	$opt.inline
	fn free_node(self *mut Self) *mut FreeNode {
		self.payload_ptr() cast _
	}

	$opt.inline
	fn next_phys(self *mut Self) ?*mut Block {
		if self.is_last() {
			return null;
		}
		(self.payload_ptr() + self.payload_size()) cast _
	}
}

$opt.inline
fn class_of(payload_size usize) usize {
	let step = layout.min_payload();
	let small_max = step * bin.SMALL;
	if payload_size <= small_max {
		return (payload_size / step) - 1;
	}
	let q = (payload_size - 1) / small_max;
	let idx = bin.SMALL + ((@of.bits(usize) - 1) - std.bit.leading_zeros(q));
	if idx >= bin.COUNT { bin.COUNT - 1 } else { idx }
}

/// General-purpose coalescing segregated-free-list allocator backed by any `std.mem.Allocator`.
pub struct Allocator<A std.mem.Allocator> {
	backing *mut A,
	chunks ?*mut Chunk,
	free_bins [bin.COUNT]?*mut Block,
	free_mask u32,
	default_chunk_size usize
}

impl<A std.mem.Allocator> Allocator<A> {
	/// Initializes a heap `Allocator` with at least `chunk_size` bytes per backing chunk.
	pub fn init(
		backing *mut A,
		chunk_size usize = DEFAULT_CHUNK_SIZE
	) Allocator<A> {
		let min_chunk = layout.chunk_hdr() + layout.block_hdr() + layout.min_payload();
		let raw_size = if chunk_size > min_chunk { chunk_size } else { min_chunk };
		let eff_size = std.mem.align.up(raw_size, ALIGN).unwrap_or(min_chunk);
		let mut bins [bin.COUNT]?*mut Block;
		for let mut i usize = 0; i < bin.COUNT; i += 1 {
			bins[i] = null;
		}
		.{
			backing = backing,
			chunks = null,
			free_bins = bins,
			free_mask = 0,
			default_chunk_size = eff_size
		}
	}

	/// Releases all backing chunks allocated by this heap back to its backing allocator.
	pub fn deinit(self *mut Self) {
		let mut next = self.chunks;
		for {
			let chunk = next;
			if chunk == null {
				break;
			}
			next = chunk.next;
			self.backing.free(chunk cast _, chunk.size, chunk.align);
		}
		self.chunks = null;
		for let mut i usize = 0; i < bin.COUNT; i += 1 {
			self.free_bins[i] = null;
		}
		self.free_mask = 0;
	}

	fn insert_free(self *mut Self, block *mut Block) {
		block.set_free(true);
		let cls = class_of(block.payload_size());
		let node = block.free_node();
		let head = self.free_bins[cls];
		node.prev = null;
		node.next = head;
		if head != null {
			head.free_node().prev = block;
		}
		self.free_bins[cls] = block;
		self.free_mask |= (1 cast u32) << (cls cast u32);
	}

	fn remove_free(self *mut Self, block *mut Block) {
		let cls = class_of(block.payload_size());
		let node = block.free_node();
		let prev = node.prev;
		let next = node.next;
		if prev != null {
			prev.free_node().next = next;
		} else {
			self.free_bins[cls] = next;
			if next == null {
				self.free_mask &= ~((1 cast u32) << (cls cast u32));
			}
		}
		if next != null {
			next.free_node().prev = prev;
		}
		node.prev = null;
		node.next = null;
	}

	/// Splits excess tail space off an allocated `block`, coalescing with a free successor.
	fn split_tail(self *mut Self, block *mut Block, needed_size usize) {
		let hdr = layout.block_hdr();
		let min_pay = layout.min_payload();
		let cur_size = block.payload_size();
		if needed_size > cur_size || cur_size - needed_size < hdr + min_pay {
			return;
		}
		let was_last = block.is_last();
		let tail *mut Block = (block.payload_ptr() + needed_size) cast _;
		let mut tail_size = cur_size - needed_size - hdr;
		let mut tail_last = was_last;

		block.set_header(needed_size, false, false);
		tail.prev = block;
		tail.set_header(tail_size, true, tail_last);

		if !tail_last {
			let succ = tail.next_phys();
			if succ != null {
				if succ.is_free() {
					self.remove_free(succ);
					tail_size += hdr + succ.payload_size();
					tail_last = succ.is_last();
					tail.set_header(tail_size, true, tail_last);
					let after = tail.next_phys();
					if after != null {
						after.prev = tail;
					}
				} else {
					succ.prev = tail;
				}
			}
		}
		self.insert_free(tail);
	}

	fn try_alloc_block(
		self *mut Self,
		block *mut Block,
		needed_size usize,
		align usize
	) ?*mut u8 {
		let hdr = layout.block_hdr();
		let min_pay = layout.min_payload();
		let payload = block.payload_ptr();
		let payload_addr = payload cast usize;
		let cur_size = block.payload_size();

		if (payload_addr & (align - 1)) == 0 {
			if needed_size > cur_size {
				return null;
			}
			self.remove_free(block);
			block.set_free(false);
			self.split_tail(block, needed_size);
			return payload cast _;
		}

		// Over-aligned request: ensure the front split block holds at least `min_payload`.
		let min_pad = hdr + min_pay;
		if payload_addr > std.mem.MAX_USIZE - min_pad {
			return null;
		}
		let aligned_addr = match std.mem.align.up(payload_addr + min_pad, align) {
			.Some(v) => v,
			.None => return null
		};
		let pad = aligned_addr - payload_addr;
		if pad > cur_size || needed_size > cur_size - pad {
			return null;
		}

		self.remove_free(block);
		let was_last = block.is_last();
		let used *mut Block = ((block cast [*]mut u8) + pad) cast _;
		used.prev = block;
		used.set_header(cur_size - pad, false, was_last);
		if !was_last {
			let succ = used.next_phys();
			if succ != null {
				succ.prev = used;
			}
		}
		block.set_header(pad - hdr, true, false);
		self.insert_free(block);
		self.split_tail(used, needed_size);
		(payload + pad) cast _
	}

	fn grow(
		self *mut Self,
		needed_size usize,
		align usize
	) std.err.Result<*mut Block, std.err.Code> {
		let chdr = layout.chunk_hdr();
		let bhdr = layout.block_hdr();
		let chunk_align = if align > ALIGN { align } else { ALIGN };
		let payload_offset = match std.mem.align.up(chdr + bhdr, chunk_align) {
			.Some(v) => v,
			.None => return .Err(.CannotAllocateMemory)
		};
		if needed_size > std.mem.MAX_USIZE - payload_offset {
			return .Err(.CannotAllocateMemory);
		}
		let min_needed = payload_offset + needed_size;
		let raw_chunk_size = if min_needed > self.default_chunk_size {
			min_needed
		} else {
			self.default_chunk_size
		};
		let chunk_size = match std.mem.align.up(raw_chunk_size, ALIGN) {
			.Some(v) => v,
			.None => return .Err(.CannotAllocateMemory)
		};
		let raw = std.err.try!(self.backing.alloc(chunk_size, chunk_align));
		let chunk *mut Chunk = raw cast _;
		chunk.next = self.chunks;
		chunk.size = chunk_size;
		chunk.align = chunk_align;
		self.chunks = chunk;

		let bytes [*]mut u8 = raw cast _;
		let block *mut Block = (bytes + (payload_offset - bhdr)) cast _;
		let block_payload = (chunk_size - payload_offset) & ~flag.MASK;
		block.prev = null;
		block.set_header(block_payload, true, true);
		self.insert_free(block);
		.Ok(block)
	}
}

impl<A std.mem.Allocator> std.mem.Allocator for Allocator<A> {
	/// Allocates `size` bytes aligned to `align` from the segregated free lists or a new chunk.
	pub fn alloc(
		self *mut Self,
		size usize,
		align usize
	) std.err.Result<*mut u8, std.err.Code> {
		if size == 0 || !std.mem.is_valid_align(align) {
			return .Err(.InvalidArgument);
		}
		let min_pay = layout.min_payload();
		let aligned = match std.mem.align.up(size, ALIGN) {
			.Some(v) => v,
			.None => return .Err(.CannotAllocateMemory)
		};
		let needed_size = if aligned < min_pay { min_pay } else { aligned };
		let start_cls = class_of(needed_size);

		// Bitmask of non-empty bins at or above `start_cls`.
		let mut avail = self.free_mask & (~(0 cast u32) << (start_cls cast u32));
		for avail != 0 {
			let cls = std.bit.trailing_zeros(avail) cast usize;
			avail &= avail - 1;
			let mut cur = self.free_bins[cls];
			for {
				let block = cur;
				if block == null {
					break;
				}
				let next = block.free_node().next;
				let ptr = self.try_alloc_block(block, needed_size, align);
				if ptr != null {
					return .Ok(ptr);
				}
				// For `align <= ALIGN`, every block in a higher class fits on the first try.
				if align <= ALIGN && cls > start_cls {
					break;
				}
				cur = next;
			}
		}

		let block = std.err.try!(self.grow(needed_size, align));
		let ptr = self.try_alloc_block(block, needed_size, align);
		if ptr == null {
			return .Err(.CannotAllocateMemory);
		}
		.Ok(ptr)
	}

	/// Attempts to shrink or grow an allocation in place using adjacent free blocks.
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
		let min_pay = layout.min_payload();
		let aligned = match std.mem.align.up(new_size, ALIGN) {
			.Some(v) => v,
			.None => return false
		};
		let needed_size = if aligned < min_pay { min_pay } else { aligned };
		let hdr = layout.block_hdr();
		let block *mut Block = ((ptr cast [*]mut u8) - hdr) cast _;
		if block.is_free() || old_size > block.payload_size() {
			return false;
		}
		let cur_size = block.payload_size();
		if needed_size <= cur_size {
			self.split_tail(block, needed_size);
			return true;
		}
		let next = block.next_phys();
		if next == null || !next.is_free() {
			return false;
		}
		let combined = cur_size + hdr + next.payload_size();
		if combined < needed_size {
			return false;
		}
		self.remove_free(next);
		let new_last = next.is_last();
		block.set_header(combined, false, new_last);
		if !new_last {
			let after = block.next_phys();
			if after != null {
				after.prev = block;
			}
		}
		self.split_tail(block, needed_size);
		true
	}

	/// Frees `ptr` and coalesces it with adjacent free blocks in the same chunk.
	pub fn free(self *mut Self, ptr *u8, size usize, align usize) {
		if size == 0 || !std.mem.is_valid_align(align) {
			return;
		}
		if ((ptr cast usize) & (align - 1)) != 0 {
			return;
		}
		let hdr = layout.block_hdr();
		let block *mut Block = ((ptr mutcast cast [*]mut u8) - hdr) cast _;
		if block.is_free() {
			return;
		}
		block.set_free(true);

		let next = block.next_phys();
		if next != null && next.is_free() {
			self.remove_free(next);
			let merged = block.payload_size() + hdr + next.payload_size();
			let new_last = next.is_last();
			block.set_header(merged, true, new_last);
			if !new_last {
				let after = block.next_phys();
				if after != null {
					after.prev = block;
				}
			}
		}

		let prev = block.prev;
		if prev != null && prev.is_free() {
			self.remove_free(prev);
			let merged = prev.payload_size() + hdr + block.payload_size();
			let new_last = block.is_last();
			prev.set_header(merged, true, new_last);
			if !new_last {
				let after = prev.next_phys();
				if after != null {
					after.prev = prev;
				}
			}
			self.insert_free(prev);
			return;
		}

		self.insert_free(block);
	}
}
