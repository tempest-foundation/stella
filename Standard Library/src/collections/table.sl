mod std.collections.table;
import "std/err.sl";
import "std/mem.sl";

/// Trait for types that can be hashed and compared for equality in hash tables.
pub trait Key {
	/// Computes a 64-bit hash of `self`.
	fn hash(self *Self) u64;

	/// Returns `true` if `self` equals `other`.
	fn eq(self *Self, other *Self) bool;
}

mod ctrl {
	pub const let EMPTY u8 = 0;

	pub const let DELETED u8 = 1;
}

const let INITIAL_CAP usize = 16;

fn tag_for(h u64) u8 {
	(0x80 | (h & 0x7F)) cast u8
}

/// Open-addressing hash table backing `std.collections.Map` and `std.collections.Set`.
pub struct Table<K Key, V, A Allocator> {
	allocator *mut A,
	ctrl ?[*]mut u8,
	keys ?[*]mut K,
	vals ?[*]mut V,
	len usize,
	used usize,
	cap usize
}

impl<K Key, V, A Allocator> Table<K, V, A> {
	/// Initializes an empty `Table` without allocating memory.
	pub fn init(allocator *mut A) Table<K, V, A> {
		.{
			allocator = allocator,
			ctrl = null,
			keys = null,
			vals = null,
			len = 0,
			used = 0,
			cap = 0
		}
	}

	/// Releases all backing buffers and resets the table to empty.
	pub fn deinit(self *mut Self) {
		if self.cap > 0 {
			let c ?[*]mut u8 = self.ctrl;
			if c != null {
				self.allocator.free(c cast _, self.cap, 1);
			}
			let k ?[*]mut K = self.keys;
			let k_size = @of.size(K);
			if k != null && k_size > 0 {
				self.allocator.free(k cast _, self.cap * k_size, @of.align(K));
			}
			let v ?[*]mut V = self.vals;
			let v_size = @of.size(V);
			if v != null && v_size > 0 {
				self.allocator.free(v cast _, self.cap * v_size, @of.align(V));
			}
		}
		self.ctrl = null;
		self.keys = null;
		self.vals = null;
		self.len = 0;
		self.used = 0;
		self.cap = 0;
	}

	/// Returns the number of stored entries.
	pub fn len(self *Self) usize {
		self.len
	}

	/// Returns `true` if no entries are stored.
	pub fn is_empty(self *Self) bool {
		self.len == 0
	}

	/// Removes all entries without releasing allocated capacity.
	pub fn clear(self *mut Self) {
		let c ?[*]mut u8 = self.ctrl;
		if self.cap > 0 && c != null {
			for let mut i usize = 0; i < self.cap; i += 1 {
				c[i] = ctrl.EMPTY;
			}
		}
		self.len = 0;
		self.used = 0;
	}

	fn rehash(self *mut Self, new_cap usize) std.err.Code {
		let c_raw = match self.allocator.alloc(new_cap, 1) {
			.Ok(p) => p,
			.Err(e) => return e
		};
		let new_ctrl = c_raw cast [*]mut u8;
		for let mut i usize = 0; i < new_cap; i += 1 {
			new_ctrl[i] = ctrl.EMPTY;
		}

		let k_size = @of.size(K);
		let mut new_keys ?[*]mut K = null;
		if k_size > 0 {
			if new_cap > (std.mem.MAX_USIZE / k_size) {
				self.allocator.free(new_ctrl cast _, new_cap, 1);
				return .CannotAllocateMemory;
			}
			let k_raw = match self.allocator.alloc(new_cap * k_size, @of.align(K)) {
				.Ok(p) => p,
				.Err(e) => {
					self.allocator.free(new_ctrl cast _, new_cap, 1);
					return e;
				}
			};
			new_keys = k_raw cast _;
		}

		let v_size = @of.size(V);
		let mut new_vals ?[*]mut V = null;
		if v_size > 0 {
			if new_cap > (std.mem.MAX_USIZE / v_size) {
				if new_keys != null {
					self.allocator.free(new_keys cast _, new_cap * k_size, @of.align(K));
				}
				self.allocator.free(new_ctrl cast _, new_cap, 1);
				return .CannotAllocateMemory;
			}
			let v_raw = match self.allocator.alloc(new_cap * v_size, @of.align(V)) {
				.Ok(p) => p,
				.Err(e) => {
					if new_keys != null {
						self.allocator.free(new_keys cast _, new_cap * k_size, @of.align(K));
					}
					self.allocator.free(new_ctrl cast _, new_cap, 1);
					return e;
				}
			};
			new_vals = v_raw cast _;
		}

		let old_cap = self.cap;
		let oc ?[*]mut u8 = self.ctrl;
		let ok ?[*]mut K = self.keys;
		let ov ?[*]mut V = self.vals;

		let mask = new_cap - 1;
		if old_cap > 0 && oc != null && ok != null {
			for let mut i usize = 0; i < old_cap; i += 1 {
				if oc[i] >= 0x80 {
					let h = ok[i].hash();
					let mut pos = (h cast usize) & mask;
					for new_ctrl[pos] != ctrl.EMPTY {
						pos = (pos + 1) & mask;
					}
					new_ctrl[pos] = tag_for(h);
					if new_keys != null && k_size > 0 {
						new_keys[pos] = ok[i];
					}
					if new_vals != null && ov != null && v_size > 0 {
						new_vals[pos] = ov[i];
					}
				}
			}
			self.allocator.free(oc cast _, old_cap, 1);
			if k_size > 0 {
				self.allocator.free(ok cast _, old_cap * k_size, @of.align(K));
			}
			if ov != null && v_size > 0 {
				self.allocator.free(ov cast _, old_cap * v_size, @of.align(V));
			}
		}

		self.ctrl = new_ctrl;
		self.keys = new_keys;
		self.vals = new_vals;
		self.cap = new_cap;
		self.used = self.len;
		.Success
	}

	fn ensure_capacity(self *mut Self) std.err.Code {
		if self.cap == 0 {
			return self.rehash(INITIAL_CAP);
		}
		if (self.used + 1) * 10 >= self.cap * 7 {
			let target = if (self.len * 2) >= self.cap { self.cap * 2 } else { self.cap };
			return self.rehash(target);
		}
		.Success
	}

	fn find_slot(self *Self, key *K) std.err.Option<usize> {
		let c ?[*]mut u8 = self.ctrl;
		let k ?[*]mut K = self.keys;
		if self.len == 0 || self.cap == 0 || c == null || k == null {
			return .None;
		}
		let h = key.hash();
		let tag = tag_for(h);
		let mask = self.cap - 1;
		let mut pos = (h cast usize) & mask;
		for {
			let byte = c[pos];
			if byte == ctrl.EMPTY {
				return .None;
			}
			if byte == tag && k[pos].eq(key) {
				return .Some(pos);
			}
			pos = (pos + 1) & mask;
		}
		.None
	}

	/// Returns `true` if `key` is present in the table.
	pub fn contains(self *Self, key *K) bool {
		match self.find_slot(key) {
			.Some(_) => true,
			.None => false
		}
	}

	/// Looks up `key` and returns a pointer to its associated value, or `null`.
	pub fn get(self *Self, key *K) ?*V {
		let v ?[*]mut V = self.vals;
		if v == null {
			return null;
		}
		match self.find_slot(key) {
			.Some(idx) => &v[idx],
			.None => null
		}
	}

	/// Looks up `key` and returns a mutable pointer to its value, or `null`.
	pub fn get_mut(self *mut Self, key *K) ?*mut V {
		let v ?[*]mut V = self.vals;
		if v == null {
			return null;
		}
		match self.find_slot(key) {
			.Some(idx) => &v[idx],
			.None => null
		}
	}

	/// Inserts or updates `(key, value)`. Returns `true` if a new key was inserted.
	pub fn insert(self *mut Self, key K, value V) std.err.Result<bool, std.err.Code> {
		let err = self.ensure_capacity();
		if err != .Success {
			return .Err(err);
		}
		let c ?[*]mut u8 = self.ctrl;
		let k ?[*]mut K = self.keys;
		if c == null || k == null {
			return .Err(.CannotAllocateMemory);
		}
		let v ?[*]mut V = self.vals;
		let h = key.hash();
		let tag = tag_for(h);
		let mask = self.cap - 1;
		let mut pos = (h cast usize) & mask;
		let mut has_deleted = false;
		let mut first_deleted usize = 0;
		for {
			let byte = c[pos];
			if byte == ctrl.EMPTY {
				let mut target = pos;
				if has_deleted {
					target = first_deleted;
				} else {
					self.used += 1;
				}
				c[target] = tag;
				k[target] = key;
				if @of.size(V) > 0 && v != null {
					v[target] = value;
				}
				self.len += 1;
				return .Ok(true);
			}
			if byte == ctrl.DELETED {
				if !has_deleted {
					has_deleted = true;
					first_deleted = pos;
				}
			} else if byte == tag && k[pos].eq(&key) {
				if @of.size(V) > 0 && v != null {
					v[pos] = value;
				}
				return .Ok(false);
			}
			pos = (pos + 1) & mask;
		}
		.Err(.CannotAllocateMemory)
	}

	/// Removes `key` from the table, returning `true` if it was present.
	pub fn remove(self *mut Self, key *K) bool {
		let c ?[*]mut u8 = self.ctrl;
		if c == null {
			return false;
		}
		match self.find_slot(key) {
			.Some(idx) => {
				c[idx] = ctrl.DELETED;
				self.len -= 1;
				true
			}
			.None => false
		}
	}
}
