mod std.os.mem;
import "./errno.sl";
import "std/err.sl";
import "std/os/sys/syscall.sl";

/// Memory protection flags for `mmap` and `mprotect`.
pub mod prot {
	pub export const let NONE u32 = 0x0;
	pub export const let READ u32 = 0x1;
	pub export const let WRITE u32 = 0x2;
	pub export const let EXEC u32 = 0x4;
}

/// Memory mapping flags for `mmap`.
pub mod map {
	pub export const let SHARED u32 = 0x01;
	pub export const let PRIVATE u32 = 0x02;
	pub export const let FIXED u32 = 0x10;
	pub export const let ANONYMOUS u32 = 0x20;
}

/// Remapping flags for `mremap`.
pub mod mremap_flag {
	pub export const let MAYMOVE u32 = 0x1;
	pub export const let FIXED u32 = 0x2;
}

/// Memory advice constants for `madvise`.
pub mod madv {
	pub export const let NORMAL u32 = 0;
	pub export const let WILLNEED u32 = 3;
	pub export const let DONTNEED u32 = 4;
	pub export const let FREE u32 = 8;
}

/// Maps memory pages via Linux `mmap`.
pub export fn mmap(
	addr ?*mut u8,
	length usize,
	protection u32,
	flags u32,
	fd isize,
	offset usize
) std.err.Result<*mut u8, std.err.Code> {
	if length == 0 {
		return .Err(.InvalidArgument);
	}
	let raw = std.os.sys.syscall.call6(
		std.os.sys.syscall.nr.MMAP,
		addr cast usize,
		length,
		protection cast usize,
		flags cast usize,
		fd cast usize,
		offset
	);
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	let ptr ?*mut u8 = raw cast ?*mut u8;
	if ptr == null {
		return .Err(.CannotAllocateMemory);
	}
	.Ok(ptr)
}

/// Unmaps memory pages via Linux `munmap`.
pub export fn munmap(ptr *u8, length usize) std.err.Code {
	if length == 0 {
		return .Success;
	}
	let raw = std.os.sys.syscall.call2(
		std.os.sys.syscall.nr.MUNMAP,
		ptr cast usize,
		length
	);
	std.os.errno.decode(raw)
}

/// Resizes or moves an existing mapping via Linux `mremap`.
pub export fn mremap(
	old_addr *mut u8,
	old_size usize,
	new_size usize,
	flags u32
) std.err.Result<*mut u8, std.err.Code> {
	if old_size == 0 || new_size == 0 {
		return .Err(.InvalidArgument);
	}
	let raw = std.os.sys.syscall.call4(
		std.os.sys.syscall.nr.MREMAP,
		old_addr cast usize,
		old_size,
		new_size,
		flags cast usize
	);
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	let ptr ?*mut u8 = raw cast ?*mut u8;
	if ptr == null {
		return .Err(.CannotAllocateMemory);
	}
	.Ok(ptr)
}

/// Changes protection flags on a page range via Linux `mprotect`.
pub export fn mprotect(addr *mut u8, length usize, protection u32) std.err.Code {
	if length == 0 {
		return .Success;
	}
	let raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.MPROTECT,
		addr cast usize,
		length,
		protection cast usize
	);
	std.os.errno.decode(raw)
}

/// Advises the kernel about memory usage patterns via Linux `madvise`.
pub export fn madvise(addr *mut u8, length usize, advice u32) std.err.Code {
	if length == 0 {
		return .Success;
	}
	let raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.MADVISE,
		addr cast usize,
		length,
		advice cast usize
	);
	std.os.errno.decode(raw)
}

/// Allocates `size` bytes of anonymous read/write memory via `mmap`.
pub export fn alloc(size usize) ?*mut u8 {
	match mmap(
		null,
		size,
		prot.READ | prot.WRITE,
		map.PRIVATE | map.ANONYMOUS,
		-1,
		0
	) {
		.Ok(p) => p,
		.Err(_) => null
	}
}

/// Releases `size` bytes previously mapped at `ptr`.
pub export fn free(ptr *u8, size usize) {
	let _ = munmap(ptr, size);
}
