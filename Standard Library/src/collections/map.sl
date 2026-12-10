mod std.collections;
import "std/collections/table.sl";
import "std/err.sl";
import "std/mem.sl";

/// Hash map backed by `std.collections.table.Table`.
pub struct Map<K std.collections.table.Key, V, A Allocator> {
	inner std.collections.table.Table<K, V, A>
}

impl<K std.collections.table.Key, V, A Allocator> Map<K, V, A> {
	/// Initializes an empty `Map` using `allocator`.
	pub fn init(allocator *mut A) Map<K, V, A> {
		.{ inner = std.collections.table.Table<K, V, A>.init(allocator) }
	}

	/// Releases all backing memory.
	pub fn deinit(self *mut Self) {
		self.inner.deinit();
	}

	/// Returns the number of entries in the map.
	pub fn len(self *Self) usize {
		self.inner.len()
	}

	/// Returns `true` if the map is empty.
	pub fn is_empty(self *Self) bool {
		self.inner.is_empty()
	}

	/// Removes all entries while retaining allocated capacity.
	pub fn clear(self *mut Self) {
		self.inner.clear();
	}

	/// Returns `true` if `key` exists in the map.
	pub fn contains(self *Self, key *K) bool {
		self.inner.contains(key)
	}

	/// Returns a pointer to the value for `key`, or `null`.
	pub fn get(self *Self, key *K) ?*V {
		self.inner.get(key)
	}

	/// Returns a mutable pointer to the value for `key`, or `null`.
	pub fn get_mut(self *mut Self, key *K) ?*mut V {
		self.inner.get_mut(key)
	}

	/// Inserts or updates `(key, value)`. Returns `true` if a new key was inserted.
	pub fn insert(self *mut Self, key K, value V) std.err.Result<bool, std.err.Code> {
		self.inner.insert(key, value)
	}

	/// Removes `key` from the map, returning `true` if it was present.
	pub fn remove(self *mut Self, key *K) bool {
		self.inner.remove(key)
	}
}
