mod fcntl;
import "./errno.sl";
import "./sys/linux.sl";
import "./types.sl";

mod nr {
	pub const let OPEN u64 = 2;
	pub const let FCNTL u64 = 72;
	pub const let FADVISE64 u64 = 221;
	pub const let OPENAT u64 = 257;
	pub const let FALLOCATE u64 = 285;
}

mod open_flag {
	pub const let WRONLY types.int = 1;
	pub const let CREAT types.int = 0x40;
	pub const let TRUNC types.int = 0x200;
}

const let EFAULT types.int = 14;

/// Opens the file specified by `pathname` with `flags` and optional `mode`.
$[fn.abi(c), link.name]
export fn open(pathname ?[*]u8, flags types.int, ...) types.int {
	if pathname == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	let mut mode u64 = 0;
	if (flags & open_flag.CREAT) != 0 {
		let mut ap @va.list;
		@va.start(ap);
		mode = @va.arg(ap, types.uint) cast u64;
		@va.end(ap);
	}
	sys.linux.ret.signed(
		sys.linux.syscall3(nr.OPEN, (pathname cast [*]u8) cast u64, flags cast u64, mode)
	)
}

/// Opens the file `pathname` relative to directory file descriptor `dirfd`.
$[fn.abi(c), link.name]
export fn openat(dirfd types.int, pathname ?[*]u8, flags types.int, ...) types.int {
	if pathname == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	let mut mode u64 = 0;
	if (flags & open_flag.CREAT) != 0 {
		let mut ap @va.list;
		@va.start(ap);
		mode = @va.arg(ap, types.uint) cast u64;
		@va.end(ap);
	}
	sys.linux.ret.signed(
		sys.linux.syscall4(
			nr.OPENAT,
			dirfd cast u64,
			(pathname cast [*]u8) cast u64,
			flags cast u64,
			mode
		)
	)
}

/// Creates and opens a file at `pathname` with `mode`.
$[fn.abi(c), link.name]
export fn creat(pathname ?[*]u8, mode types.uint) types.int {
	open(pathname, open_flag.CREAT | open_flag.WRONLY | open_flag.TRUNC, mode)
}

/// Performs file descriptor control operation `cmd` on `fd`.
$[fn.abi(c), link.name]
export fn fcntl(fd types.int, cmd types.int, ...) types.int {
	let mut ap @va.list;
	@va.start(ap);
	let arg = @va.arg(ap, u64);
	@va.end(ap);
	sys.linux.ret.signed(sys.linux.syscall3(nr.FCNTL, fd cast u64, cmd cast u64, arg))
}

/// Announces an intention to access file data in a specific pattern.
$[fn.abi(c), link.name]
export fn posix_fadvise(
	fd types.int,
	offset types.long,
	len types.long,
	advice types.int
) types.int {
	let r = sys.linux.syscall4(
		nr.FADVISE64,
		fd cast u64,
		offset cast u64,
		len cast u64,
		advice cast u64
	);
	if r < 0 { (-r) cast _ } else { 0 }
}

/// Ensures disk space is allocated for `fd` in `[offset, offset + len)`.
$[fn.abi(c), link.name]
export fn posix_fallocate(fd types.int, offset types.long, len types.long) types.int {
	let r = sys.linux.syscall4(nr.FALLOCATE, fd cast u64, 0, offset cast u64, len cast u64);
	if r < 0 { (-r) cast _ } else { 0 }
}

/// Opens the file specified by `pathname` (LFS64 alias).
$[fn.abi(c), link.name]
export fn open64(pathname ?[*]u8, flags types.int, ...) types.int {
	if pathname == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	let mut mode u64 = 0;
	if (flags & open_flag.CREAT) != 0 {
		let mut ap @va.list;
		@va.start(ap);
		mode = @va.arg(ap, types.uint) cast u64;
		@va.end(ap);
	}
	sys.linux.ret.signed(
		sys.linux.syscall3(nr.OPEN, (pathname cast [*]u8) cast u64, flags cast u64, mode)
	)
}

/// Opens `pathname` relative to `dirfd` (LFS64 alias).
$[fn.abi(c), link.name]
export fn openat64(dirfd types.int, pathname ?[*]u8, flags types.int, ...) types.int {
	if pathname == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	let mut mode u64 = 0;
	if (flags & open_flag.CREAT) != 0 {
		let mut ap @va.list;
		@va.start(ap);
		mode = @va.arg(ap, types.uint) cast u64;
		@va.end(ap);
	}
	sys.linux.ret.signed(
		sys.linux.syscall4(
			nr.OPENAT,
			dirfd cast u64,
			(pathname cast [*]u8) cast u64,
			flags cast u64,
			mode
		)
	)
}

/// Creates and opens a file at `pathname` with `mode` (LFS64 alias).
$[fn.abi(c), link.name]
export fn creat64(pathname ?[*]u8, mode types.uint) types.int {
	creat(pathname, mode)
}

/// Performs file descriptor control operation `cmd` on `fd` (LFS64 alias).
$[fn.abi(c), link.name]
export fn fcntl64(fd types.int, cmd types.int, ...) types.int {
	let mut ap @va.list;
	@va.start(ap);
	let arg = @va.arg(ap, u64);
	@va.end(ap);
	sys.linux.ret.signed(sys.linux.syscall3(nr.FCNTL, fd cast u64, cmd cast u64, arg))
}
