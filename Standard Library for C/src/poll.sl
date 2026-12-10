mod poll;
import "./sys/linux.sl";
import "./types.sl";

mod nr {
	pub const let POLL u64 = 7;
	pub const let PPOLL u64 = 271;
}

/// Waits for events on a set of file descriptors `fds`.
$[fn.abi(c), link.name]
export fn poll(fds ?*mut opaque, nfds types.ulong, timeout types.int) types.int {
	let fp = if fds == null { 0 } else { (fds cast *mut opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall3(nr.POLL, fp, nfds cast u64, timeout cast u64))
}

/// Waits for events on `fds` with nanosecond timeout `tmo_p` and signal mask `sigmask`.
$[fn.abi(c), link.name]
export fn ppoll(
	fds ?*mut opaque,
	nfds types.ulong,
	tmo_p ?*opaque,
	sigmask ?*opaque
) types.int {
	let fp = if fds == null { 0 } else { (fds cast *mut opaque) cast u64 };
	let tp = if tmo_p == null { 0 } else { (tmo_p cast *opaque) cast u64 };
	let sp = if sigmask == null { 0 } else { (sigmask cast *opaque) cast u64 };
	let sigsz u64 = if sigmask == null { 0 } else { 8 };
	sys.linux.ret.signed(sys.linux.syscall5(nr.PPOLL, fp, nfds cast u64, tp, sp, sigsz))
}
