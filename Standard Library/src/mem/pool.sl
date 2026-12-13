mod std.mem.pool;
import "./allocator.sl";
import "std/err.sl";

struct Node {
	next ?*mut Self
}

struct Chunk {
	next ?*mut Self,
	size usize,
	align usize,
	data_offset usize
}

/// Fixed-size block pool allocator with O(1) allocation and deallocation.
pub struct Allocator<A std.mem.Allocator> {
	backing *mut A,
	chunks ?*mut Chunk,
	free_list ?*mut Node,
	block_size usize,
	block_align usize,
	blocks_per_chunk usize
}

impl<A std.mem.Allocator> Allocator<A> {
	/// Initializes a pool `Allocator` for blocks of `block_size` bytes and `block_align` alignment.
	pub fn init(
		backing *mut A,
		block_size usize,
		block_align usize,
		blocks_per_chunk usize
	) std.err.Result<Self, std.err.Code> {
		if !std.mem.is_valid_align(block_align) || blocks_per_chunk == 0 {
			return .Err(.InvalidArgument);
		}
		let min_size = @of.size(Node);
		let min_align = @of.align(Node);
		let eff_align = if block_align > min_align { block_align } else { min_align };
		let raw_size = if block_size > min_size { block_size } else { min_size };
		let eff_size = match std.mem.align.up(raw_size, eff_align) {
			.Some(v) => v,
			.None => return .Err(.CannotAllocateMemory)
		};
		.Ok(.{
			backing = backing,
			chunks = null,
			free_list = null,
			block_size = eff_size,
			block_align = eff_align,
			blocks_per_chunk = blocks_per_chunk
		})
	}

	/// Releases all chunks allocated by this pool back to the backing allocator.
	pub fn deinit(self *mut Self) {
		let mut curr = self.chunks;
		for {
			let c = curr;
			if c == null {
				break;
			}
			let next = c.next;
			self.backing.free(c cast _, c.size, c.align);
			curr = next;
		}
		self.chunks = null;
		self.free_list = null;
	}

	/// Returns all allocated slots across all chunks to the free list without releasing chunks.
	pub fn reset(self *mut Self) {
		self.free_list = null;
		let mut curr = self.chunks;
		for {
			let c = curr;
			if c == null {
				break;
			}
			self.push_chunk_slots(c);
			curr = c.next;
		}
	}

	/// Returns `true` if `ptr` points to the exact start of a slot owned by this pool.
	pub fn owns(self *Self, ptr *u8) bool {
		let addr usize = ptr cast _;
		let mut curr = self.chunks;
		for {
			let c = curr;
			if c == null {
				break;
			}
			let data_start = (c cast usize) + c.data_offset;
			let data_len = c.size - c.data_offset;
			if addr >= data_start && addr - data_start < data_len {
				return ((addr - data_start) % self.block_size) == 0;
			}
			curr = c.next;
		}
		false
	}

	/// Returns the effective size in bytes of each pooled block.
	$opt.inline
	pub fn slot_size(self *Self) usize {
		self.block_size
	}

	fn push_chunk_slots(self *mut Self, chunk *mut Chunk) {
		let base = (chunk cast [*]mut u8) + chunk.data_offset;
		let mut i = self.blocks_per_chunk;
		for i > 0 {
			i -= 1;
			let node *mut Node = (base + i * self.block_size) cast _;
			node.next = self.free_list;
			self.free_list = node;
		}
	}

	fn grow(self *mut Self) std.err.Code {
		let data_offset = match std.mem.align.up(@of.size(Chunk), self.block_align) {
			.Some(v) => v,
			.None => return .CannotAllocateMemory
		};
		if self.blocks_per_chunk > std.mem.MAX_USIZE / self.block_size {
			return .CannotAllocateMemory;
		}
		let blocks_bytes = self.block_size * self.blocks_per_chunk;
		if blocks_bytes > std.mem.MAX_USIZE - data_offset {
			return .CannotAllocateMemory;
		}
		let chunk_size = data_offset + blocks_bytes;
		let header_align = @of.align(Chunk);
		let chunk_align = if self.block_align > header_align {
			self.block_align
		} else {
			header_align
		};
		let raw = match self.backing.alloc(chunk_size, chunk_align) {
			.Ok(p) => p,
			.Err(e) => return e
		};
		let chunk *mut Chunk = raw cast _;
		chunk.next = self.chunks;
		chunk.size = chunk_size;
		chunk.align = chunk_align;
		chunk.data_offset = data_offset;
		self.chunks = chunk;
		self.push_chunk_slots(chunk);
		.Success
	}
}

impl<A std.mem.Allocator> std.mem.Allocator for Allocator<A> {
	/// Allocates one fixed-size block if `size` and `align` fit the pool configuration.
	pub fn alloc(
		self *mut Self,
		size usize,
		align usize
	) std.err.Result<*mut u8, std.err.Code> {
		if size == 0 || !std.mem.is_valid_align(align) {
			return .Err(.InvalidArgument);
		}
		if size > self.block_size || align > self.block_align {
			return .Err(.InvalidArgument);
		}
		if self.free_list == null {
			let err = self.grow();
			if err != .Success {
				return .Err(err);
			}
		}
		let node = self.free_list;
		if node == null {
			return .Err(.CannotAllocateMemory);
		}
		self.free_list = node.next;
		.Ok(node cast _)
	}

	/// Succeeds in place when `ptr` is owned and `new_size`/`align` fit the pool block limits.
	pub fn resize(
		self *mut Self,
		ptr *mut u8,
		old_size usize,
		new_size usize,
		align usize
	) bool {
		if old_size == 0
			|| new_size == 0
			|| !std.mem.is_valid_align(align)
			|| old_size > self.block_size
			|| new_size > self.block_size
			|| align > self.block_align {
			return false;
		}
		self.owns(ptr cast _)
	}

	/// Returns an owned block back to the pool free list.
	pub fn free(self *mut Self, ptr *u8, size usize, align usize) {
		if size == 0
			|| !std.mem.is_valid_align(align)
			|| size > self.block_size
			|| align > self.block_align
			|| !self.owns(ptr) {
			return;
		}
		let node *mut Node = (ptr mutcast) cast _;
		node.next = self.free_list;
		self.free_list = node;
	}
}
