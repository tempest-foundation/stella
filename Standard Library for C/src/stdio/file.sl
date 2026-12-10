mod stdio.file;
import "../errno.sl";
import "../stdlib/alloc.sl";
import "../sys/linux.sl";
import "../types.sl";

mod nr {
	pub const let READ u64 = 0;
	pub const let WRITE u64 = 1;
	pub const let OPEN u64 = 2;
	pub const let CLOSE u64 = 3;
	pub const let LSEEK u64 = 8;
	pub const let PIPE u64 = 22;
	pub const let DUP2 u64 = 33;
	pub const let GETPID u64 = 39;
	pub const let FORK u64 = 57;
	pub const let EXECVE u64 = 59;
	pub const let EXIT u64 = 60;
	pub const let WAIT4 u64 = 61;
	pub const let UNLINK u64 = 87;
	pub const let RMDIR u64 = 84;
	pub const let RENAME u64 = 82;
	pub const let RENAMEAT u64 = 264;
}

mod open_mode {
	pub const let RDONLY u64 = 0;
	pub const let WRONLY u64 = 1;
	pub const let RDWR u64 = 2;
	pub const let CREAT u64 = 0x40;
	pub const let EXCL u64 = 0x80;
	pub const let TRUNC u64 = 0x200;
	pub const let APPEND u64 = 0x400;
}

/// File status and mode bitflags.
pub mod flag {
	pub const let READ u32 = 1;
	pub const let WRITE u32 = 2;
	pub const let APPEND u32 = 4;
	pub const let EOF u32 = 8;
	pub const let ERR u32 = 16;
	pub const let MEM u32 = 32;
	pub const let OWN_BUF u32 = 64;
	pub const let PIPE u32 = 128;
}

const let EINVAL types.int = 22;

const let EBADF types.int = 9;

const let EISDIR types.int = 21;

/// C standard I/O stream state.
$mem.repr(c)
pub struct File {
	pub fd types.int,
	pub flags u32,
	pub unget_c types.int,
	pub buf ?[*]mut u8,
	pub buf_size usize,
	pub buf_pos usize,
	pub buf_len usize,
	pub pid types.int
}

let mut g_stdin File = .{
	fd = 0, flags = flag.READ, unget_c = -1,
	buf = null, buf_size = 0, buf_pos = 0, buf_len = 0, pid = -1
};
let mut g_stdout File = .{
	fd = 1, flags = flag.WRITE, unget_c = -1,
	buf = null, buf_size = 0, buf_pos = 0, buf_len = 0, pid = -1
};
let mut g_stderr File = .{
	fd = 2, flags = flag.WRITE, unget_c = -1,
	buf = null, buf_size = 0, buf_pos = 0, buf_len = 0, pid = -1
};

$[link.name]
pub export let mut stdin *mut File = &g_stdin;

$[link.name]
pub export let mut stdout *mut File = &g_stdout;

$[link.name]
pub export let mut stderr *mut File = &g_stderr;

let mut g_tmpnam_buf [64]u8 = [
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
];
let mut g_tmp_seq u32 = 0;

fn parse_mode(mode ?[*]u8, out_oflags *mut u64, out_fflags *mut u32) bool {
	if mode == null { return false; }
	let m = mode cast [*]u8;
	let c0 = m[0];
	let mut plus = false;
	let mut i usize = 1;
	for m[i] != 0 {
		if m[i] == '+' { plus = true; }
		i += 1;
	}
	if c0 == 'r' {
		*out_oflags = if plus { open_mode.RDWR } else { open_mode.RDONLY };
		*out_fflags = if plus { flag.READ | flag.WRITE } else { flag.READ };
		return true;
	}
	if c0 == 'w' {
		*out_oflags = (if plus { open_mode.RDWR } else { open_mode.WRONLY })
			| open_mode.CREAT | open_mode.TRUNC;
		*out_fflags = if plus { flag.READ | flag.WRITE } else { flag.WRITE };
		return true;
	}
	if c0 == 'a' {
		*out_oflags = (if plus { open_mode.RDWR } else { open_mode.WRONLY })
			| open_mode.CREAT | open_mode.APPEND;
		*out_fflags = (if plus { flag.READ | flag.WRITE } else { flag.WRITE })
			| flag.APPEND;
		return true;
	}
	false
}

fn alloc_file(fd types.int, flags u32) ?*mut File {
	let raw = stdlib.alloc.malloc(@of.size(File));
	if raw == null { return null; }
	let f = raw cast *mut File;
	f.fd = fd;
	f.flags = flags;
	f.unget_c = -1;
	f.buf = null;
	f.buf_size = 0;
	f.buf_pos = 0;
	f.buf_len = 0;
	f.pid = -1;
	f
}

/// Associates a `FILE` stream with an existing file descriptor `fd`.
$[fn.abi(c), link.name]
export fn fdopen(fd types.int, mode ?[*]u8) ?*mut File {
	if fd < 0 {
		*errno.__errno_location() = EBADF;
		return null;
	}
	let mut oflags u64 = 0;
	let mut fflags u32 = 0;
	if !parse_mode(mode, &oflags, &fflags) {
		*errno.__errno_location() = EINVAL;
		return null;
	}
	alloc_file(fd, fflags)
}

/// Opens the file at `pathname` with `mode` and returns a `FILE` stream.
$[fn.abi(c), link.name]
export fn fopen(pathname ?[*]u8, mode ?[*]u8) ?*mut File {
	if pathname == null {
		*errno.__errno_location() = EINVAL;
		return null;
	}
	let mut oflags u64 = 0;
	let mut fflags u32 = 0;
	if !parse_mode(mode, &oflags, &fflags) {
		*errno.__errno_location() = EINVAL;
		return null;
	}
	let fd = sys.linux.ret.signed(
		sys.linux.syscall3(nr.OPEN, (pathname cast [*]u8) cast u64, oflags, 0x1b6)
	);
	if fd < 0 { return null; }
	let f = alloc_file(fd, fflags);
	if f == null {
		let _ = sys.linux.syscall1(nr.CLOSE, fd cast u64);
	}
	f
}

/// Reopens `stream` with a new file `pathname` and `mode`.
$[fn.abi(c), link.name]
export fn freopen(pathname ?[*]u8, mode ?[*]u8, stream ?*mut File) ?*mut File {
	if stream == null { return null; }
	let f = stream cast *mut File;
	let mut oflags u64 = 0;
	let mut fflags u32 = 0;
	if !parse_mode(mode, &oflags, &fflags) {
		*errno.__errno_location() = EINVAL;
		return null;
	}
	if pathname == null {
		f.flags = fflags;
		f.unget_c = -1;
		return f;
	}
	if f.fd >= 0 {
		let _ = sys.linux.syscall1(nr.CLOSE, f.fd cast u64);
	}
	let fd = sys.linux.ret.signed(
		sys.linux.syscall3(nr.OPEN, (pathname cast [*]u8) cast u64, oflags, 0x1b6)
	);
	if fd < 0 { return null; }
	f.fd = fd;
	f.flags = fflags;
	f.unget_c = -1;
	f.buf_pos = 0;
	f.buf_len = 0;
	f
}

/// Closes `stream`, releasing its descriptor and any owned buffers.
$[fn.abi(c), link.name]
export fn fclose(stream ?*mut File) types.int {
	if stream == null { return -1; }
	let f = stream cast *mut File;
	let mut ret types.int = 0;
	if f.fd >= 0 && f != stdin && f != stdout && f != stderr {
		ret = sys.linux.ret.signed(sys.linux.syscall1(nr.CLOSE, f.fd cast u64));
	}
	if (f.flags & flag.OWN_BUF) != 0 && f.buf != null {
		stdlib.alloc.free(f.buf cast ?*mut opaque);
	}
	if f != stdin && f != stdout && f != stderr {
		stdlib.alloc.free(f cast ?*mut opaque);
	}
	ret
}

/// Flushes `stream` (or returns 0 when `stream` is null).
$[fn.abi(c), link.name]
export fn fflush(stream ?*mut File) types.int {
	let _ = stream;
	0
}

/// Sets buffering mode for `stream` (no-op for unbuffered direct I/O).
$[fn.abi(c), link.name]
export fn setbuf(stream ?*mut File, buf ?[*]mut u8) {
	let _ = stream;
	let _ = buf;
}

/// Sets buffering mode and buffer size for `stream`.
$[fn.abi(c), link.name]
export fn setvbuf(stream ?*mut File, buf ?[*]mut u8, mode types.int, size types.size_t) types.int {
	let _ = stream;
	let _ = buf;
	let _ = mode;
	let _ = size;
	0
}

/// Returns the underlying file descriptor for `stream`.
$[fn.abi(c), link.name]
export fn fileno(stream ?*mut File) types.int {
	if stream == null {
		*errno.__errno_location() = EBADF;
		return -1;
	}
	let f = stream cast *mut File;
	if f.fd < 0 {
		*errno.__errno_location() = EBADF;
		return -1;
	}
	f.fd
}

/// Clears end-of-file and error indicators for `stream`.
$[fn.abi(c), link.name]
export fn clearerr(stream ?*mut File) {
	if stream == null { return; }
	let f = stream cast *mut File;
	f.flags &= ~(flag.EOF | flag.ERR);
}

/// Tests the end-of-file indicator for `stream`.
$[fn.abi(c), link.name]
export fn feof(stream ?*mut File) types.int {
	if stream == null { return 0; }
	if ((stream cast *mut File).flags & flag.EOF) != 0 { 1 } else { 0 }
}

/// Tests the error indicator for `stream`.
$[fn.abi(c), link.name]
export fn ferror(stream ?*mut File) types.int {
	if stream == null { return 0; }
	if ((stream cast *mut File).flags & flag.ERR) != 0 { 1 } else { 0 }
}

/// Acquires the lock associated with `stream`.
$[fn.abi(c), link.name]
export fn flockfile(stream ?*mut File) { let _ = stream; }

/// Releases the lock associated with `stream`.
$[fn.abi(c), link.name]
export fn funlockfile(stream ?*mut File) { let _ = stream; }

/// Opens a memory buffer `buf` of `size` bytes as a `FILE` stream.
$[fn.abi(c), link.name]
export fn fmemopen(buf ?*mut opaque, size types.size_t, mode ?[*]u8) ?*mut File {
	let mut oflags u64 = 0;
	let mut fflags u32 = 0;
	if !parse_mode(mode, &oflags, &fflags) {
		*errno.__errno_location() = EINVAL;
		return null;
	}
	let f = alloc_file(-1, fflags | flag.MEM);
	if f == null { return null; }
	let fp = f cast *mut File;
	if buf != null {
		fp.buf = buf cast ?[*]mut u8;
	} else if size > 0 {
		let mem = stdlib.alloc.malloc(size);
		if mem == null {
			stdlib.alloc.free(fp cast ?*mut opaque);
			return null;
		}
		fp.buf = mem cast ?[*]mut u8;
		fp.flags |= flag.OWN_BUF;
	}
	fp.buf_size = size;
	fp.buf_pos = 0;
	fp.buf_len = if (fflags & flag.READ) != 0 && (oflags & open_mode.TRUNC) == 0 {
		size
	} else {
		0
	};
	fp
}

fn format_tmp_name(dst [*]mut u8) {
	let prefix = "/tmp/stella_tmp_";
	let mut pos usize = 0;
	for pos < prefix.len {
		dst[pos] = prefix[pos];
		pos += 1;
	}
	g_tmp_seq += 1;
	let pid = sys.linux.syscall0(nr.GETPID) cast u32;
	let val = (pid << 12) ^ g_tmp_seq;
	let hex = "0123456789abcdef";
	let mut shift u32 = 28;
	for true {
		dst[pos] = hex[((val >> shift) & 0xf) cast usize];
		pos += 1;
		if shift == 0 { break; }
		shift -= 4;
	}
	dst[pos] = 0;
}

/// Generates a unique temporary filename.
$[fn.abi(c), link.name]
export fn tmpnam(s ?[*]mut u8) ?[*]mut u8 {
	let dst = if s != null { s cast [*]mut u8 } else { (&g_tmpnam_buf[0]) cast [*]mut u8 };
	format_tmp_name(dst);
	dst cast ?[*]mut u8
}

/// Creates a temporary binary file that is automatically unlinked.
$[fn.abi(c), link.name]
export fn tmpfile() ?*mut File {
	let mut path [64]u8 = [
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
	];
	format_tmp_name((&path[0]) cast [*]mut u8);
	let flags = open_mode.RDWR | open_mode.CREAT | open_mode.EXCL;
	let fd = sys.linux.ret.signed(sys.linux.syscall3(nr.OPEN, (&path[0]) cast u64, flags, 0x180));
	if fd < 0 { return null; }
	let _ = sys.linux.syscall1(nr.UNLINK, (&path[0]) cast u64);
	let f = alloc_file(fd, flag.READ | flag.WRITE);
	if f == null {
		let _ = sys.linux.syscall1(nr.CLOSE, fd cast u64);
	}
	f
}

/// Deletes a file or empty directory at `pathname`.
$[fn.abi(c), link.name]
export fn remove(pathname ?[*]u8) types.int {
	if pathname == null {
		*errno.__errno_location() = EINVAL;
		return -1;
	}
	let p = (pathname cast [*]u8) cast u64;
	let r = sys.linux.syscall1(nr.UNLINK, p);
	if r == -(EISDIR cast isize) {
		return sys.linux.ret.signed(sys.linux.syscall1(nr.RMDIR, p));
	}
	sys.linux.ret.signed(r)
}

/// Renames a file from `oldpath` to `newpath`.
$[fn.abi(c), link.name]
export fn rename(oldpath ?[*]u8, newpath ?[*]u8) types.int {
	if oldpath == null || newpath == null {
		*errno.__errno_location() = EINVAL;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall2(nr.RENAME, (oldpath cast [*]u8) cast u64, (newpath cast [*]u8) cast u64)
	)
}

/// Renames a file relative to directory file descriptors `olddirfd` and `newdirfd`.
$[fn.abi(c), link.name]
export fn renameat(
	olddirfd types.int,
	oldpath ?[*]u8,
	newdirfd types.int,
	newpath ?[*]u8
) types.int {
	if oldpath == null || newpath == null {
		*errno.__errno_location() = EINVAL;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall4(
			nr.RENAMEAT,
			olddirfd cast u64,
			(oldpath cast [*]u8) cast u64,
			newdirfd cast u64,
			(newpath cast [*]u8) cast u64
		)
	)
}

/// Opens a pipe to a shell command `command` in `"r"` or `"w"` mode.
$[fn.abi(c), link.name]
export fn popen(command ?[*]u8, mode ?[*]u8) ?*mut File {
	if command == null || mode == null {
		*errno.__errno_location() = EINVAL;
		return null;
	}
	let m = mode cast [*]u8;
	let is_read = m[0] == 'r';
	let is_write = m[0] == 'w';
	if !is_read && !is_write {
		*errno.__errno_location() = EINVAL;
		return null;
	}
	let mut pfd [2]types.int = [0, 0];
	if sys.linux.ret.signed(sys.linux.syscall1(nr.PIPE, (&pfd[0]) cast u64)) < 0 {
		return null;
	}
	let pid = sys.linux.ret.signed(sys.linux.syscall0(nr.FORK));
	if pid < 0 {
		let _ = sys.linux.syscall1(nr.CLOSE, pfd[0] cast u64);
		let _ = sys.linux.syscall1(nr.CLOSE, pfd[1] cast u64);
		return null;
	}
	if pid == 0 {
		if is_read {
			let _ = sys.linux.syscall1(nr.CLOSE, pfd[0] cast u64);
			let _ = sys.linux.syscall2(nr.DUP2, pfd[1] cast u64, 1);
			let _ = sys.linux.syscall1(nr.CLOSE, pfd[1] cast u64);
		} else {
			let _ = sys.linux.syscall1(nr.CLOSE, pfd[1] cast u64);
			let _ = sys.linux.syscall2(nr.DUP2, pfd[0] cast u64, 0);
			let _ = sys.linux.syscall1(nr.CLOSE, pfd[0] cast u64);
		}
		let sh = "/bin/sh";
		let dash_c = "-c";
		let mut argv [4]?[*]u8 = [
			sh.ptr cast ?[*]u8,
			dash_c.ptr cast ?[*]u8,
			command,
			null
		];
		let _ = sys.linux.syscall3(nr.EXECVE, sh.ptr cast u64, (&argv[0]) cast u64, 0);
		let _ = sys.linux.syscall1(nr.EXIT, 127);
	}
	let parent_fd = if is_read { pfd[0] } else { pfd[1] };
	let close_fd = if is_read { pfd[1] } else { pfd[0] };
	let _ = sys.linux.syscall1(nr.CLOSE, close_fd cast u64);
	let flags = (if is_read { flag.READ } else { flag.WRITE }) | flag.PIPE;
	let f = alloc_file(parent_fd, flags);
	if f == null {
		let _ = sys.linux.syscall1(nr.CLOSE, parent_fd cast u64);
		return null;
	}
	(f cast *mut File).pid = pid;
	f
}

/// Closes a stream opened by `popen` and waits for the child process.
$[fn.abi(c), link.name]
export fn pclose(stream ?*mut File) types.int {
	if stream == null { return -1; }
	let f = stream cast *mut File;
	let pid = f.pid;
	let _ = fclose(f);
	if pid <= 0 { return -1; }
	let mut status types.int = 0;
	let r = sys.linux.ret.signed(
		sys.linux.syscall4(nr.WAIT4, pid cast u64, (&status) cast u64, 0, 0)
	);
	if r < 0 { return -1; }
	status
}

/// Opens the file at `pathname` with `mode` (LFS64 alias).
$[fn.abi(c), link.name]
export fn fopen64(pathname ?[*]u8, mode ?[*]u8) ?*mut File {
	fopen(pathname, mode)
}

/// Reopens `stream` on `pathname` with `mode` (LFS64 alias).
$[fn.abi(c), link.name]
export fn freopen64(
	pathname ?[*]u8,
	mode ?[*]u8,
	stream ?*mut File
) ?*mut File {
	freopen(pathname, mode, stream)
}

/// Creates and opens a temporary binary file (LFS64 alias).
$[fn.abi(c), link.name]
export fn tmpfile64() ?*mut File {
	tmpfile()
}

/// Returns the number of pending output bytes on `stream`.
$[fn.abi(c), link.name]
export fn __fpending(stream ?*mut File) types.size_t {
	if stream == null {
		return 0;
	}
	(stream cast *mut File).buf_pos
}

/// Sets the locking mode of `stream` (no-op stub for glibc-compiled libraries).
$[fn.abi(c), link.name]
export fn __fsetlocking(stream ?*mut File, lock_type types.int) types.int {
	let _ = stream;
	let _ = lock_type;
	0
}

/// Unlocks `stream` (glibc internal alias).
$[fn.abi(c), link.name]
export fn _IO_funlockfile(stream ?*mut File) {
	let _ = stream;
}
