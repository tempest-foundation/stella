mod front.aosoa;
import "std/mem.sl";

/// AoSoA chunk geometry constants (64 lanes per chunk).
pub mod chunk {
	/// Number of lanes per AoSoA chunk (power of 2 for bit-shift indexing).
	pub const let LEN usize = 64;
	/// Shift amount for `chunk_idx = id >> chunk.SHIFT`.
	pub const let SHIFT u32 = 6;
	/// Bitmask for `lane_idx = id & chunk.chunk.LANE_MASK`.
	pub const let LANE_MASK u32 = 63;
}

/// Slab geometry constants for `U32Pool`, `U64Pool`, and `StrPool`.
pub mod slab {
	/// Number of elements per pool slab.
	pub const let LEN usize = 1024;
	/// Bit shift for slab index calculation.
	pub const let SHIFT u32 = 10;
	/// Bitmask for element index within a slab.
	pub const let MASK u32 = 1023;
}

/// Arena configuration constants.
pub mod arena {
	/// Default slab capacity in bytes for `NodeArena`.
	pub const let SLAB_SIZE usize = 1048576;
}

/// Per-`AoSoAContext` bump arena backed by `std.mem.page.Allocator`.
pub struct NodeArena {
	/// Page allocator used for slabs.
	pub page_alloc std.mem.page.Allocator,
	/// Pointer to heap-allocated `ArenaAllocator` (null until first allocation).
	pub inner_ptr ?*mut std.mem.arena.Allocator<std.mem.page.Allocator>
}

impl NodeArena {
	/// Initializes an empty `NodeArena` with lazy slab allocation.
	pub fn init() NodeArena {
		.{
			page_alloc = std.mem.page.Allocator.init(),
			inner_ptr = null
		}
	}

	/// Releases all arena slabs back to the page allocator.
	pub fn deinit(self *mut Self) {
		if self.inner_ptr != null {
			self.inner_ptr.deinit();
			self.inner_ptr = null;
		}
	}

	/// Allocates `size` bytes with `align` alignment from the context arena.
	pub fn alloc(self *mut Self, size usize, align usize) ?*mut u8 {
		let existing ?*mut std.mem.arena.Allocator<std.mem.page.Allocator> = self.inner_ptr;
		let inner *mut std.mem.arena.Allocator<std.mem.page.Allocator> = if existing != null {
			existing
		} else {
			let sz = @of.size(std.mem.arena.Allocator<std.mem.page.Allocator>);
			let al = @of.align(std.mem.arena.Allocator<std.mem.page.Allocator>);
			match self.page_alloc.alloc(sz, al) {
				.Ok(raw) => {
					let new_inner *mut std.mem.arena.Allocator<std.mem.page.Allocator> =
						raw cast *mut std.mem.arena.Allocator<std.mem.page.Allocator>;
					*new_inner = std.mem.arena.Allocator<std.mem.page.Allocator>.init(
						&self.page_alloc,
						arena.SLAB_SIZE
					);
					self.inner_ptr = new_inner;
					new_inner
				}
				.Err(_) => return null
			}
		};
		let n usize = if size == 0 { 1 } else { size };
		let a usize = if align == 0 { 1 } else { align };
		match inner.alloc(n, a) {
			.Ok(p) => p,
			.Err(_) => return null
		}
	}
}

/// Generic 64-lane AoSoA chunk table. Slot 0 is reserved as the null sentinel.
pub struct ChunkTable<ChunkT> {
	/// Array of pointers to 64-lane chunks.
	pub chunks [*]mut *mut ChunkT,
	/// Capacity of `chunks` pointer array.
	pub chunk_cap usize,
	/// Total number of allocated slots (including reserved slot 0).
	pub len u32
}

impl<ChunkT> ChunkTable<ChunkT> {
	/// Creates an empty `ChunkTable` (call `reserve_null` before allocating nodes).
	pub fn init() Self {
		.{
			chunks = ((&g_empty_list_sentinel) mutcast) cast [*]mut *mut ChunkT,
			chunk_cap = 0,
			len = 0
		}
	}

	/// Allocates a new zeroed slot and returns its 32-bit index.
	pub fn alloc_slot(self *mut Self, arena *mut NodeArena) u32 {
		let idx = self.len;
		let cidx = (idx >> chunk.SHIFT) cast usize;
		if cidx >= self.chunk_cap {
			let new_cap usize = if self.chunk_cap == 0 { 8 } else { self.chunk_cap * 2 };
			let raw ?*mut u8 = arena.alloc(new_cap * @of.size(usize), @of.align(usize));
			if raw == null {
				return 0;
			}
			let next_chunks [*]mut *mut ChunkT = raw cast [*]mut *mut ChunkT;
			if cidx > 0 {
				std.mem.copy(
					raw cast [*]mut u8,
					self.chunks cast [*]u8,
					cidx * @of.size(usize)
				);
			}
			self.chunks = next_chunks;
			self.chunk_cap = new_cap;
		}
		if (idx & chunk.LANE_MASK) == 0 {
			let c_raw ?*mut u8 = arena.alloc(@of.size(ChunkT), @of.align(ChunkT));
			if c_raw == null {
				return 0;
			}
			std.mem.set(c_raw cast [*]mut u8, 0, @of.size(ChunkT));
			self.chunks[cidx] = c_raw cast *mut ChunkT;
		}
		self.len += 1;
		idx
	}

	/// Reserves slot 0 as the null sentinel if the table is empty.
	pub fn reserve_null(self *mut Self, arena *mut NodeArena) {
		if self.len == 0 {
			let _ = self.alloc_slot(arena);
		}
	}

	/// Returns a mutable pointer to the chunk containing `idx`.
	pub fn chunk_mut(self *mut Self, idx u32) *mut ChunkT {
		self.chunks[(idx >> chunk.SHIFT) cast usize]
	}

	/// Returns a read-only pointer to the chunk containing `idx`.
	pub fn chunk(self *Self, idx u32) *ChunkT {
		self.chunks[(idx >> chunk.SHIFT) cast usize]
	}
}

/// Chunked 1024-element slab pool for `T` values (slot 0 reserved as null sentinel).
pub struct SlabPool<T> {
	/// Array of 1024-element `T` slabs.
	pub slabs [*]mut [*]mut T,
	/// Number of allocated slabs.
	pub slab_len usize,
	/// Capacity of `slabs` pointer array.
	pub slab_cap usize,
	/// Number of allocated `T` elements (slot 0 reserved).
	pub len u32
}

impl<T> SlabPool<T> {
	/// Initializes an empty `SlabPool`.
	pub fn init() Self {
		.{
			slabs = ((&g_empty_list_sentinel) mutcast) cast [*]mut [*]mut T,
			slab_len = 0,
			slab_cap = 0,
			len = 0
		}
	}

	fn ensure_slab(self *mut Self, arena *mut NodeArena, sidx usize) bool {
		if sidx >= self.slab_cap {
			let new_cap usize = if self.slab_cap == 0 { 8 } else { self.slab_cap * 2 };
			let raw ?*mut u8 = arena.alloc(
				new_cap * @of.size(usize),
				@of.align(usize)
			);
			if raw == null {
				return false;
			}
			let next [*]mut [*]mut T = raw cast [*]mut [*]mut T;
			if self.slab_len > 0 {
				std.mem.copy(
					raw cast [*]mut u8,
					self.slabs cast [*]u8,
					self.slab_len * @of.size(usize)
				);
			}
			self.slabs = next;
			self.slab_cap = new_cap;
		}
		if sidx == self.slab_len {
			let byte_size = slab.LEN * @of.size(T);
			let s_raw ?*mut u8 = arena.alloc(byte_size, @of.align(T));
			if s_raw == null {
				return false;
			}
			std.mem.set(s_raw cast [*]mut u8, 0, byte_size);
			self.slabs[sidx] = s_raw cast [*]mut T;
			self.slab_len += 1;
		}
		true
	}

	/// Reserves slot 0 as the zero-initialized null sentinel.
	pub fn reserve_null(self *mut Self, arena *mut NodeArena) {
		if self.len == 0 && self.ensure_slab(arena, 0) {
			self.len = 1;
		}
	}

	/// Appends `val` and returns its 32-bit index.
	pub fn push(self *mut Self, arena *mut NodeArena, val T) u32 {
		let idx = self.len;
		let sidx = (idx >> slab.SHIFT) cast usize;
		if !self.ensure_slab(arena, sidx) {
			return 0;
		}
		self.slabs[sidx][(idx & slab.MASK) cast usize] = val;
		self.len += 1;
		idx
	}

	/// Allocates `count` contiguous zeroed slots and returns the starting index.
	/// Note: if a span would cross a slab boundary, it starts at the next slab
	/// so spans are always contiguous in memory.
	pub fn alloc_span(self *mut Self, arena *mut NodeArena, count u32) u32 {
		if count == 0 {
			return 0;
		}
		let rem u32 = slab.LEN cast u32 - (self.len & slab.MASK);
		if count <= slab.LEN cast u32 && count > rem {
			self.len += rem;
		}
		let start = self.len;
		for let mut i u32 = 0; i < count; i += 1 {
			let idx = self.len;
			let sidx = (idx >> slab.SHIFT) cast usize;
			if !self.ensure_slab(arena, sidx) {
				return 0;
			}
			self.len += 1;
		}
		start
	}

	/// Copies `items` into contiguous pool storage and returns a `SpanU32`.
	pub fn push_slice(self *mut Self, arena *mut NodeArena, items []T) SpanU32 {
		if items.len == 0 {
			return EMPTY_SPAN;
		}
		let start = self.alloc_span(arena, items.len cast u32);
		for let mut i usize = 0; i < items.len; i += 1 {
			self.set(start + (i cast u32), items[i]);
		}
		.{ start = start, len = items.len cast u32 }
	}

	/// Reads the element at `idx`.
	pub fn get(self *Self, idx u32) T {
		let sidx = (idx >> slab.SHIFT) cast usize;
		self.slabs[sidx][(idx & slab.MASK) cast usize]
	}

	/// Writes `val` at `idx`.
	pub fn set(self *mut Self, idx u32, val T) {
		let sidx = (idx >> slab.SHIFT) cast usize;
		self.slabs[sidx][(idx & slab.MASK) cast usize] = val;
	}
}
