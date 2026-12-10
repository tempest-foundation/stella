mod sys.select;
import "../types.sl";
import "./linux.sl";

mod nr {
	pub const let PSELECT6 u64 = 270;
}

/// Monitors multiple file descriptors for I/O readiness with nanosecond timeout.
$[fn.abi(c), link.name]
export fn pselect(
	nfds types.int,
	readfds ?*mut opaque,
	writefds ?*mut opaque,
	exceptfds ?*mut opaque,
	timeout ?*opaque,
	sigmask ?*opaque
) types.int {
	let r = if readfds == null { 0 } else { (readfds cast *mut opaque) cast u64 };
	let w = if writefds == null { 0 } else { (writefds cast *mut opaque) cast u64 };
	let e = if exceptfds == null { 0 } else { (exceptfds cast *mut opaque) cast u64 };
	let t = if timeout == null { 0 } else { (timeout cast *opaque) cast u64 };
	let s = if sigmask == null { 0 } else { (sigmask cast *opaque) cast u64 };
	let mut sigpack [2]u64 = [s, 8];
	sys.linux.ret.signed(
		sys.linux.syscall6(nr.PSELECT6, nfds cast u64, r, w, e, t, (&sigpack[0]) cast u64)
	)
}
