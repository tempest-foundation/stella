mod std.mem.heap;
import "./allocator.sl";
import "std/err.sl";

/// Default backing chunk size in bytes for `Allocator`.
pub export const let DEFAULT_CHUNK_SIZE usize = 65536;

/// Minimum alignment guaranteed for heap allocations.
pub export const let ALIGN usize = @of.align(u128);

struct Chunk {
	next ?*mut Self,
	size usize,
	align usize
}

struct Block {
	payload_size usize,
	is_free bool,
	prev ?*mut Self,
	next ?*mut Self,
	prev_free ?*mut Self,
	next_free ?*mut Self
}

mod header_size {
	pub fn block() usize {
		std.err.option.unwrap_or(
			std.mem.align.up(@of.size(Block), ALIGN),
			@of.size(Block)
		)
	}

	pub fn chunk() usize {
		std.err.option.unwrap_or(
			std.mem.align.up(@of.size(Chunk), ALIGN),
			@of.size(Chunk)
		)
	}
}

/// General-purpose coalescing free-list allocator backed by any `std.mem.Allocator`.
pub struct Allocator<A std.mem.Allocator> {
	backing *mut A,
	chunks ?*mut Chunk,
	free_head ?*mut Block,
	default_chunk_size usize
}

impl<A std.mem.Allocator> Allocator<A> {
	/// Initializes a heap `Allocator` with at least `chunk_size` bytes per backing chunk.
	pub fn init(
		backing *mut A,
		chunk_size usize = DEFAULT_CHUNK_SIZE
	) Allocator<A> {
		let min_chunk = header_size.chunk() + header_size.block() + ALIGN;
		let eff_size usize = if chunk_size > min_chunk { chunk_size } else { min_chunk };
		.{
			backing = backing,
			chunks = null,
			free_head = null,
			default_chunk_size = eff_size
		}
	}

	/// Releases all backing chunks allocated by this heap back to its backing allocator.
	pub fn deinit(self *mut Self) {
		let mut next ?*mut Chunk = self.chunks;
		for {
			let chunk ?*mut Chunk = next;
			if chunk == null {
				break;
			}
			next = chunk.next;
			self.backing.free(chunk cast *u8, chunk.size, chunk.align);
		}
		self.chunks = null;
		self.free_head = null;
	}

	fn insert_free(self *mut Self, block *mut Block) {
		block.is_free = true;
		block.prev_free = null;
		let head ?*mut Block = self.free_head;
		block.next_free = head;
		if head != null {
			head.prev_free = block;
		}
		self.free_head = block;
	}

	fn remove_free(self *mut Self, block *mut Block) {
		let prev ?*mut Block = block.prev_free;
		let next ?*mut Block = block.next_free;
		if prev != null {
			prev.next_free = next;
		} else {
			self.free_head = next;
		}
		if next != null {
			next.prev_free = prev;
		}
		block.prev_free = null;
		block.next_free = null;
	}

	fn split_tail(self *mut Self, block *mut Block, needed_size usize) ?*mut Block {
		let hdr = header_size.block();
		if needed_size > block.payload_size
			|| block.payload_size - needed_size < hdr + ALIGN {
			return null;
		}
		let bytes [*]mut u8 = block cast [*]mut u8;
		let tail *mut Block = (bytes + hdr + needed_size) cast *mut Block;
		tail.payload_size = block.payload_size - needed_size - hdr;
		tail.is_free = true;
		tail.prev = block;
		tail.next = block.next;
		tail.prev_free = null;
		tail.next_free = null;
		let next ?*mut Block = block.next;
		if next != null {
			next.prev = tail;
		}
		block.next = tail;
		block.payload_size = needed_size;
		self.insert_free(tail);
		tail
	}

	fn merge_free_successor(self *mut Self, block *mut Block) {
		let next ?*mut Block = block.next;
		if next == null || !next.is_free {
			return;
		}
		self.remove_free(next);
		block.payload_size += header_size.block() + next.payload_size;
		let successor ?*mut Block = next.next;
		block.next = successor;
		if successor != null {
			successor.prev = block;
		}
	}

	fn try_alloc_block(
		self *mut Self,
		block *mut Block,
		needed_size usize,
		align usize
	) ?*mut u8 {
		let hdr = header_size.block();
		let bytes [*]mut u8 = block cast [*]mut u8;
		let payload [*]mut u8 = bytes + hdr;
		let payload_addr = payload cast usize;
		let mut aligned_addr = payload_addr;
		if (payload_addr & (align - 1)) != 0 {
			match std.mem.align.up(payload_addr + hdr, align) {
				.Some(v) => aligned_addr = v,
				.None => return null
			}
		}
		let pad = aligned_addr - payload_addr;
		if pad > block.payload_size || needed_size > block.payload_size - pad {
			return null;
		}
		self.remove_free(block);
		block.is_free = false;
		if pad == 0 {
			let _ = self.split_tail(block, needed_size);
			return payload cast *mut u8;
		}
		let used_block *mut Block = (bytes + pad) cast *mut Block;
		used_block.payload_size = block.payload_size - pad;
		used_block.is_free = false;
		used_block.prev = block;
		used_block.next = block.next;
		used_block.prev_free = null;
		used_block.next_free = null;
		let next ?*mut Block = block.next;
		if next != null {
			next.prev = used_block;
		}
		block.next = used_block;
		block.payload_size = pad - hdr;
		self.insert_free(block);
		let _ = self.split_tail(used_block, needed_size);
		(payload + pad) cast *mut u8
	}

	fn grow(
		self *mut Self,
		needed_size usize,
		align usize
	) std.err.Result<*mut Block, std.err.Code> {
		let max_size = (0 cast usize) -% 1;
		let chdr = header_size.chunk();
		let bhdr = header_size.block();
		let chunk_align usize = if align > ALIGN { align } else { ALIGN };
		let mut payload_offset usize = 0;
		match std.mem.align.up(chdr + bhdr, chunk_align) {
			.Some(v) => payload_offset = v,
			.None => return .Err(.CannotAllocateMemory)
		}
		if needed_size > max_size - payload_offset {
			return .Err(.CannotAllocateMemory);
		}
		let min_needed = payload_offset + needed_size;
		let chunk_size usize = if min_needed > self.default_chunk_size {
			min_needed
		} else {
			self.default_chunk_size
		};
		let raw = std.err.try!(self.backing.alloc(chunk_size, chunk_align));
		let chunk *mut Chunk = raw cast _;
		chunk.next = self.chunks;
		chunk.size = chunk_size;
		chunk.align = chunk_align;
		self.chunks = chunk;
		let bytes [*]mut u8 = raw cast [*]mut u8;
		let block *mut Block = (bytes + (payload_offset - bhdr)) cast *mut Block;
		block.payload_size = chunk_size - payload_offset;
		block.is_free = true;
		block.prev = null;
		block.next = null;
		block.prev_free = null;
		block.next_free = null;
		self.insert_free(block);
		.Ok(block)
	}
}

impl<A std.mem.Allocator> std.mem.Allocator for Allocator<A> {
	/// Allocates `size` bytes aligned to `align` from the free list or a new backing chunk.
	pub fn alloc(
		self *mut Self,
		size usize,
		align usize
	) std.err.Result<*mut u8, std.err.Code> {
		if size == 0 || !std.mem.is_valid_align(align) {
			return .Err(.InvalidArgument);
		}
		let mut needed_size usize = 0;
		match std.mem.align.up(size, ALIGN) {
			.Some(v) => needed_size = v,
			.None => return .Err(.CannotAllocateMemory)
		}
		let mut next ?*mut Block = self.free_head;
		for {
			let block ?*mut Block = next;
			if block == null {
				break;
			}
			let ptr ?*mut u8 = self.try_alloc_block(block, needed_size, align);
			if ptr != null {
				return .Ok(ptr);
			}
			next = block.next_free;
		}
		let block = std.err.try!(self.grow(needed_size, align));
		let ptr ?*mut u8 = self.try_alloc_block(block, needed_size, align);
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
		let mut needed_size usize = 0;
		match std.mem.align.up(new_size, ALIGN) {
			.Some(v) => needed_size = v,
			.None => return false
		}
		let hdr = header_size.block();
		let block *mut Block = ((ptr cast [*]mut u8) - hdr) cast *mut Block;
		if needed_size <= block.payload_size {
			let tail ?*mut Block = self.split_tail(block, needed_size);
			if tail != null {
				self.merge_free_successor(tail);
			}
			return true;
		}
		let next ?*mut Block = block.next;
		if next == null || !next.is_free {
			return false;
		}
		let combined = block.payload_size + hdr + next.payload_size;
		if combined < needed_size {
			return false;
		}
		self.merge_free_successor(block);
		let _ = self.split_tail(block, needed_size);
		true
	}

	/// Frees `ptr` and coalesces it with adjacent free blocks in the same chunk.
	pub fn free(self *mut Self, ptr *u8, size usize, align usize) {
		if size == 0 || !std.mem.is_valid_align(align) {
			return;
		}
		let hdr = header_size.block();
		let block *mut Block = ((ptr mutcast cast [*]mut u8) - hdr) cast *mut Block;
		if block.is_free {
			return;
		}
		self.merge_free_successor(block);
		let prev ?*mut Block = block.prev;
		if prev != null && prev.is_free {
			prev.payload_size += hdr + block.payload_size;
			let next ?*mut Block = block.next;
			prev.next = next;
			if next != null {
				next.prev = prev;
			}
			return;
		}
		self.insert_free(block);
	}
}
