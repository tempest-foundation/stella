mod std.collections;
import "std/collections/table.sl";
import "std/err.sl";
import "std/mem.sl";

struct Unit {}

/// Hash set backed by `std.collections.table.Table`.
pub struct Set<T std.collections.table.Key, A Allocator> {
	inner std.collections.table.Table<T, Unit, A>
}

impl<T std.collections.table.Key, A Allocator> Set<T, A> {
	/// Initializes an empty `Set` using `allocator`.
	pub fn init(allocator *mut A) Set<T, A> {
		.{ inner = std.collections.table.Table<T, Unit, A>.init(allocator) }
	}

	/// Releases all backing memory.
	pub fn deinit(self *mut Self) {
		self.inner.deinit();
	}

	/// Returns the number of elements in the set.
	pub fn len(self *Self) usize {
		self.inner.len()
	}

	/// Returns `true` if the set is empty.
	pub fn is_empty(self *Self) bool {
		self.inner.is_empty()
	}

	/// Removes all elements while retaining allocated capacity.
	pub fn clear(self *mut Self) {
		self.inner.clear();
	}

	/// Returns `true` if `value` is in the set.
	pub fn contains(self *Self, value *T) bool {
		self.inner.contains(value)
	}

	/// Inserts `value` into the set. Returns `true` if it was newly added.
	pub fn insert(self *mut Self, value T) std.err.Result<bool, std.err.Code> {
		let mut u Unit;
		self.inner.insert(value, u)
	}

	/// Removes `value` from the set, returning `true` if it was present.
	pub fn remove(self *mut Self, value *T) bool {
		self.inner.remove(value)
	}
}
