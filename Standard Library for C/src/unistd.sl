mod unistd;
import "errno.sl";
import "std/arch/io.sl";
import "std/err.sl";
import "std/proc.sl";
import "stdlib/env.sl";
import "sys/linux.sl";
import "time/clock.sl";
import "types.sl";

mod nr {
	pub const let LSEEK u64 = 8;
	pub const let IOCTL u64 = 16;
	pub const let ACCESS u64 = 21;
	pub const let DUP u64 = 32;
	pub const let DUP2 u64 = 33;
	pub const let GETPID u64 = 39;
	pub const let EXECVE u64 = 59;
	pub const let FSYNC u64 = 74;
	pub const let FDATASYNC u64 = 75;
	pub const let TRUNCATE u64 = 76;
	pub const let FTRUNCATE u64 = 77;
	pub const let GETCWD u64 = 79;
	pub const let CHDIR u64 = 80;
	pub const let FCHDIR u64 = 81;
	pub const let RMDIR u64 = 84;
	pub const let UNLINK u64 = 87;
	pub const let READLINK u64 = 89;
	pub const let GETUID u64 = 102;
	pub const let GETGID u64 = 104;
	pub const let GETEUID u64 = 107;
	pub const let GETEGID u64 = 108;
	pub const let GETPPID u64 = 110;
	pub const let GETPGRP u64 = 111;
	pub const let SETSID u64 = 112;
	pub const let GETPGID u64 = 121;
	pub const let GETSID u64 = 124;
	pub const let SYNC u64 = 162;
	pub const let DUP3 u64 = 292;
	pub const let PIPE2 u64 = 293;
}

const let TCGETS u64 = 0x5401;

const let ENOENT types.int = 2;

const let EACCES types.int = 13;

const let EFAULT types.int = 14;

const let ENOTDIR types.int = 20;

const let ENAMETOOLONG types.int = 36;

fn set_errno_from_code(code std.err.Code) types.int {
	let ep = errno.__errno_location();
	let raw = code cast u8;
	*ep = raw cast _;
	-1
}

/// Reads up to `count` bytes from file descriptor `fd` into `buf`.
$[fn.abi(c), link.name]
export fn read(fd types.int, buf *mut opaque, count types.size_t) types.ssize_t {
	if fd < 0 {
		return set_errno_from_code(.BadFileDescriptor) cast _;
	}
	match std.arch.io.read(fd cast _, buf cast _, count) {
		.Ok(n) => n cast _,
		.Err(code) => set_errno_from_code(code) cast _
	}
}

/// Writes up to `count` bytes from `buf` to file descriptor `fd`.
$[fn.abi(c), link.name]
export fn write(fd types.int, buf *opaque, count types.size_t) types.ssize_t {
	if fd < 0 {
		return set_errno_from_code(.BadFileDescriptor) cast _;
	}
	match std.arch.io.write(fd cast _, buf cast _, count) {
		.Ok(n) => n cast _,
		.Err(code) => set_errno_from_code(code) cast _
	}
}

/// Closes file descriptor `fd`.
$[fn.abi(c), link.name]
export fn close(fd types.int) types.int {
	if fd < 0 {
		return set_errno_from_code(.BadFileDescriptor);
	}
	let code = std.arch.io.close(fd cast _);
	if code == .Success {
		return 0;
	}
	set_errno_from_code(code)
}

/// Terminates the calling process immediately with `status`.
$[fn.abi(c), link.name]
export fn _exit(status types.int) {
	std.proc.exit(status cast _);
}

/// Repositions the read/write file offset of `fd`.
$[fn.abi(c), link.name]
export fn lseek(fd types.int, offset types.long, whence types.int) types.long {
	sys.linux.ret.word(
		sys.linux.syscall3(nr.LSEEK, fd cast u64, offset cast u64, whence cast u64)
	) cast _
}

/// Duplicates an existing file descriptor `oldfd`.
$[fn.abi(c), link.name]
export fn dup(oldfd types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall1(nr.DUP, oldfd cast u64))
}

/// Duplicates `oldfd` onto `newfd`.
$[fn.abi(c), link.name]
export fn dup2(oldfd types.int, newfd types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall2(nr.DUP2, oldfd cast u64, newfd cast u64))
}

/// Duplicates `oldfd` onto `newfd` with `flags`.
$[fn.abi(c), link.name]
export fn dup3(oldfd types.int, newfd types.int, flags types.int) types.int {
	sys.linux.ret.signed(
		sys.linux.syscall3(nr.DUP3, oldfd cast u64, newfd cast u64, flags cast u64)
	)
}

/// Synchronizes a file's in-core state with storage device.
$[fn.abi(c), link.name]
export fn fsync(fd types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall1(nr.FSYNC, fd cast u64))
}

/// Synchronizes a file's in-core data with storage device.
$[fn.abi(c), link.name]
export fn fdatasync(fd types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall1(nr.FDATASYNC, fd cast u64))
}

/// Commits all filesystem caches to disk.
$[fn.abi(c), link.name]
export fn sync() {
	let _ = sys.linux.syscall0(nr.SYNC);
}

/// Truncates the file at `path` to `length` bytes.
$[fn.abi(c), link.name]
export fn truncate(path ?[*]u8, length types.long) types.int {
	if path == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall2(nr.TRUNCATE, (path cast [*]u8) cast u64, length cast u64)
	)
}

/// Truncates the open file `fd` to `length` bytes.
$[fn.abi(c), link.name]
export fn ftruncate(fd types.int, length types.long) types.int {
	sys.linux.ret.signed(sys.linux.syscall2(nr.FTRUNCATE, fd cast u64, length cast u64))
}

/// Changes the current working directory to `path`.
$[fn.abi(c), link.name]
export fn chdir(path ?[*]u8) types.int {
	if path == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(sys.linux.syscall1(nr.CHDIR, (path cast [*]u8) cast u64))
}

/// Changes the current working directory to open directory `fd`.
$[fn.abi(c), link.name]
export fn fchdir(fd types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall1(nr.FCHDIR, fd cast u64))
}

/// Removes an empty directory `pathname`.
$[fn.abi(c), link.name]
export fn rmdir(pathname ?[*]u8) types.int {
	if pathname == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(sys.linux.syscall1(nr.RMDIR, (pathname cast [*]u8) cast u64))
}

/// Deletes a name and possibly the file it refers to.
$[fn.abi(c), link.name]
export fn unlink(pathname ?[*]u8) types.int {
	if pathname == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(sys.linux.syscall1(nr.UNLINK, (pathname cast [*]u8) cast u64))
}

/// Tests whether file descriptor `fd` refers to a terminal.
$[fn.abi(c), link.name]
export fn isatty(fd types.int) types.int {
	let mut term [64]u8 = [
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
	];
	let res = sys.linux.syscall3(nr.IOCTL, fd cast u64, TCGETS, (&term[0]) cast u64);
	if res == 0 {
		return 1;
	}
	*errno.__errno_location() = (-res) cast _;
	0
}

/// Returns the process ID of the calling process.
$[fn.abi(c), link.name]
export fn getpid() types.int { sys.linux.syscall0(nr.GETPID) cast _ }

/// Returns the parent process ID of the calling process.
$[fn.abi(c), link.name]
export fn getppid() types.int { sys.linux.syscall0(nr.GETPPID) cast _ }

/// Returns the real user ID of the calling process.
$[fn.abi(c), link.name]
export fn getuid() types.uint { sys.linux.syscall0(nr.GETUID) cast _ }

/// Returns the effective user ID of the calling process.
$[fn.abi(c), link.name]
export fn geteuid() types.uint { sys.linux.syscall0(nr.GETEUID) cast _ }

/// Returns the real group ID of the calling process.
$[fn.abi(c), link.name]
export fn getgid() types.uint { sys.linux.syscall0(nr.GETGID) cast _ }

/// Returns the effective group ID of the calling process.
$[fn.abi(c), link.name]
export fn getegid() types.uint { sys.linux.syscall0(nr.GETEGID) cast _ }

/// Returns the process group ID of process `pid`.
$[fn.abi(c), link.name]
export fn getpgid(pid types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall1(nr.GETPGID, pid cast u64))
}

/// Returns the process group ID of the calling process.
$[fn.abi(c), link.name]
export fn getpgrp() types.int { sys.linux.syscall0(nr.GETPGRP) cast _ }

/// Creates a new session if the calling process is not a process group leader.
$[fn.abi(c), link.name]
export fn setsid() types.int { sys.linux.ret.signed(sys.linux.syscall0(nr.SETSID)) }

/// Returns the session ID of process `pid`.
$[fn.abi(c), link.name]
export fn getsid(pid types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall1(nr.GETSID, pid cast u64))
}

/// Creates a unidirectional data channel (pipe) and stores the file descriptors in `pipefd`.
$[fn.abi(c), link.name]
export fn pipe(pipefd ?[*]mut types.int) types.int {
	if pipefd == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall2(nr.PIPE2, (pipefd cast [*]mut types.int) cast u64, 0)
	)
}

/// Creates a child process by duplicating the calling process.
$[fn.abi(c), link.name]
export fn fork() types.int {
	sys.linux.ret.signed(std.proc.fork())
}

/// Replaces the current process image with `pathname`, passing `argv` and `envp`.
$[fn.abi(c), link.name]
export fn execve(pathname ?[*]u8, argv ?[*]?[*]u8, envp ?[*]?[*]u8) types.int {
	if pathname == null || argv == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	let envp_val u64 = if envp == null { 0 } else { (envp cast [*]?[*]u8) cast u64 };
	sys.linux.ret.signed(
		sys.linux.syscall3(
			nr.EXECVE,
			(pathname cast [*]u8) cast u64,
			(argv cast [*]?[*]u8) cast u64,
			envp_val
		)
	)
}

/// Replaces the current process image with `pathname`, passing `argv` and `environ`.
$[fn.abi(c), link.name]
export fn execv(pathname ?[*]u8, argv ?[*]?[*]u8) types.int {
	execve(pathname, argv, stdlib.env.environ)
}

/// Executes `file` (searching `PATH` if `file` contains no `/`) with `argv` and `environ`.
$[fn.abi(c), link.name]
export fn execvp(file ?[*]u8, argv ?[*]?[*]u8) types.int {
	if file == null || argv == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	let fptr = file cast [*]u8;
	let mut flen usize = 0;
	let mut has_slash = false;
	for fptr[flen] != 0; flen += 1 {
		if fptr[flen] == ('/' cast u8) {
			has_slash = true;
		}
	}
	if flen == 0 {
		*errno.__errno_location() = ENOENT;
		return -1;
	}
	if has_slash {
		return execve(file, argv, stdlib.env.environ);
	}
	let path_opt = stdlib.env.getenv(c"PATH");
	let mut pptr [*]u8 = c"/bin:/usr/bin";
	if path_opt != null {
		pptr = path_opt cast [*]u8;
	}
	let mut cand [4096]u8;
	let mut start usize = 0;
	let mut saw_eacces = false;
	for {
		let mut end = start;
		for pptr[end] != 0 && pptr[end] != (':' cast u8); end += 1 {}
		let seg_len = end - start;
		let prefix_len = if seg_len == 0 { 1 } else { seg_len };
		if prefix_len + 1 + flen < 4096 {
			if seg_len == 0 {
				cand[0] = '.' cast u8;
			} else {
				for let mut i usize = 0; i < seg_len; i += 1 {
					cand[i] = pptr[start + i];
				}
			}
			cand[prefix_len] = '/' cast u8;
			for let mut i usize = 0; i < flen; i += 1 {
				cand[prefix_len + 1 + i] = fptr[i];
			}
			cand[prefix_len + 1 + flen] = 0;
			let _ = execve((&cand[0]) cast ?[*]u8, argv, stdlib.env.environ);
			let err = *errno.__errno_location();
			if err == EACCES {
				saw_eacces = true;
			} else if err != ENOENT && err != ENOTDIR {
				return -1;
			}
		} else {
			*errno.__errno_location() = ENAMETOOLONG;
		}
		if pptr[end] == 0 {
			break;
		}
		start = end + 1;
	}
	if saw_eacces {
		*errno.__errno_location() = EACCES;
	} else {
		*errno.__errno_location() = ENOENT;
	}
	-1
}

/// Suspends execution for at least `usec` microseconds.
$[fn.abi(c), link.name]
export fn usleep(usec types.uint) types.int {
	let mut req time.clock.Timespec;
	req.tv_sec = (usec / 1000000) cast _;
	req.tv_nsec = ((usec % 1000000) * 1000) cast _;
	time.clock.nanosleep(&req, null)
}

/// Repositions the read/write file offset of `fd` (LFS64 alias).
$[fn.abi(c), link.name]
export fn lseek64(fd types.int, offset types.long, whence types.int) types.long {
	lseek(fd, offset, whence)
}

/// Truncates the open file `fd` to `length` bytes (LFS64 alias).
$[fn.abi(c), link.name]
export fn ftruncate64(fd types.int, length types.long) types.int {
	ftruncate(fd, length)
}

/// Checks calling process's permissions for `pathname`.
$[fn.abi(c), link.name]
export fn access(pathname ?[*]u8, mode types.int) types.int {
	if pathname == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall2(nr.ACCESS, (pathname cast [*]u8) cast u64, mode cast u64)
	)
}

/// Reads the target of symbolic link `pathname` into `buf`.
$[fn.abi(c), link.name]
export fn readlink(
	pathname ?[*]u8,
	buf ?[*]mut u8,
	bufsiz types.size_t
) types.ssize_t {
	if pathname == null || buf == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.word(
		sys.linux.syscall3(
			nr.READLINK,
			(pathname cast [*]u8) cast u64,
			(buf cast [*]mut u8) cast u64,
			bufsiz cast u64
		)
	) cast _
}

/// Copies the absolute pathname of the current working directory into `buf`.
$[fn.abi(c), link.name]
export fn getcwd(buf ?[*]mut u8, size types.size_t) ?[*]mut u8 {
	if buf == null || size == 0 {
		*errno.__errno_location() = EFAULT;
		return null;
	}
	let r = sys.linux.syscall2(nr.GETCWD, (buf cast [*]mut u8) cast u64, size cast u64);
	if r < 0 {
		*errno.__errno_location() = (-r) cast _;
		return null;
	}
	buf
}
