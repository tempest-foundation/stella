mod std.os.fs;
import "./errno.sl";
import "std/err.sl";
import "std/io/fs.sl";
import "std/os/sys/syscall.sl";

mod at_flag {
	pub const let FDCWD isize = -100;
	pub const let SYMLINK_NOFOLLOW u32 = 0x100;
	pub const let REMOVEDIR u32 = 0x200;
}

/// Portable file-open bitflags passed to `std.os.fs.open`.
pub mod file_flag {
	pub export const let READ u32 = 1 << 0;
	pub export const let WRITE u32 = 1 << 1;
	pub export const let CREATE u32 = 1 << 2;
	pub export const let EXCLUSIVE u32 = 1 << 3;
	pub export const let TRUNCATE u32 = 1 << 4;
	pub export const let APPEND u32 = 1 << 5;
	pub export const let NO_FOLLOW u32 = 1 << 6;
}

mod open_flag {
	pub const let RDONLY u32 = 0;
	pub const let WRONLY u32 = 1;
	pub const let RDWR u32 = 2;
	pub const let CREAT u32 = 0x40;
	pub const let EXCL u32 = 0x80;
	pub const let TRUNC u32 = 0x200;
	pub const let APPEND u32 = 0x400;
	pub const let CLOEXEC u32 = 0x80000;
}

mod seek_whence {
	pub const let SET u32 = 0;
	pub const let CURRENT u32 = 1;
}

mod mode {
	pub const let TYPE_MASK u32 = 0o170000;
	pub const let PERM_MASK u32 = 0o7777;
	pub const let FIFO u32 = 0o010000;
	pub const let CHAR_DEV u32 = 0o020000;
	pub const let DIR u32 = 0o040000;
	pub const let BLOCK_DEV u32 = 0o060000;
	pub const let REGULAR u32 = 0o100000;
	pub const let SYMLINK u32 = 0o120000;
	pub const let SOCKET u32 = 0o140000;
}

mod d_type {
	pub const let FIFO u8 = 1;
	pub const let CHAR_DEV u8 = 2;
	pub const let DIR u8 = 4;
	pub const let BLOCK_DEV u8 = 6;
	pub const let REGULAR u8 = 8;
	pub const let SYMLINK u8 = 10;
	pub const let SOCKET u8 = 12;
}

mod dirent {
	pub mod offset {
		pub const let D_OFF usize = 8;
		pub const let RECLEN usize = 16;
		pub const let TYPE usize = 18;
		pub const let NAME usize = 19;
	}

	pub const let MIN_RECLEN usize = 20;
	pub const let PROBE_BUF usize = 280;
}

$fn.pure
fn kind_from_mode(st_mode u32) std.io.fs.Kind {
	match st_mode & mode.TYPE_MASK {
		mode.REGULAR => .Regular,
		mode.DIR => .Directory,
		mode.SYMLINK => .SymbolicLink,
		mode.CHAR_DEV => .CharacterDevice,
		mode.BLOCK_DEV => .BlockDevice,
		mode.FIFO => .Fifo,
		mode.SOCKET => .Socket,
		_ => .Unknown
	}
}

$fn.pure
fn kind_from_dtype(dt u8) std.io.fs.Kind {
	match dt {
		d_type.REGULAR => .Regular,
		d_type.DIR => .Directory,
		d_type.SYMLINK => .SymbolicLink,
		d_type.CHAR_DEV => .CharacterDevice,
		d_type.BLOCK_DEV => .BlockDevice,
		d_type.FIFO => .Fifo,
		d_type.SOCKET => .Socket,
		_ => .Unknown
	}
}

fn time_to_ns(sec i64, nsec u64) u64 {
	if sec < 0 {
		return 0;
	}
	((sec cast u64) *% 1000000000) +% nsec
}

fn info_from_stat(st *std.os.sys.syscall.StatBuf) std.io.fs.Info {
	let avail = (std.io.fs.InfoFields.Size cast u32)
		| (std.io.fs.InfoFields.Permissions cast u32)
		| (std.io.fs.InfoFields.ModifiedNs cast u32)
		| (std.io.fs.InfoFields.AccessedNs cast u32)
		| (std.io.fs.InfoFields.Links cast u32);
	.{
		kind = kind_from_mode(st.st_mode),
		available = avail,
		size = if st.st_size < 0 { 0 } else { st.st_size cast u64 },
		permissions = st.st_mode & mode.PERM_MASK,
		modified_ns = time_to_ns(st.st_mtime, st.st_mtime_nsec),
		accessed_ns = time_to_ns(st.st_atime, st.st_atime_nsec),
		created_ns = 0,
		links = if st.st_nlink > 0xFFFFFFFF { 0xFFFFFFFF } else { st.st_nlink cast u32 }
	}
}

fn read_le_u16(buf [*]u8, off usize) u16 {
	(buf[off] cast u16) | ((buf[off + 1] cast u16) << 8)
}

fn read_le_u64(buf [*]u8, off usize) u64 {
	let mut v u64 = 0;
	for let mut i usize = 0; i < 8; i += 1 {
		v |= (buf[off + i] cast u64) << ((i * 8) cast u64);
	}
	v
}

/// Returns the path separator byte used by Linux (`'/'`).
$[opt.inline, fn.pure]
pub export fn path_separator() u8 {
	'/'
}

/// Opens a path relative to `dirfd` with raw Linux `flags` and `permissions`, retrying on `EINTR`.
pub export fn openat(
	dirfd isize,
	path [*]u8,
	flags u32,
	permissions u32
) std.err.Result<isize, std.err.Code> {
	let full_flags = flags | open_flag.CLOEXEC;
	let mut raw = std.os.sys.syscall.call4(
		std.os.sys.syscall.nr.OPENAT,
		dirfd cast usize,
		path cast usize,
		full_flags cast usize,
		permissions cast usize
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call4(
			std.os.sys.syscall.nr.OPENAT,
			dirfd cast usize,
			path cast usize,
			full_flags cast usize,
			permissions cast usize
		);
	}
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	.Ok(raw cast isize)
}

/// Opens a path using portable `file_flag` bits and `permissions`.
pub export fn open(
	path [*]u8,
	flags u32,
	permissions u32
) std.err.Result<isize, std.err.Code> {
	let access = flags & (file_flag.READ | file_flag.WRITE);
	let mut native_flags u32 = if access == (file_flag.READ | file_flag.WRITE) {
		open_flag.RDWR
	} else if access == file_flag.WRITE {
		open_flag.WRONLY
	} else {
		open_flag.RDONLY
	};
	if (flags & file_flag.CREATE) != 0 {
		native_flags |= open_flag.CREAT;
	}
	if (flags & file_flag.EXCLUSIVE) != 0 {
		native_flags |= open_flag.EXCL;
	}
	if (flags & file_flag.TRUNCATE) != 0 {
		native_flags |= open_flag.TRUNC;
	}
	if (flags & file_flag.APPEND) != 0 {
		native_flags |= open_flag.APPEND;
	}
	if (flags & file_flag.NO_FOLLOW) != 0 {
		native_flags |= std.os.sys.syscall.fcntl.O_NOFOLLOW;
	}
	openat(at_flag.FDCWD, path, native_flags, permissions)
}

/// Repositions the offset of `handle` via Linux `lseek`, retrying on `EINTR`.
pub export fn seek(
	handle isize,
	offset i64,
	whence u32
) std.err.Result<u64, std.err.Code> {
	let mut raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.LSEEK,
		handle cast usize,
		offset cast usize,
		whence cast usize
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call3(
			std.os.sys.syscall.nr.LSEEK,
			handle cast usize,
			offset cast usize,
			whence cast usize
		);
	}
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	.Ok(raw cast u64)
}

/// Flushes file data and metadata for `handle` via Linux `fsync`, retrying on `EINTR`.
pub export fn sync(handle isize) std.err.Code {
	let mut raw = std.os.sys.syscall.call1(std.os.sys.syscall.nr.FSYNC, handle cast usize);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call1(std.os.sys.syscall.nr.FSYNC, handle cast usize);
	}
	std.os.errno.decode(raw)
}

/// Applies or removes an advisory lock on `handle` via Linux `flock`, retrying on `EINTR`.
pub export fn flock(handle isize, operation u32) std.err.Code {
	let mut raw = std.os.sys.syscall.call2(
		std.os.sys.syscall.nr.FLOCK,
		handle cast usize,
		operation cast usize
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call2(
			std.os.sys.syscall.nr.FLOCK,
			handle cast usize,
			operation cast usize
		);
	}
	std.os.errno.decode(raw)
}

/// Retrieves metadata for open descriptor `handle` via Linux `fstat`.
pub export fn stat(handle isize) std.err.Result<std.io.fs.Info, std.err.Code> {
	let mut st std.os.sys.syscall.StatBuf;
	let mut raw = std.os.sys.syscall.call2(
		std.os.sys.syscall.nr.FSTAT,
		handle cast usize,
		(&st) cast usize
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call2(
			std.os.sys.syscall.nr.FSTAT,
			handle cast usize,
			(&st) cast usize
		);
	}
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	.Ok(info_from_stat(&st))
}

/// Retrieves metadata for `path`, following symlinks when `follow_links` is true.
pub export fn stat_path(
	path [*]u8,
	follow_links bool
) std.err.Result<std.io.fs.Info, std.err.Code> {
	let mut st std.os.sys.syscall.StatBuf;
	let flags u32 = if follow_links { 0 } else { at_flag.SYMLINK_NOFOLLOW };
	let mut raw = std.os.sys.syscall.call4(
		std.os.sys.syscall.nr.NEWFSTATAT,
		at_flag.FDCWD cast usize,
		path cast usize,
		(&st) cast usize,
		flags cast usize
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call4(
			std.os.sys.syscall.nr.NEWFSTATAT,
			at_flag.FDCWD cast usize,
			path cast usize,
			(&st) cast usize,
			flags cast usize
		);
	}
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	.Ok(info_from_stat(&st))
}

/// Checks file accessibility for `path` with `mode_bits` (`F_OK=0, X_OK=1, W_OK=2, R_OK=4`).
pub export fn access(path [*]u8, mode_bits u32) std.err.Code {
	let mut raw = std.os.sys.syscall.call4(
		std.os.sys.syscall.nr.FACCESSAT,
		at_flag.FDCWD cast usize,
		path cast usize,
		mode_bits cast usize,
		0
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call4(
			std.os.sys.syscall.nr.FACCESSAT,
			at_flag.FDCWD cast usize,
			path cast usize,
			mode_bits cast usize,
			0
		);
	}
	std.os.errno.decode(raw)
}

/// Removes a file or empty directory at `path`.
pub export fn remove(path [*]u8) std.err.Code {
	let mut raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.UNLINKAT,
		at_flag.FDCWD cast usize,
		path cast usize,
		0
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call3(
			std.os.sys.syscall.nr.UNLINKAT,
			at_flag.FDCWD cast usize,
			path cast usize,
			0
		);
	}
	if std.os.errno.raw_errno(raw) == std.os.errno.EISDIR {
		raw = std.os.sys.syscall.call3(
			std.os.sys.syscall.nr.UNLINKAT,
			at_flag.FDCWD cast usize,
			path cast usize,
			at_flag.REMOVEDIR cast usize
		);
		for std.os.errno.is_interrupted(raw) {
			raw = std.os.sys.syscall.call3(
				std.os.sys.syscall.nr.UNLINKAT,
				at_flag.FDCWD cast usize,
				path cast usize,
				at_flag.REMOVEDIR cast usize
			);
		}
	}
	std.os.errno.decode(raw)
}

/// Renames `old_path` to `new_path` via Linux `renameat2`.
pub export fn rename(old_path [*]u8, new_path [*]u8) std.err.Code {
	let mut raw = std.os.sys.syscall.call5(
		std.os.sys.syscall.nr.RENAMEAT2,
		at_flag.FDCWD cast usize,
		old_path cast usize,
		at_flag.FDCWD cast usize,
		new_path cast usize,
		0
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call5(
			std.os.sys.syscall.nr.RENAMEAT2,
			at_flag.FDCWD cast usize,
			old_path cast usize,
			at_flag.FDCWD cast usize,
			new_path cast usize,
			0
		);
	}
	std.os.errno.decode(raw)
}

/// Creates a symbolic link at `link_path` pointing to `target`.
pub export fn symlink(target [*]u8, link_path [*]u8) std.err.Code {
	let mut raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.SYMLINKAT,
		target cast usize,
		at_flag.FDCWD cast usize,
		link_path cast usize
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call3(
			std.os.sys.syscall.nr.SYMLINKAT,
			target cast usize,
			at_flag.FDCWD cast usize,
			link_path cast usize
		);
	}
	std.os.errno.decode(raw)
}

/// Reads the target of symbolic link `path` into `buf[0..cap]`.
pub export fn readlink(
	path [*]u8,
	buf [*]mut u8,
	cap usize
) std.err.Result<usize, std.err.Code> {
	let mut raw = std.os.sys.syscall.call4(
		std.os.sys.syscall.nr.READLINKAT,
		at_flag.FDCWD cast usize,
		path cast usize,
		buf cast usize,
		cap
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call4(
			std.os.sys.syscall.nr.READLINKAT,
			at_flag.FDCWD cast usize,
			path cast usize,
			buf cast usize,
			cap
		);
	}
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	.Ok(raw)
}

/// Reads raw `linux_dirent64` records from directory descriptor `handle` into `buf[0..cap]`.
pub export fn getdents64(
	handle isize,
	buf [*]mut u8,
	cap usize
) std.err.Result<usize, std.err.Code> {
	let mut raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.GETDENTS64,
		handle cast usize,
		buf cast usize,
		cap
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call3(
			std.os.sys.syscall.nr.GETDENTS64,
			handle cast usize,
			buf cast usize,
			cap
		);
	}
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	.Ok(raw)
}

/// Directory operations on Linux.
pub mod dir {
	/// Opens directory `path` with `O_RDONLY | O_DIRECTORY | O_CLOEXEC`.
	pub export fn open(path [*]u8) std.err.Result<isize, std.err.Code> {
		openat(
			at_flag.FDCWD,
			path,
			open_flag.RDONLY | std.os.sys.syscall.fcntl.O_DIRECTORY,
			0
		)
	}

	/// Creates directory `path` with `permissions`.
	pub export fn create(path [*]u8, permissions u32) std.err.Code {
		let mut raw = std.os.sys.syscall.call3(
			std.os.sys.syscall.nr.MKDIRAT,
			at_flag.FDCWD cast usize,
			path cast usize,
			permissions cast usize
		);
		for std.os.errno.is_interrupted(raw) {
			raw = std.os.sys.syscall.call3(
				std.os.sys.syscall.nr.MKDIRAT,
				at_flag.FDCWD cast usize,
				path cast usize,
				permissions cast usize
			);
		}
		std.os.errno.decode(raw)
	}

	/// Reads the next single entry from directory `handle` (opaque `d_off`-safe).
	pub export fn next(
		handle isize,
		name_buffer [*]mut u8,
		name_capacity usize,
		kind_out *mut std.io.fs.Kind,
		name_length_out *mut usize
	) std.err.Code {
		let mut old_pos = std.os.sys.syscall.call3(
			std.os.sys.syscall.nr.LSEEK,
			handle cast usize,
			0,
			seek_whence.CURRENT cast usize
		);
		for std.os.errno.is_interrupted(old_pos) {
			old_pos = std.os.sys.syscall.call3(
				std.os.sys.syscall.nr.LSEEK,
				handle cast usize,
				0,
				seek_whence.CURRENT cast usize
			);
		}
		if std.os.errno.is_err(old_pos) {
			return std.os.errno.decode(old_pos);
		}

		let mut raw_buf [280]u8;
		let read_len = match getdents64(handle, raw_buf[..].ptr, dirent.PROBE_BUF) {
			.Ok(n) => n,
			.Err(e) => return e
		};
		if read_len == 0 {
			*name_length_out = 0;
			*kind_out = .Unknown;
			return .Success;
		}
		if read_len < dirent.MIN_RECLEN {
			return .InputOutputError;
		}
		let reclen = read_le_u16(raw_buf[..].ptr, dirent.offset.RECLEN) cast usize;
		if reclen < dirent.MIN_RECLEN || reclen > read_len {
			return .InputOutputError;
		}
		let mut name_len usize = 0;
		for dirent.offset.NAME + name_len < reclen
			&& raw_buf[dirent.offset.NAME + name_len] != 0; name_len += 1 {}
		if dirent.offset.NAME + name_len >= reclen {
			return .InputOutputError;
		}
		if name_len + 1 > name_capacity {
			let mut restored = std.os.sys.syscall.call3(
				std.os.sys.syscall.nr.LSEEK,
				handle cast usize,
				old_pos,
				seek_whence.SET cast usize
			);
			for std.os.errno.is_interrupted(restored) {
				restored = std.os.sys.syscall.call3(
					std.os.sys.syscall.nr.LSEEK,
					handle cast usize,
					old_pos,
					seek_whence.SET cast usize
				);
			}
			*name_length_out = name_len + 1;
			if std.os.errno.is_err(restored) {
				return std.os.errno.decode(restored);
			}
			return .BufferTooSmall;
		}
		for let mut i usize = 0; i < name_len; i += 1 {
			name_buffer[i] = raw_buf[dirent.offset.NAME + i];
		}
		name_buffer[name_len] = 0;
		*name_length_out = name_len;
		*kind_out = kind_from_dtype(raw_buf[dirent.offset.TYPE]);

		let next_pos = read_le_u64(raw_buf[..].ptr, dirent.offset.D_OFF) cast usize;
		let mut seek_res = std.os.sys.syscall.call3(
			std.os.sys.syscall.nr.LSEEK,
			handle cast usize,
			next_pos,
			seek_whence.SET cast usize
		);
		for std.os.errno.is_interrupted(seek_res) {
			seek_res = std.os.sys.syscall.call3(
				std.os.sys.syscall.nr.LSEEK,
				handle cast usize,
				next_pos,
				seek_whence.SET cast usize
			);
		}
		if std.os.errno.is_err(seek_res) {
			return std.os.errno.decode(seek_res);
		}
		.Success
	}

	/// Retrieves the current working directory into `output[0..capacity]`.
	pub export fn current(
		output [*]mut u8,
		capacity usize,
		length_out *mut usize
	) std.err.Code {
		if capacity > 0 {
			let mut raw = std.os.sys.syscall.call2(
				std.os.sys.syscall.nr.GETCWD,
				output cast usize,
				capacity
			);
			for std.os.errno.is_interrupted(raw) {
				raw = std.os.sys.syscall.call2(
					std.os.sys.syscall.nr.GETCWD,
					output cast usize,
					capacity
				);
			}
			if !std.os.errno.is_err(raw) {
				*length_out = if raw > 0 { raw - 1 } else { 0 };
				return .Success;
			}
			let code = std.os.errno.decode(raw);
			if code != .NumericalResultOutOfRange {
				*length_out = 0;
				return code;
			}
		}
		let mut probe [4096]u8;
		let mut raw = std.os.sys.syscall.call2(
			std.os.sys.syscall.nr.GETCWD,
			probe[..].ptr cast usize,
			4096
		);
		for std.os.errno.is_interrupted(raw) {
			raw = std.os.sys.syscall.call2(
				std.os.sys.syscall.nr.GETCWD,
				probe[..].ptr cast usize,
				4096
			);
		}
		if std.os.errno.is_err(raw) {
			*length_out = 0;
			let code = std.os.errno.decode(raw);
			if code == .NumericalResultOutOfRange {
				return .BufferTooSmall;
			}
			return code;
		}
		*length_out = if raw > 0 { raw - 1 } else { 0 };
		.BufferTooSmall
	}
}
