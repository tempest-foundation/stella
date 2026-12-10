mod sys.mman;
import "../errno.sl";
import "../types.sl";
import "./linux.sl";

mod nr {
	pub const let OPEN u64 = 2;
	pub const let MMAP u64 = 9;
	pub const let MPROTECT u64 = 10;
	pub const let MUNMAP u64 = 11;
	pub const let MREMAP u64 = 25;
	pub const let MSYNC u64 = 26;
	pub const let MADVISE u64 = 28;
	pub const let UNLINK u64 = 87;
	pub const let MLOCK u64 = 149;
	pub const let MUNLOCK u64 = 150;
	pub const let MLOCKALL u64 = 151;
	pub const let MUNLOCKALL u64 = 152;
}

const let EINVAL types.int = 22;

const let ENAMETOOLONG types.int = 36;

const let MREMAP_FIXED types.int = 2;

fn map_failed() ?*mut opaque {
	(~0 cast usize) cast ?*mut opaque
}

/// Maps `length` bytes starting at `offset` from `fd` into memory.
$[fn.abi(c), link.name]
export fn mmap(
	addr ?*mut opaque,
	length types.size_t,
	prot types.int,
	flags types.int,
	fd types.int,
	offset types.long
) ?*mut opaque {
	let a = if addr == null { 0 } else { (addr cast *mut opaque) cast u64 };
	let r = sys.linux.syscall6(
		nr.MMAP,
		a,
		length cast u64,
		prot cast u64,
		flags cast u64,
		fd cast u64,
		offset cast u64
	);
	if r < 0 && r >= -4095 {
		*errno.__errno_location() = (-r) cast _;
		return map_failed();
	}
	(r cast usize) cast ?*mut opaque
}

/// Unmaps `length` bytes starting at `addr`.
$[fn.abi(c), link.name]
export fn munmap(addr ?*mut opaque, length types.size_t) types.int {
	let a = if addr == null { 0 } else { (addr cast *mut opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall2(nr.MUNMAP, a, length cast u64))
}

/// Changes memory protection on `[addr, addr + len)`.
$[fn.abi(c), link.name]
export fn mprotect(addr ?*mut opaque, len types.size_t, prot types.int) types.int {
	let a = if addr == null { 0 } else { (addr cast *mut opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall3(nr.MPROTECT, a, len cast u64, prot cast u64))
}

/// Synchronizes a mapped region with its backing file.
$[fn.abi(c), link.name]
export fn msync(addr ?*mut opaque, length types.size_t, flags types.int) types.int {
	let a = if addr == null { 0 } else { (addr cast *mut opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall3(nr.MSYNC, a, length cast u64, flags cast u64))
}

/// Gives advice to the kernel about paging behavior for `[addr, addr + length)`.
$[fn.abi(c), link.name]
export fn madvise(addr ?*mut opaque, length types.size_t, advice types.int) types.int {
	let a = if addr == null { 0 } else { (addr cast *mut opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall3(nr.MADVISE, a, length cast u64, advice cast u64))
}

/// POSIX wrapper for `madvise`, returning `0` or positive `errno`.
$[fn.abi(c), link.name]
export fn posix_madvise(addr ?*mut opaque, len types.size_t, advice types.int) types.int {
	let a = if addr == null { 0 } else { (addr cast *mut opaque) cast u64 };
	let r = sys.linux.syscall3(nr.MADVISE, a, len cast u64, advice cast u64);
	if r < 0 { (-r) cast _ } else { 0 }
}

/// Expands or moves an existing memory mapping.
$[fn.abi(c), link.name]
export fn mremap(
	old_address ?*mut opaque,
	old_size types.size_t,
	new_size types.size_t,
	flags types.int,
	...
) ?*mut opaque {
	let old_a = if old_address == null { 0 } else { (old_address cast *mut opaque) cast u64 };
	let mut new_a u64 = 0;
	if (flags & MREMAP_FIXED) != 0 {
		let mut ap @va.list;
		@va.start(ap);
		new_a = @va.arg(ap, u64);
		@va.end(ap);
	}
	let r = sys.linux.syscall6(
		nr.MREMAP,
		old_a,
		old_size cast u64,
		new_size cast u64,
		flags cast u64,
		new_a,
		0
	);
	if r < 0 && r >= -4095 {
		*errno.__errno_location() = (-r) cast _;
		return map_failed();
	}
	(r cast usize) cast ?*mut opaque
}

/// Locks pages in `[addr, addr + len)` into RAM.
$[fn.abi(c), link.name]
export fn mlock(addr ?*opaque, len types.size_t) types.int {
	let a = if addr == null { 0 } else { (addr cast *opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall2(nr.MLOCK, a, len cast u64))
}

/// Unlocks pages in `[addr, addr + len)` from RAM.
$[fn.abi(c), link.name]
export fn munlock(addr ?*opaque, len types.size_t) types.int {
	let a = if addr == null { 0 } else { (addr cast *opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall2(nr.MUNLOCK, a, len cast u64))
}

/// Locks all pages of the calling process into RAM.
$[fn.abi(c), link.name]
export fn mlockall(flags types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall1(nr.MLOCKALL, flags cast u64))
}

/// Unlocks all pages of the calling process from RAM.
$[fn.abi(c), link.name]
export fn munlockall() types.int {
	sys.linux.ret.signed(sys.linux.syscall0(nr.MUNLOCKALL))
}

fn format_shm_path(name ?[*]u8, out [*]mut u8, cap usize) bool {
	if name == null {
		*errno.__errno_location() = EINVAL;
		return false;
	}
	let mut s = name cast [*]u8;
	for s[0] == '/' { s = s + (1 cast usize); }
	if s[0] == 0 {
		*errno.__errno_location() = EINVAL;
		return false;
	}
	let prefix = "/dev/shm/";
	let mut pos usize = 0;
	for pos < prefix.len {
		out[pos] = prefix[pos];
		pos += 1;
	}
	let mut i usize = 0;
	for s[i] != 0 {
		if pos + 1 >= cap {
			*errno.__errno_location() = ENAMETOOLONG;
			return false;
		}
		out[pos] = s[i];
		pos += 1;
		i += 1;
	}
	out[pos] = 0;
	true
}

/// Creates or opens a POSIX shared memory object `name`.
$[fn.abi(c), link.name]
export fn shm_open(name ?[*]u8, oflag types.int, mode types.uint) types.int {
	let mut path [256]u8;
	if !format_shm_path(name, (&path[0]) cast [*]mut u8, 256) {
		return -1;
	}
	let flags = (oflag | 0x80000) cast u64;
	sys.linux.ret.signed(sys.linux.syscall3(nr.OPEN, (&path[0]) cast u64, flags, mode cast u64))
}

/// Unlinks a POSIX shared memory object `name`.
$[fn.abi(c), link.name]
export fn shm_unlink(name ?[*]u8) types.int {
	let mut path [256]u8;
	if !format_shm_path(name, (&path[0]) cast [*]mut u8, 256) {
		return -1;
	}
	sys.linux.ret.signed(sys.linux.syscall1(nr.UNLINK, (&path[0]) cast u64))
}
