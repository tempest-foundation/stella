mod dirent;
import "errno.sl";
import "std/mem.sl";
import "stdlib/alloc.sl";
import "sys/linux.sl";
import "types.sl";

mod nr {
	pub const let OPEN u64 = 2;
	pub const let CLOSE u64 = 3;
	pub const let LSEEK u64 = 8;
	pub const let GETDENTS64 u64 = 217;
}

mod open_flag {
	pub const let RDONLY types.int = 0;
	pub const let DIRECTORY types.int = 0x10000;
	pub const let CLOEXEC types.int = 0x80000;
}

const let EBADF types.int = 9;

const let ENOMEM types.int = 12;

const let EFAULT types.int = 14;

const let EINVAL types.int = 22;

const let DIR_BUF_SIZE usize = 4096;

/// Directory entry returned by `readdir`.
$mem.repr(c)
pub struct Dirent {
	pub d_ino u64,
	pub d_off i64,
	pub d_reclen u16,
	pub d_type u8,
	pub d_name [256]u8
}

/// Opaque directory stream state.
$mem.repr(c)
pub struct Dir {
	pub fd types.int,
	pub buf_pos usize,
	pub buf_end usize,
	pub buf [4096]u8,
	pub cur Dirent
}

/// Opens a directory stream corresponding to `name`.
$[fn.abi(c), link.name]
export fn opendir(name ?[*]u8) ?*mut Dir {
	if name == null {
		*errno.__errno_location() = EFAULT;
		return null;
	}
	let flags = open_flag.RDONLY | open_flag.DIRECTORY | open_flag.CLOEXEC;
	let fd = sys.linux.ret.signed(
		sys.linux.syscall3(nr.OPEN, (name cast [*]u8) cast u64, flags cast u64, 0)
	);
	if fd < 0 {
		return null;
	}
	let raw = stdlib.alloc.malloc(@of.size(Dir));
	if raw == null {
		let _ = sys.linux.syscall1(nr.CLOSE, fd cast u64);
		*errno.__errno_location() = ENOMEM;
		return null;
	}
	let dir = (raw cast *mut opaque) cast *mut Dir;
	dir.fd = fd;
	dir.buf_pos = 0;
	dir.buf_end = 0;
	dir cast ?*mut Dir
}

/// Opens a directory stream from an already-open directory file descriptor `fd`.
$[fn.abi(c), link.name]
export fn fdopendir(fd types.int) ?*mut Dir {
	if fd < 0 {
		*errno.__errno_location() = EBADF;
		return null;
	}
	let raw = stdlib.alloc.malloc(@of.size(Dir));
	if raw == null {
		*errno.__errno_location() = ENOMEM;
		return null;
	}
	let dir = (raw cast *mut opaque) cast *mut Dir;
	dir.fd = fd;
	dir.buf_pos = 0;
	dir.buf_end = 0;
	dir cast ?*mut Dir
}

/// Reads the next directory entry from `dirp`.
$[fn.abi(c), link.name]
export fn readdir(dirp ?*mut Dir) ?*mut Dirent {
	if dirp == null {
		*errno.__errno_location() = EBADF;
		return null;
	}
	let dir = dirp cast *mut Dir;
	if dir.buf_pos >= dir.buf_end {
		let n = sys.linux.syscall3(
			nr.GETDENTS64,
			dir.fd cast u64,
			(&dir.buf[0]) cast u64,
			DIR_BUF_SIZE cast u64
		);
		if n < 0 {
			*errno.__errno_location() = (-n) cast _;
			return null;
		}
		if n == 0 {
			return null;
		}
		dir.buf_pos = 0;
		dir.buf_end = n cast usize;
	}
	let base = (&dir.buf[dir.buf_pos]) cast [*]u8;
	std.mem.copy((&dir.cur.d_ino) cast [*]mut u8, base, 8);
	std.mem.copy((&dir.cur.d_off) cast [*]mut u8, (&dir.buf[dir.buf_pos + 8]) cast [*]u8, 8);
	std.mem.copy((&dir.cur.d_reclen) cast [*]mut u8, (&dir.buf[dir.buf_pos + 16]) cast [*]u8, 2);
	dir.cur.d_type = base[18];
	let reclen = dir.cur.d_reclen cast usize;
	if reclen < 19 || dir.buf_pos + reclen > dir.buf_end {
		*errno.__errno_location() = EINVAL;
		return null;
	}
	let max_name = reclen - 19;
	let limit = if max_name < 255 { max_name } else { 255 };
	let mut i usize = 0;
	for i < limit && base[19 + i] != 0; i += 1 {
		dir.cur.d_name[i] = base[19 + i];
	}
	dir.cur.d_name[i] = 0;
	dir.buf_pos += reclen;
	(&dir.cur) cast ?*mut Dirent
}

/// Reads the next 64-bit directory entry from `dirp` (LFS64 alias).
$[fn.abi(c), link.name]
export fn readdir64(dirp ?*mut Dir) ?*mut Dirent {
	readdir(dirp)
}

/// Closes the directory stream `dirp` and its underlying file descriptor.
$[fn.abi(c), link.name]
export fn closedir(dirp ?*mut Dir) types.int {
	if dirp == null {
		*errno.__errno_location() = EBADF;
		return -1;
	}
	let dir = dirp cast *mut Dir;
	let fd = dir.fd;
	stdlib.alloc.free(dir cast ?*mut opaque);
	sys.linux.ret.signed(sys.linux.syscall1(nr.CLOSE, fd cast u64))
}

/// Resets the position of directory stream `dirp` to the beginning.
$[fn.abi(c), link.name]
export fn rewinddir(dirp ?*mut Dir) {
	if dirp == null {
		return;
	}
	let dir = dirp cast *mut Dir;
	let _ = sys.linux.syscall3(nr.LSEEK, dir.fd cast u64, 0, 0);
	dir.buf_pos = 0;
	dir.buf_end = 0;
}

/// Returns the file descriptor associated with directory stream `dirp`.
$[fn.abi(c), link.name]
export fn dirfd(dirp ?*mut Dir) types.int {
	if dirp == null {
		*errno.__errno_location() = EINVAL;
		return -1;
	}
	(dirp cast *mut Dir).fd
}
