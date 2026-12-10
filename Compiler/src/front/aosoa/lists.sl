mod front.aosoa;
import "front/log.sl";
import "front/token.sl";
import "std/io.sl";
import "std/mem.sl";

pub let g_empty_list_sentinel u128 = 0;

/// Grows an arena-backed element buffer with overflow checking.
pub fn grow_arena_buf(
	arena *mut NodeArena,
	old_data [*]u8,
	old_len usize,
	old_cap usize,
	elem_size usize
) ?[*]mut u8 {
	if elem_size == 0 {
		return null;
	}
	let max_elems = std.mem.MAX_USIZE / elem_size;
	if old_cap >= max_elems {
		return null;
	}
	let new_cap usize = if old_cap == 0 {
		4
	} else if old_cap > max_elems / 2 {
		max_elems
	} else {
		old_cap * 2
	};
	let raw ?[*]mut u8 = arena_mem.try_alloc(arena, new_cap * elem_size) cast ?[*]mut u8;
	if raw == null {
		return null;
	}
	if old_len > 0 {
		std.mem.copy(raw, old_data, old_len * elem_size);
	}
	raw
}

/// `PtrList` container.
pub struct PtrList<T> {
	/// Stores the `data` field (data).
	pub data [*]mut *mut T,
	/// Stores the `len` field (len).
	pub len usize,
	/// Stores the `cap` field (cap).
	pub cap usize
}

impl<T> PtrList<T> {
	/// Returns an empty `PtrList`.
	pub fn empty() PtrList<T> {
		.{
			data = ((&g_empty_list_sentinel) mutcast) cast [*]mut *mut T,
			len = 0,
			cap = 0
		}
	}

	/// Executes `init` (init).
	pub fn init(self *mut Self) {
		self.data = ((&g_empty_list_sentinel) mutcast) cast [*]mut *mut T;
		self.len = 0;
		self.cap = 0;
	}

	/// Executes `push` (push).
	pub fn push(self *mut Self, arena *mut NodeArena, item *mut T) bool {
		if self.len == self.cap {
			let elem_size = @of.size(usize);
			let max_elems = std.mem.MAX_USIZE / elem_size;
			let raw ?[*]mut u8 = grow_arena_buf(
				arena,
				self.data cast [*]u8,
				self.len,
				self.cap,
				elem_size
			);
			if raw == null {
				return false;
			}
			self.data = raw cast [*]mut *mut T;
			self.cap = if self.cap == 0 {
				4
			} else if self.cap > max_elems / 2 {
				max_elems
			} else {
				self.cap * 2
			};
		}
		self.data[self.len] = item;
		self.len += 1;
		true
	}

	/// Executes `free_array` (free array).
	pub fn free_array(self *mut Self) {
		self.data = ((&g_empty_list_sentinel) mutcast) cast [*]mut *mut T;
		self.len = 0;
		self.cap = 0;
	}
}

// Contiguous value list for small value structs.

/// Represents the `ValList` data structure.
pub struct ValList<T> {
	/// Stores the `data` field (data).
	pub data [*]mut T,
	/// Stores the `len` field (len).
	pub len usize,
	/// Stores the `cap` field (cap).
	pub cap usize
}

impl<T> ValList<T> {
	/// Returns an empty `ValList`.
	pub fn empty() ValList<T> {
		.{
			data = ((&g_empty_list_sentinel) mutcast) cast [*]mut T,
			len = 0,
			cap = 0
		}
	}

	/// Executes `init` (init).
	pub fn init(self *mut Self) {
		self.data = ((&g_empty_list_sentinel) mutcast) cast [*]mut T;
		self.len = 0;
		self.cap = 0;
	}

	/// Executes `push` (push).
	pub fn push(self *mut Self, arena *mut NodeArena, item T) bool {
		if self.len == self.cap {
			let elem_size = @of.size(T);
			if elem_size > 0 {
				let max_elems = std.mem.MAX_USIZE / elem_size;
				let raw ?[*]mut u8 = grow_arena_buf(
					arena,
					self.data cast [*]u8,
					self.len,
					self.cap,
					elem_size
				);
				if raw == null {
					return false;
				}
				self.data = raw cast [*]mut T;
				self.cap = if self.cap == 0 {
					4
				} else if self.cap > max_elems / 2 {
					max_elems
				} else {
					self.cap * 2
				};
			} else {
				self.cap = std.mem.MAX_USIZE;
			}
		}
		if @of.size(T) > 0 {
			self.data[self.len] = item;
		}
		self.len += 1;
		true
	}

	/// Executes `free_array` (free array).
	pub fn free_array(self *mut Self) {
		self.data = ((&g_empty_list_sentinel) mutcast) cast [*]mut T;
		self.len = 0;
		self.cap = 0;
	}
}
