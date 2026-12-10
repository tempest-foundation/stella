mod sys.resource;
import "../errno.sl";
import "../types.sl";
import "./linux.sl";

mod nr {
	pub const let GETRLIMIT u64 = 97;
	pub const let GETRUSAGE u64 = 98;
	pub const let GETPRIORITY u64 = 140;
	pub const let SETPRIORITY u64 = 141;
	pub const let SETRLIMIT u64 = 160;
}

/// Gets resource limits for `resource`.
$[fn.abi(c), link.name]
export fn getrlimit(resource types.int, rlim ?*mut opaque) types.int {
	let p = if rlim == null { 0 } else { (rlim cast *mut opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall2(nr.GETRLIMIT, resource cast u64, p))
}

/// Sets resource limits for `resource`.
$[fn.abi(c), link.name]
export fn setrlimit(resource types.int, rlim ?*opaque) types.int {
	let p = if rlim == null { 0 } else { (rlim cast *opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall2(nr.SETRLIMIT, resource cast u64, p))
}

/// Gets resource usage measures for `who`.
$[fn.abi(c), link.name]
export fn getrusage(who types.int, usage ?*mut opaque) types.int {
	let p = if usage == null { 0 } else { (usage cast *mut opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall2(nr.GETRUSAGE, who cast u64, p))
}

/// Gets scheduling priority for `which` and `who`.
$[fn.abi(c), link.name]
export fn getpriority(which types.int, who types.uint) types.int {
	let r = sys.linux.syscall2(nr.GETPRIORITY, which cast u64, who cast u64);
	if r < 0 {
		*errno.__errno_location() = (-r) cast _;
		return -1;
	}
	20 - (r cast types.int)
}

/// Sets scheduling priority for `which` and `who`.
$[fn.abi(c), link.name]
export fn setpriority(which types.int, who types.uint, prio types.int) types.int {
	sys.linux.ret.signed(
		sys.linux.syscall3(nr.SETPRIORITY, which cast u64, who cast u64, prio cast u64)
	)
}
