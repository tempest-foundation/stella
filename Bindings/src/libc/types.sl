mod bind.libc.types;

/// C `char` type.
pub const let char type = i8;

/// C `unsigned char` type.
pub const let uchar type = u8;

/// C `short` type.
pub const let short type = i16;

/// C `unsigned short` type.
pub const let ushort type = u16;

/// C `int` type.
pub const let int type = i32;

/// C `unsigned int` type.
pub const let uint type = u32;

/// C `long long` type.
pub const let longlong type = i64;

/// C `unsigned long long` type.
pub const let ulonglong type = u64;

/// C `size_t` type.
pub const let size type = usize;

/// C `ssize_t` type.
pub const let ssize type = isize;

const if #os.windows {
	/// C `long` type (32-bit on Windows).
	pub const let long type = i32;
	/// C `unsigned long` type (32-bit on Windows).
	pub const let ulong type = u32;
} else {
	/// C `long` type (64-bit on LP64 platforms).
	pub const let long type = i64;
	/// C `unsigned long` type (64-bit on LP64 platforms).
	pub const let ulong type = u64;
}
