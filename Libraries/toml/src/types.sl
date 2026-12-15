mod toml;
import "std/err.sl";
import "std/mem.sl";
import "std/str.sl";

/// TOML 1.0 date-time representation covering offset date-times, local date-times,
/// local dates, and local times.
pub struct DateTime {
	/// Four-digit year (`0000`–`9999`) when `has_date` is true.
	pub year u16,
	/// Month (`1`–`12`) when `has_date` is true.
	pub month u8,
	/// Day of month (`1`–`31`) when `has_date` is true.
	pub day u8,
	/// Hour (`0`–`23`) when `has_time` is true.
	pub hour u8,
	/// Minute (`0`–`59`) when `has_time` is true.
	pub minute u8,
	/// Second (`0`–`60`, allowing leap second `60`) when `has_time` is true.
	pub second u8,
	/// Fractional second in nanoseconds (`0`–`999_999_999`) when `has_time` is true.
	pub nanosecond u32,
	/// UTC offset in signed minutes (`-1439`–`+1439`) when `has_offset` is true.
	pub offset_minutes i16,
	/// True when calendar date fields are present.
	pub has_date bool,
	/// True when clock time fields are present.
	pub has_time bool,
	/// True when an explicit UTC offset (`Z` or `±HH:MM`) is present.
	pub has_offset bool
}

/// Table origin flags used internally to enforce TOML 1.0 mutability rules.
pub mod flag {
	/// Table was created as an inline table `{ ... }` and cannot be extended later.
	pub export const let INLINE u8 = 1;
	/// Table was opened explicitly via `[header]`.
	pub export const let EXPLICIT u8 = 2;
	/// Table was created implicitly by dotted keys (`a.b = 1`).
	pub export const let DOTTED u8 = 4;
	/// Table is an element of a `[[table_array]]`.
	pub export const let ARRAY_ELEM u8 = 8;
}

/// Single key-value entry inside a TOML `Table`.
pub struct TableEntry {
	/// Decoded UTF-8 key name.
	pub key []u8,
	/// Associated TOML value.
	pub value Value
}

/// Ordered collection of key-value pairs representing a TOML table.
pub struct Table {
	/// Backing entry array allocated in the document arena.
	pub entries ?[*]mut TableEntry,
	/// Number of entries currently stored.
	pub len usize,
	/// Allocated entry capacity.
	pub cap usize,
	/// Origin/mutability flags (`flag.*`).
	pub flags u8
}

/// Ordered collection of TOML values representing a TOML array.
pub struct Array {
	/// Backing element array allocated in the document arena.
	pub items ?[*]mut Value,
	/// Number of elements currently stored.
	pub len usize,
	/// Allocated element capacity.
	pub cap usize,
	/// True when created as a static `[ ... ]` array (cannot be extended by `[[header]]`).
	pub is_static bool
}

/// Any TOML 1.0 value.
pub enum Value u8 {
	String([]u8),
	Integer(i64),
	Float(f64),
	Boolean(bool),
	OffsetDateTime(DateTime),
	LocalDateTime(DateTime),
	LocalDate(DateTime),
	LocalTime(DateTime),
	Array(*mut Array),
	Table(*mut Table)
}

/// Categories of TOML parse errors.
pub enum ErrorKind u8 {
	InvalidUtf8,
	UnexpectedToken,
	UnterminatedString,
	InvalidEscape,
	InvalidKey,
	InvalidNumber,
	InvalidDateTime,
	DuplicateKey,
	RedefinedTable,
	ImmutableTable,
	UnterminatedArray,
	UnterminatedInlineTable,
	OutOfMemory
}

/// Diagnostic returned when TOML parsing fails.
pub struct Error {
	/// Categorized error kind.
	pub kind ErrorKind,
	/// One-based source line number where the error occurred.
	pub line usize,
	/// One-based source column number where the error occurred.
	pub column usize,
	/// Human-readable error message.
	pub message []u8
}

/// Parsed TOML document owning the arena for all strings, arrays, and tables.
pub struct Document<A Allocator> {
	/// Root table of the parsed TOML document.
	pub root Table,
	arena std.mem.arena.Allocator<A>
}

impl<A Allocator> Document<A> {
	/// Constructs a `Document` from a parsed `root` table and its owning `arena`.
	pub fn from_parts(root Table, arena std.mem.arena.Allocator<A>) Document<A> {
		.{ root = root, arena = arena }
	}

	/// Releases all memory owned by this `Document`.
	pub fn deinit(self *mut Self) {
		self.arena.deinit();
	}

	/// Looks up a top-level entry by `key` in the root table.
	pub fn get(self *Self, key []u8) ?*Value {
		self.root.get(key)
	}

	/// Looks up a top-level string value by `key`.
	pub fn str(self *Self, key []u8) std.err.Option<[]u8> {
		self.root.str(key)
	}

	/// Looks up a top-level integer value by `key`.
	pub fn int(self *Self, key []u8) std.err.Option<i64> {
		self.root.int(key)
	}

	/// Looks up a top-level float value by `key`.
	pub fn float(self *Self, key []u8) std.err.Option<f64> {
		self.root.float(key)
	}

	/// Looks up a top-level boolean value by `key`.
	pub fn bool(self *Self, key []u8) std.err.Option<bool> {
		self.root.bool(key)
	}

	/// Looks up a top-level subtable by `key`.
	pub fn table(self *Self, key []u8) ?*Table {
		self.root.table(key)
	}

	/// Looks up a top-level array by `key`.
	pub fn array(self *Self, key []u8) ?*Array {
		self.root.array(key)
	}
}

impl Table {
	/// Returns an empty `Table` with the given `flags`.
	pub export fn empty(flags u8 = 0) Table {
		.{
			entries = null,
			len = 0,
			cap = 0,
			flags = flags
		}
	}

	/// Looks up a value by `key`, or `null` if absent.
	pub export fn get(self *Self, key []u8) ?*Value {
		let ents ?[*]mut TableEntry = self.entries;
		if ents == null {
			return null;
		}
		for let mut i usize = 0; i < self.len; i += 1 {
			if std.str.eq(ents[i].key, key) {
				return &ents[i].value;
			}
		}
		null
	}

	/// Looks up a mutable value by `key`, or `null` if absent.
	pub export fn get_mut(self *mut Self, key []u8) ?*mut Value {
		let ents ?[*]mut TableEntry = self.entries;
		if ents == null {
			return null;
		}
		for let mut i usize = 0; i < self.len; i += 1 {
			if std.str.eq(ents[i].key, key) {
				return &ents[i].value;
			}
		}
		null
	}

	/// Looks up a string value by `key`.
	pub export fn str(self *Self, key []u8) std.err.Option<[]u8> {
		let v = self.get(key);
		if v == null {
			return .None;
		}
		match *v {
			.String(s) => .Some(s),
			_ => .None
		}
	}

	/// Looks up an integer value by `key`.
	pub export fn int(self *Self, key []u8) std.err.Option<i64> {
		let v = self.get(key);
		if v == null {
			return .None;
		}
		match *v {
			.Integer(n) => .Some(n),
			_ => .None
		}
	}

	/// Looks up a float value by `key`.
	pub export fn float(self *Self, key []u8) std.err.Option<f64> {
		let v = self.get(key);
		if v == null {
			return .None;
		}
		match *v {
			.Float(f) => .Some(f),
			_ => .None
		}
	}

	/// Looks up a boolean value by `key`.
	pub export fn bool(self *Self, key []u8) std.err.Option<bool> {
		let v = self.get(key);
		if v == null {
			return .None;
		}
		match *v {
			.Boolean(b) => .Some(b),
			_ => .None
		}
	}

	/// Looks up a subtable by `key`.
	pub export fn table(self *Self, key []u8) ?*Table {
		let v = self.get(key);
		if v == null {
			return null;
		}
		match *v {
			.Table(t) => t,
			_ => null
		}
	}

	/// Looks up an array by `key`.
	pub export fn array(self *Self, key []u8) ?*Array {
		let v = self.get(key);
		if v == null {
			return null;
		}
		match *v {
			.Array(a) => a,
			_ => null
		}
	}
}

impl Array {
	/// Returns an empty `Array`.
	pub export fn empty(is_static bool = false) Array {
		.{
			items = null,
			len = 0,
			cap = 0,
			is_static = is_static
		}
	}

	/// Returns the element at `index`, or `null` if out of bounds.
	pub export fn at(self *Self, index usize) ?*Value {
		let elems ?[*]mut Value = self.items;
		if elems == null || index >= self.len {
			return null;
		}
		&elems[index]
	}
}

/// Container manipulation helpers.
pub mod ops {
	/// Arena-backed helpers for `Table` allocation and insertion.
	pub mod table {
		/// Allocates and initializes a `Table` inside `arena`.
		pub fn alloc<A Allocator>(
			arena *mut std.mem.arena.Allocator<A>,
			flags u8 = 0
		) ?*mut Table {
			match arena.alloc(@of.size(Table), @of.align(Table)) {
				.Ok(raw) => {
					let t = raw cast *mut Table;
					*t = Table.empty(flags);
					t
				}
				.Err(_) => null
			}
		}

		/// Appends a new entry `(key, value)` to `tbl` using `arena`.
		pub fn push<A Allocator>(
			tbl *mut Table,
			arena *mut std.mem.arena.Allocator<A>,
			key []u8,
			value Value
		) ?*mut Value {
			if tbl.len == tbl.cap {
				let new_cap usize = if tbl.cap == 0 { 4 } else { tbl.cap * 2 };
				let new_ents = match arena.alloc(
					new_cap * @of.size(TableEntry),
					@of.align(TableEntry)
				) {
					.Ok(raw) => raw cast [*]mut TableEntry,
					.Err(_) => return null
				};
				let old_ents ?[*]mut TableEntry = tbl.entries;
				if old_ents != null && tbl.len > 0 {
					for let mut i usize = 0; i < tbl.len; i += 1 {
						new_ents[i] = old_ents[i];
					}
				}
				tbl.entries = new_ents;
				tbl.cap = new_cap;
			}
			let ents ?[*]mut TableEntry = tbl.entries;
			if ents == null {
				return null;
			}
			let idx = tbl.len;
			ents[idx] = .{ key = key, value = value };
			tbl.len += 1;
			&ents[idx].value
		}
	}

	/// Arena-backed helpers for `Array` allocation and insertion.
	pub mod array {
		/// Allocates and initializes an `Array` inside `arena`.
		pub fn alloc<A Allocator>(
			arena *mut std.mem.arena.Allocator<A>,
			is_static bool = false
		) ?*mut Array {
			match arena.alloc(@of.size(Array), @of.align(Array)) {
				.Ok(raw) => {
					let a = raw cast *mut Array;
					*a = Array.empty(is_static);
					a
				}
				.Err(_) => null
			}
		}

		/// Appends `value` to `arr` using `arena`.
		pub fn push<A Allocator>(
			arr *mut Array,
			arena *mut std.mem.arena.Allocator<A>,
			value Value
		) ?*mut Value {
			if arr.len == arr.cap {
				let new_cap usize = if arr.cap == 0 { 4 } else { arr.cap * 2 };
				let new_items = match arena.alloc(new_cap * @of.size(Value), @of.align(Value)) {
					.Ok(raw) => raw cast [*]mut Value,
					.Err(_) => return null
				};
				let old_items ?[*]mut Value = arr.items;
				if old_items != null && arr.len > 0 {
					for let mut i usize = 0; i < arr.len; i += 1 {
						new_items[i] = old_items[i];
					}
				}
				arr.items = new_items;
				arr.cap = new_cap;
			}
			let elems ?[*]mut Value = arr.items;
			if elems == null {
				return null;
			}
			let idx = arr.len;
			elems[idx] = value;
			arr.len += 1;
			&elems[idx]
		}
	}
}

/// Copies `src` bytes into an arena-allocated slice.
pub fn dupe_bytes<A Allocator>(
	arena *mut std.mem.arena.Allocator<A>,
	src []u8
) std.err.Option<[]u8> {
	if src.len == 0 {
		return .Some("");
	}
	match arena.alloc(src.len, 1) {
		.Ok(raw) => {
			let dst = raw cast [*]mut u8;
			std.mem.copy(dst, src.ptr, src.len);
			.Some(dst[0..src.len])
		}
		.Err(_) => .None
	}
}
