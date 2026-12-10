mod sys.time;
import "../errno.sl";
import "../types.sl";
import "./linux.sl";

mod nr {
	pub const let GETITIMER u64 = 36;
	pub const let SETITIMER u64 = 38;
	pub const let GETTIMEOFDAY u64 = 96;
	pub const let UTIMES u64 = 235;
}

const let EFAULT types.int = 14;

/// Gets the current wall-clock time (`tv`) and optional timezone (`tz`).
$[fn.abi(c), link.name]
export fn gettimeofday(tv ?*mut opaque, tz ?*mut opaque) types.int {
	let tv_u = if tv == null { 0 } else { (tv cast *mut opaque) cast u64 };
	let tz_u = if tz == null { 0 } else { (tz cast *mut opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall2(nr.GETTIMEOFDAY, tv_u, tz_u))
}

/// Gets the current value of interval timer `which`.
$[fn.abi(c), link.name]
export fn getitimer(which types.int, curr_value ?*mut opaque) types.int {
	let p = if curr_value == null { 0 } else { (curr_value cast *mut opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall2(nr.GETITIMER, which cast u64, p))
}

/// Sets interval timer `which` to `*new_value`, optionally saving `*old_value`.
$[fn.abi(c), link.name]
export fn setitimer(which types.int, new_value ?*opaque, old_value ?*mut opaque) types.int {
	let np = if new_value == null { 0 } else { (new_value cast *opaque) cast u64 };
	let op = if old_value == null { 0 } else { (old_value cast *mut opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall3(nr.SETITIMER, which cast u64, np, op))
}

/// Changes access and modification times of `filename` with microsecond precision.
$[fn.abi(c), link.name]
export fn utimes(filename ?[*]u8, times ?*opaque) types.int {
	if filename == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	let tp = if times == null { 0 } else { (times cast *opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall2(nr.UTIMES, (filename cast [*]u8) cast u64, tp))
}
