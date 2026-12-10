mod types;

/// Signed 8-bit C `char` type.
pub const let char type = i8;

/// Unsigned 8-bit C `unsigned char` type.
pub const let uchar type = u8;

/// Signed 16-bit C `short` type.
pub const let short type = i16;

/// Unsigned 16-bit C `unsigned short` type.
pub const let ushort type = u16;

/// Signed 32-bit C `int` type.
pub const let int type = i32;

/// Unsigned 32-bit C `unsigned int` type.
pub const let uint type = u32;

/// Signed 64-bit C `long long` type.
pub const let longlong type = i64;

/// Unsigned 64-bit C `unsigned long long` type.
pub const let ulonglong type = u64;

/// Unsigned size type matching C `size_t`.
pub const let size_t type = usize;

/// Signed size type matching C `ssize_t`.
pub const let ssize_t type = isize;

/// Signed pointer-sized C `long` type for LP64 targets.
pub const let long type = isize;

/// Unsigned pointer-sized C `unsigned long` type for LP64 targets.
pub const let ulong type = usize;

/// Signed maximum-width integer type matching C `intmax_t`.
pub const let intmax_t type = i64;

/// Unsigned maximum-width integer type matching C `uintmax_t`.
pub const let uintmax_t type = u64;

/// Wide character type matching C `wchar_t` on LP64 Linux.
pub const let wchar_t type = i32;

/// Wide character integer type matching C `wint_t`.
pub const let wint_t type = u32;

/// Wide character classification descriptor matching C `wctype_t`.
pub const let wctype_t type = usize;
