mod sched;
import "./sys/linux.sl";
import "./types.sl";

mod nr {
	pub mod sched {
		pub const let YIELD u64 = 24;
		pub const let SETPARAM u64 = 142;
		pub const let GETPARAM u64 = 143;
		pub const let SETSCHEDULER u64 = 144;
		pub const let GETSCHEDULER u64 = 145;
		pub mod get_priority {
			pub const let MAX u64 = 146;
			pub const let MIN u64 = 147;
		}
		pub const let RR_GET_INTERVAL u64 = 148;
	}
}

/// Yields the processor to another runnable thread.
$[fn.abi(c), link.name]
export fn sched_yield() types.int {
	sys.linux.ret.signed(sys.linux.syscall0(nr.sched.YIELD))
}

/// Sets the scheduling policy and parameters for `pid`.
$[fn.abi(c), link.name]
export fn sched_setscheduler(pid types.int, policy types.int, param ?*opaque) types.int {
	let pp = if param == null { 0 } else { (param cast *opaque) cast u64 };
	sys.linux.ret.signed(
		sys.linux.syscall3(nr.sched.SETSCHEDULER, pid cast u64, policy cast u64, pp)
	)
}

/// Returns the scheduling policy for `pid`.
$[fn.abi(c), link.name]
export fn sched_getscheduler(pid types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall1(nr.sched.GETSCHEDULER, pid cast u64))
}

/// Sets the scheduling parameters for `pid`.
$[fn.abi(c), link.name]
export fn sched_setparam(pid types.int, param ?*opaque) types.int {
	let pp = if param == null { 0 } else { (param cast *opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall2(nr.sched.SETPARAM, pid cast u64, pp))
}

/// Retrieves the scheduling parameters for `pid`.
$[fn.abi(c), link.name]
export fn sched_getparam(pid types.int, param ?*mut opaque) types.int {
	let pp = if param == null { 0 } else { (param cast *mut opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall2(nr.sched.GETPARAM, pid cast u64, pp))
}

/// Returns the maximum priority value for `policy`.
$[fn.abi(c), link.name]
export fn sched_get_priority_max(policy types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall1(nr.sched.get_priority.MAX, policy cast u64))
}

/// Returns the minimum priority value for `policy`.
$[fn.abi(c), link.name]
export fn sched_get_priority_min(policy types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall1(nr.sched.get_priority.MIN, policy cast u64))
}

/// Retrieves the round-robin time quantum for `pid`.
$[fn.abi(c), link.name]
export fn sched_rr_get_interval(pid types.int, tp ?*mut opaque) types.int {
	let p = if tp == null { 0 } else { (tp cast *mut opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall2(nr.sched.RR_GET_INTERVAL, pid cast u64, p))
}
