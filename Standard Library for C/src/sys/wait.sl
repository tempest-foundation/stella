mod sys.wait;
import "../types.sl";
import "./linux.sl";

mod nr {
	pub const let WAIT4 u64 = 61;
	pub const let WAITID u64 = 247;
}

/// Waits for state changes in a child of the calling process.
$[fn.abi(c), link.name]
pub export fn wait4(
	pid types.int,
	wstatus ?*mut types.int,
	options types.int,
	rusage ?*mut opaque
) types.int {
	let ws = if wstatus == null { 0 } else { (wstatus cast *mut types.int) cast u64 };
	let ru = if rusage == null { 0 } else { (rusage cast *mut opaque) cast u64 };
	sys.linux.ret.signed(
		sys.linux.syscall4(nr.WAIT4, pid cast u64, ws, options cast u64, ru)
	)
}

/// Waits for a specific child process `pid`.
$[fn.abi(c), link.name]
export fn waitpid(pid types.int, wstatus ?*mut types.int, options types.int) types.int {
	wait4(pid, wstatus, options, null)
}

/// Waits for any child process.
$[fn.abi(c), link.name]
export fn wait(wstatus ?*mut types.int) types.int {
	wait4(-1, wstatus, 0, null)
}

/// Waits for child process state changes using `idtype` and `id`.
$[fn.abi(c), link.name]
export fn waitid(
	idtype types.int,
	id types.uint,
	infop ?*mut opaque,
	options types.int
) types.int {
	let ip = if infop == null { 0 } else { (infop cast *mut opaque) cast u64 };
	sys.linux.ret.signed(
		sys.linux.syscall4(nr.WAITID, idtype cast u64, id cast u64, ip, options cast u64)
	)
}
