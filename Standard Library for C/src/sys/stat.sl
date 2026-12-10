mod sys.stat;
import "../errno.sl";
import "../types.sl";
import "./linux.sl";

mod nr {
	pub const let STAT u64 = 4;
	pub const let FSTAT u64 = 5;
	pub const let LSTAT u64 = 6;
	pub const let MKDIR u64 = 83;
	pub const let CHMOD u64 = 90;
	pub const let FCHMOD u64 = 91;
	pub const let UMASK u64 = 95;
	pub const let MKNOD u64 = 133;
	pub const let MKDIRAT u64 = 258;
	pub const let MKNODAT u64 = 259;
	pub const let NEWFSTATAT u64 = 262;
	pub const let FCHMODAT u64 = 268;
	pub const let UTIMENSAT u64 = 280;
}

const let EFAULT types.int = 14;

const let S_IFIFO types.uint = 0x1000;

/// Retrieves file status for `pathname`.
$[fn.abi(c), link.name]
export fn stat(pathname ?[*]u8, statbuf ?*mut opaque) types.int {
	if pathname == null || statbuf == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall2(
			nr.STAT, (pathname cast [*]u8) cast u64, (statbuf cast *mut opaque) cast u64
		)
	)
}

/// Retrieves file status for open file descriptor `fd`.
$[fn.abi(c), link.name]
export fn fstat(fd types.int, statbuf ?*mut opaque) types.int {
	if statbuf == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall2(nr.FSTAT, fd cast u64, (statbuf cast *mut opaque) cast u64)
	)
}

/// Retrieves file status for `pathname` without following symlinks.
$[fn.abi(c), link.name]
export fn lstat(pathname ?[*]u8, statbuf ?*mut opaque) types.int {
	if pathname == null || statbuf == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall2(
			nr.LSTAT, (pathname cast [*]u8) cast u64, (statbuf cast *mut opaque) cast u64
		)
	)
}

/// Retrieves file status for `pathname` relative to `dirfd`.
$[fn.abi(c), link.name]
export fn fstatat(
	dirfd types.int,
	pathname ?[*]u8,
	statbuf ?*mut opaque,
	flags types.int
) types.int {
	if pathname == null || statbuf == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall4(
			nr.NEWFSTATAT,
			dirfd cast u64,
			(pathname cast [*]u8) cast u64,
			(statbuf cast *mut opaque) cast u64,
			flags cast u64
		)
	)
}

/// Retrieves file status for `pathname` (LFS64 alias).
$[fn.abi(c), link.name]
export fn stat64(pathname ?[*]u8, statbuf ?*mut opaque) types.int {
	stat(pathname, statbuf)
}

/// Retrieves file status for open file descriptor `fd` (LFS64 alias).
$[fn.abi(c), link.name]
export fn fstat64(fd types.int, statbuf ?*mut opaque) types.int {
	fstat(fd, statbuf)
}

/// Retrieves file status for `pathname` without following symlinks (LFS64 alias).
$[fn.abi(c), link.name]
export fn lstat64(pathname ?[*]u8, statbuf ?*mut opaque) types.int {
	lstat(pathname, statbuf)
}

/// Retrieves file status for `pathname` relative to `dirfd` (LFS64 alias).
$[fn.abi(c), link.name]
export fn fstatat64(
	dirfd types.int,
	pathname ?[*]u8,
	statbuf ?*mut opaque,
	flags types.int
) types.int {
	fstatat(dirfd, pathname, statbuf, flags)
}

/// Changes permissions of `pathname` to `mode`.
$[fn.abi(c), link.name]
export fn chmod(pathname ?[*]u8, mode types.uint) types.int {
	if pathname == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall2(nr.CHMOD, (pathname cast [*]u8) cast u64, mode cast u64)
	)
}

/// Changes permissions of open file `fd` to `mode`.
$[fn.abi(c), link.name]
export fn fchmod(fd types.int, mode types.uint) types.int {
	sys.linux.ret.signed(sys.linux.syscall2(nr.FCHMOD, fd cast u64, mode cast u64))
}

/// Changes permissions of `pathname` relative to `dirfd`.
$[fn.abi(c), link.name]
export fn fchmodat(
	dirfd types.int,
	pathname ?[*]u8,
	mode types.uint,
	flags types.int
) types.int {
	if pathname == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall4(
			nr.FCHMODAT,
			dirfd cast u64,
			(pathname cast [*]u8) cast u64,
			mode cast u64,
			flags cast u64
		)
	)
}

/// Creates directory `pathname` with `mode`.
$[fn.abi(c), link.name]
export fn mkdir(pathname ?[*]u8, mode types.uint) types.int {
	if pathname == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall2(nr.MKDIR, (pathname cast [*]u8) cast u64, mode cast u64)
	)
}

/// Creates directory `pathname` relative to `dirfd`.
$[fn.abi(c), link.name]
export fn mkdirat(dirfd types.int, pathname ?[*]u8, mode types.uint) types.int {
	if pathname == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall3(
			nr.MKDIRAT, dirfd cast u64, (pathname cast [*]u8) cast u64, mode cast u64
		)
	)
}

/// Creates a filesystem node at `pathname` with `mode` and device `dev`.
$[fn.abi(c), link.name]
export fn mknod(pathname ?[*]u8, mode types.uint, dev types.ulong) types.int {
	if pathname == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall3(nr.MKNOD, (pathname cast [*]u8) cast u64, mode cast u64, dev cast u64)
	)
}

/// Creates a filesystem node at `pathname` relative to `dirfd`.
$[fn.abi(c), link.name]
export fn mknodat(
	dirfd types.int,
	pathname ?[*]u8,
	mode types.uint,
	dev types.ulong
) types.int {
	if pathname == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall4(
			nr.MKNODAT,
			dirfd cast u64,
			(pathname cast [*]u8) cast u64,
			mode cast u64,
			dev cast u64
		)
	)
}

/// Creates a FIFO special file at `pathname` with `mode`.
$[fn.abi(c), link.name]
export fn mkfifo(pathname ?[*]u8, mode types.uint) types.int {
	mknod(pathname, (mode & 0xfff) | S_IFIFO, 0)
}

/// Creates a FIFO special file at `pathname` relative to `dirfd`.
$[fn.abi(c), link.name]
export fn mkfifoat(dirfd types.int, pathname ?[*]u8, mode types.uint) types.int {
	mknodat(dirfd, pathname, (mode & 0xfff) | S_IFIFO, 0)
}

/// Sets the file mode creation mask to `mask & 0777`, returning the previous mask.
$[fn.abi(c), link.name]
export fn umask(mask types.uint) types.uint {
	sys.linux.syscall1(nr.UMASK, (mask & 0x1ff) cast u64) cast _
}

/// Updates file timestamps of open descriptor `fd` with nanosecond precision.
$[fn.abi(c), link.name]
export fn futimens(fd types.int, times ?*opaque) types.int {
	let tp = if times == null { 0 } else { (times cast *opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall4(nr.UTIMENSAT, fd cast u64, 0, tp, 0))
}

/// Updates file timestamps of `pathname` relative to `dirfd` with nanosecond precision.
$[fn.abi(c), link.name]
export fn utimensat(
	dirfd types.int,
	pathname ?[*]u8,
	times ?*opaque,
	flags types.int
) types.int {
	let pp = if pathname == null { 0 } else { (pathname cast [*]u8) cast u64 };
	let tp = if times == null { 0 } else { (times cast *opaque) cast u64 };
	sys.linux.ret.signed(
		sys.linux.syscall4(nr.UTIMENSAT, dirfd cast u64, pp, tp, flags cast u64)
	)
}
