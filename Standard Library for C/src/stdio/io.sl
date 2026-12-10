mod stdio.io;
import "../errno.sl";
import "../stdlib/alloc.sl";
import "../string/err.sl";
import "../sys/linux.sl";
import "../types.sl";
import "./file.sl";

const let EOF types.int = -1;

mod nr {
	pub const let READ u64 = 0;
	pub const let WRITE u64 = 1;
	pub const let LSEEK u64 = 8;
}

const let EINVAL types.int = 22;

/// Unbuffered stream read and write helpers.
pub mod raw {
	pub fn read(f *mut stdio.file.File, dst [*]mut u8, n usize) usize {
		if (f.flags & stdio.file.flag.MEM) != 0 {
			let fbuf = f.buf;
			if fbuf == null || f.buf_pos >= f.buf_len {
				f.flags |= stdio.file.flag.EOF;
				return 0;
			}
			let avail = f.buf_len - f.buf_pos;
			let take = if n < avail { n } else { avail };
			let b = fbuf cast [*]u8;
			let mut i usize = 0;
			for i < take {
				dst[i] = b[f.buf_pos + i];
				i += 1;
			}
			f.buf_pos += take;
			if take < n {
				f.flags |= stdio.file.flag.EOF;
			}
			return take;
		}
		if f.fd < 0 {
			f.flags |= stdio.file.flag.ERR;
			return 0;
		}
		let r = sys.linux.syscall3(nr.READ, f.fd cast u64, dst cast u64, n cast u64);
		if r == 0 {
			f.flags |= stdio.file.flag.EOF;
			return 0;
		}
		if r < 0 {
			*errno.__errno_location() = (-r) cast _;
			f.flags |= stdio.file.flag.ERR;
			return 0;
		}
		r cast usize
	}

	/// Writes up to `n` bytes from `src` to `f` without buffering.
	pub fn write(f *mut stdio.file.File, src [*]u8, n usize) usize {
		if (f.flags & stdio.file.flag.MEM) != 0 {
			let fbuf = f.buf;
			if fbuf == null || f.buf_pos >= f.buf_size {
				f.flags |= stdio.file.flag.ERR;
				return 0;
			}
			let avail = f.buf_size - f.buf_pos;
			let put = if n < avail { n } else { avail };
			let b = fbuf cast [*]mut u8;
			let mut i usize = 0;
			for i < put {
				b[f.buf_pos + i] = src[i];
				i += 1;
			}
			f.buf_pos += put;
			if f.buf_pos > f.buf_len {
				f.buf_len = f.buf_pos;
			}
			return put;
		}
		if f.fd < 0 {
			f.flags |= stdio.file.flag.ERR;
			return 0;
		}
		let mut sent usize = 0;
		for sent < n {
			let r = sys.linux.syscall3(
				nr.WRITE, f.fd cast u64, (src + sent) cast u64, (n - sent) cast u64
			);
			if r < 0 {
				*errno.__errno_location() = (-r) cast _;
				f.flags |= stdio.file.flag.ERR;
				return sent;
			}
			if r == 0 { break; }
			sent += r cast usize;
		}
		sent
	}
}

/// Reads the next character from `stream` as an `unsigned char` cast to `int`, or `EOF`.
$[fn.abi(c), link.name]
pub export fn fgetc(stream ?*mut stdio.file.File) types.int {
	if stream == null { return EOF; }
	let f = stream cast *mut stdio.file.File;
	if f.unget_c >= 0 {
		let c = f.unget_c;
		f.unget_c = -1;
		f.flags &= ~stdio.file.flag.EOF;
		return c;
	}
	let mut ch u8 = 0;
	if raw.read(f, (&ch) cast [*]mut u8, 1) != 1 {
		return EOF;
	}
	ch cast _
}

/// Reads the next character from `stream`.
$[fn.abi(c), link.name]
export fn getc(stream ?*mut stdio.file.File) types.int { fgetc(stream) }

/// Reads the next character from `stream` without locking.
$[fn.abi(c), link.name]
export fn getc_unlocked(stream ?*mut stdio.file.File) types.int { fgetc(stream) }

/// Reads the next character from `stdin`.
$[fn.abi(c), link.name]
export fn getchar() types.int { fgetc(stdio.file.stdin) }

/// Reads the next character from `stdin` without locking.
$[fn.abi(c), link.name]
export fn getchar_unlocked() types.int { fgetc(stdio.file.stdin) }

/// Pushes character `c` back onto `stream`.
$[fn.abi(c), link.name]
pub export fn ungetc(c types.int, stream ?*mut stdio.file.File) types.int {
	if c == EOF || stream == null { return EOF; }
	let f = stream cast *mut stdio.file.File;
	let uc = (c cast u8) cast types.int;
	f.unget_c = uc;
	f.flags &= ~stdio.file.flag.EOF;
	uc
}

/// Reads at most `size - 1` characters from `stream` into `s`, stopping after newline or `EOF`.
$[fn.abi(c), link.name]
export fn fgets(s ?[*]mut u8, size types.int, stream ?*mut stdio.file.File) ?[*]mut u8 {
	if s == null || size <= 0 || stream == null { return null; }
	let dst = s cast [*]mut u8;
	let mut i usize = 0;
	let limit = (size - 1) cast usize;
	for i < limit {
		let c = fgetc(stream);
		if c == EOF {
			if i == 0 { return null; }
			break;
		}
		dst[i] = c cast _;
		i += 1;
		if c == ('\n' cast types.int) {
			break;
		}
	}
	dst[i] = 0;
	s
}

/// Writes character `c` (cast to `u8`) to `stream`.
$[fn.abi(c), link.name]
pub export fn fputc(c types.int, stream ?*mut stdio.file.File) types.int {
	if stream == null { return EOF; }
	let f = stream cast *mut stdio.file.File;
	let ch = c cast u8;
	if raw.write(f, (&ch) cast [*]u8, 1) != 1 {
		return EOF;
	}
	ch cast _
}

/// Writes character `c` to `stream`.
$[fn.abi(c), link.name]
export fn putc(c types.int, stream ?*mut stdio.file.File) types.int { fputc(c, stream) }

/// Writes character `c` to `stream` without locking.
$[fn.abi(c), link.name]
export fn putc_unlocked(c types.int, stream ?*mut stdio.file.File) types.int { fputc(c, stream) }

/// Writes character `c` to `stdout`.
$[fn.abi(c), link.name]
export fn putchar(c types.int) types.int { fputc(c, stdio.file.stdout) }

/// Writes character `c` to `stdout` without locking.
$[fn.abi(c), link.name]
export fn putchar_unlocked(c types.int) types.int { fputc(c, stdio.file.stdout) }

/// Writes NUL-terminated string `s` to `stream`.
$[fn.abi(c), link.name]
export fn fputs(s ?[*]u8, stream ?*mut stdio.file.File) types.int {
	if s == null || stream == null { return EOF; }
	let p = s cast [*]u8;
	let mut len usize = 0;
	for p[len] != 0 { len += 1; }
	let f = stream cast *mut stdio.file.File;
	if raw.write(f, p, len) != len { return EOF; }
	0
}

/// Writes NUL-terminated string `s` and a trailing newline to `stdout`.
$[fn.abi(c), link.name]
export fn puts(s ?[*]u8) types.int {
	if fputs(s, stdio.file.stdout) == EOF { return EOF; }
	if fputc('\n' cast types.int, stdio.file.stdout) == EOF { return EOF; }
	0
}

/// Reads `nmemb` elements of `size` bytes each from `stream` into `ptr`.
$[fn.abi(c), link.name]
export fn fread(
	ptr ?*mut opaque,
	size types.size_t,
	nmemb types.size_t,
	stream ?*mut stdio.file.File
) types.size_t {
	if ptr == null || size == 0 || nmemb == 0 || stream == null { return 0; }
	let f = stream cast *mut stdio.file.File;
	let dst = ptr cast [*]mut u8;
	let total = size * nmemb;
	let mut got usize = 0;
	if f.unget_c >= 0 && total > 0 {
		dst[0] = f.unget_c cast _;
		f.unget_c = -1;
		got = 1;
	}
	for got < total {
		let r = raw.read(f, dst + got, total - got);
		if r == 0 { break; }
		got += r;
	}
	got / size
}

/// Writes `nmemb` elements of `size` bytes each from `ptr` to `stream`.
$[fn.abi(c), link.name]
export fn fwrite(
	ptr ?*opaque,
	size types.size_t,
	nmemb types.size_t,
	stream ?*mut stdio.file.File
) types.size_t {
	if ptr == null || size == 0 || nmemb == 0 || stream == null { return 0; }
	let f = stream cast *mut stdio.file.File;
	let total = size * nmemb;
	let written = raw.write(f, ptr cast [*]u8, total);
	written / size
}

/// Repositions the file offset of `stream` (`off_t`).
$[fn.abi(c), link.name]
export fn fseeko(stream ?*mut stdio.file.File, offset types.long, whence types.int) types.int {
	if stream == null {
		*errno.__errno_location() = EINVAL;
		return -1;
	}
	let f = stream cast *mut stdio.file.File;
	if (f.flags & stdio.file.flag.MEM) != 0 {
		let base isize = if whence == 0 {
			0
		} else if whence == 1 {
			f.buf_pos cast isize
		} else if whence == 2 {
			f.buf_len cast isize
		} else {
			*errno.__errno_location() = EINVAL;
			return -1;
		};
		let next = base + (offset cast isize);
		if next < 0 || (next cast usize) > f.buf_size {
			*errno.__errno_location() = EINVAL;
			return -1;
		}
		f.buf_pos = next cast usize;
		f.unget_c = -1;
		f.flags &= ~stdio.file.flag.EOF;
		return 0;
	}
	if f.fd < 0 {
		*errno.__errno_location() = EINVAL;
		return -1;
	}
	let mut adj = offset;
	if whence == 1 && f.unget_c >= 0 {
		adj -= 1;
	}
	let r = sys.linux.syscall3(nr.LSEEK, f.fd cast u64, adj cast u64, whence cast u64);
	if r < 0 {
		*errno.__errno_location() = (-r) cast _;
		return -1;
	}
	f.unget_c = -1;
	f.flags &= ~stdio.file.flag.EOF;
	0
}

/// Repositions the file offset of `stream` (`long`).
$[fn.abi(c), link.name]
export fn fseek(stream ?*mut stdio.file.File, offset types.long, whence types.int) types.int {
	fseeko(stream, offset, whence)
}

/// Returns the current file offset of `stream` (`off_t`).
$[fn.abi(c), link.name]
export fn ftello(stream ?*mut stdio.file.File) types.long {
	if stream == null {
		*errno.__errno_location() = EINVAL;
		return -1;
	}
	let f = stream cast *mut stdio.file.File;
	if (f.flags & stdio.file.flag.MEM) != 0 {
		return f.buf_pos cast _;
	}
	if f.fd < 0 {
		*errno.__errno_location() = EINVAL;
		return -1;
	}
	let r = sys.linux.syscall3(nr.LSEEK, f.fd cast u64, 0, 1);
	if r < 0 {
		*errno.__errno_location() = (-r) cast _;
		return -1;
	}
	let mut pos = r cast types.long;
	if f.unget_c >= 0 && pos > 0 {
		pos -= 1;
	}
	pos
}

/// Returns the current file offset of `stream` (`long`).
$[fn.abi(c), link.name]
export fn ftell(stream ?*mut stdio.file.File) types.long { ftello(stream) }

/// Resets `stream` position to the beginning and clears errors.
$[fn.abi(c), link.name]
export fn rewind(stream ?*mut stdio.file.File) {
	let _ = fseeko(stream, 0, 0);
	if stream != null {
		let f = stream cast *mut stdio.file.File;
		f.flags &= ~(stdio.file.flag.EOF | stdio.file.flag.ERR);
	}
}

/// Stores the current file position of `stream` in `*pos`.
$[fn.abi(c), link.name]
export fn fgetpos(stream ?*mut stdio.file.File, pos ?*mut types.long) types.int {
	if pos == null {
		*errno.__errno_location() = EINVAL;
		return -1;
	}
	let p = ftello(stream);
	if p < 0 { return -1; }
	*(pos cast *mut types.long) = p;
	0
}

/// Stores the current file position of `stream` in `*pos` (LFS64 alias).
$[fn.abi(c), link.name]
export fn fgetpos64(stream ?*mut stdio.file.File, pos ?*mut types.long) types.int {
	fgetpos(stream, pos)
}

/// Restores the file position of `stream` from `*pos`.
$[fn.abi(c), link.name]
export fn fsetpos(stream ?*mut stdio.file.File, pos ?*types.long) types.int {
	if pos == null {
		*errno.__errno_location() = EINVAL;
		return -1;
	}
	fseeko(stream, *(pos cast *types.long), 0)
}

/// Reads a delimited record up to `delimiter` from `stream`, resizing `*lineptr` as needed.
$[fn.abi(c), link.name]
export fn getdelim(
	lineptr ?*mut ?[*]mut u8,
	n ?*mut types.size_t,
	delimiter types.int,
	stream ?*mut stdio.file.File
) types.ssize_t {
	if lineptr == null || n == null || stream == null {
		*errno.__errno_location() = EINVAL;
		return -1;
	}
	let lp = lineptr cast *mut ?[*]mut u8;
	let np = n cast *mut types.size_t;
	if *lp == null || *np == 0 {
		let init_cap types.size_t = 128;
		let mem = stdlib.alloc.malloc(init_cap);
		if mem == null { return -1; }
		*lp = mem cast ?[*]mut u8;
		*np = init_cap;
	}
	let mut len types.size_t = 0;
	for true {
		let c = fgetc(stream);
		if c == EOF {
			if len == 0 { return -1; }
			break;
		}
		if len + 2 > *np {
			let new_cap = (*np) * 2;
			let new_mem = stdlib.alloc.realloc((*lp) cast ?*mut opaque, new_cap);
			if new_mem == null { return -1; }
			*lp = new_mem cast ?[*]mut u8;
			*np = new_cap;
		}
		let cur_buf = *lp;
		if cur_buf == null { return -1; }
		let buf = cur_buf cast [*]mut u8;
		buf[len] = c cast _;
		len += 1;
		if c == delimiter { break; }
	}
	let cur_buf = *lp;
	if cur_buf == null { return -1; }
	let buf = cur_buf cast [*]mut u8;
	buf[len] = 0;
	len cast _
}

/// Reads an entire line (up to `'\n'`) from `stream`.
$[fn.abi(c), link.name]
export fn getline(
	lineptr ?*mut ?[*]mut u8,
	n ?*mut types.size_t,
	stream ?*mut stdio.file.File
) types.ssize_t {
	getdelim(lineptr, n, '\n' cast types.int, stream)
}

/// Writes an error message corresponding to `errno` to `stderr`.
$[fn.abi(c), link.name]
export fn perror(s ?[*]u8) {
	if s != null {
		let p = s cast [*]u8;
		if p[0] != 0 {
			let _ = fputs(p, stdio.file.stderr);
			let _ = fputs(": ".ptr, stdio.file.stderr);
		}
	}
	let msg = string.err.strerror(*errno.__errno_location());
	let _ = fputs(msg cast [*]u8, stdio.file.stderr);
	let _ = fputc('\n' cast types.int, stdio.file.stderr);
}

/// Sets the file position of `stream` using a 64-bit offset (LFS64 alias).
$[fn.abi(c), link.name]
export fn fseeko64(
	stream ?*mut stdio.file.File,
	offset types.long,
	whence types.int
) types.int {
	fseeko(stream, offset, whence)
}

/// Returns the current file position of `stream` (LFS64 alias).
$[fn.abi(c), link.name]
export fn ftello64(stream ?*mut stdio.file.File) types.long {
	ftello(stream)
}

/// Restores the file position of `stream` from `*pos` (LFS64 alias).
$[fn.abi(c), link.name]
export fn fsetpos64(stream ?*mut stdio.file.File, pos ?*types.long) types.int {
	fsetpos(stream, pos)
}

/// Fortified `fread` wrapper for glibc-compiled shared libraries.
$[fn.abi(c), link.name]
export fn __fread_chk(
	ptr ?*mut opaque,
	ptrlen types.size_t,
	size types.size_t,
	nmemb types.size_t,
	stream ?*mut stdio.file.File
) types.size_t {
	let _ = ptrlen;
	fread(ptr, size, nmemb, stream)
}

/// Fortified `fgets` wrapper for glibc-compiled shared libraries.
$[fn.abi(c), link.name]
export fn __fgets_chk(
	s ?[*]mut u8,
	buf_size types.size_t,
	n types.int,
	stream ?*mut stdio.file.File
) ?[*]mut u8 {
	let _ = buf_size;
	fgets(s, n, stream)
}

/// Internal glibc `getdelim` alias.
$[fn.abi(c), link.name]
export fn __getdelim(
	lineptr ?*mut ?[*]mut u8,
	n ?*mut types.size_t,
	delimiter types.int,
	stream ?*mut stdio.file.File
) types.ssize_t {
	getdelim(lineptr, n, delimiter, stream)
}

/// Internal glibc `__uflow` alias.
$[fn.abi(c), link.name]
export fn __uflow(stream ?*mut stdio.file.File) types.int {
	fgetc(stream)
}
