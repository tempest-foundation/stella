mod stdlib.proc;
import "../errno.sl";
import "../sys/linux.sl";
import "../sys/wait.sl";
import "../types.sl";
import "./env.sl";
import "std/proc.sl";

mod nr {
	pub const let ACCESS u64 = 21;
	pub const let EXECVE u64 = 59;
}

const let X_OK u64 = 1;

const let EINTR types.int = 4;

const let MAX_ATEXIT usize = 32;

let mut g_atexit_fns [32]?*opaque;
let mut g_atexit_count usize = 0;
let mut g_quick_exit_fns [32]?*opaque;
let mut g_quick_exit_count usize = 0;

fn run_handlers(list *mut [32]?*opaque, count *mut usize) {
	for *count > 0 {
		*count -= 1;
		let cb = (*list)[*count];
		if cb != null {
			let f = cb cast $[fn.abi(c)] fn();
			f();
		}
	}
}

/// Registers a function to be called at normal process termination.
$[fn.abi(c), link.name]
export fn atexit(func ?*opaque) types.int {
	if func == null || g_atexit_count >= MAX_ATEXIT {
		return -1;
	}
	g_atexit_fns[g_atexit_count] = func;
	g_atexit_count += 1;
	0
}

/// Registers a function to be called at `quick_exit`.
$[fn.abi(c), link.name]
export fn at_quick_exit(func ?*opaque) types.int {
	if func == null || g_quick_exit_count >= MAX_ATEXIT {
		return -1;
	}
	g_quick_exit_fns[g_quick_exit_count] = func;
	g_quick_exit_count += 1;
	0
}

/// Terminates the calling process normally, running `atexit` handlers.
$[fn.abi(c), link.name]
export fn exit(status types.int) {
	run_handlers(&g_atexit_fns, &g_atexit_count);
	std.proc.exit(status cast _);
}

/// Terminates the calling process quickly, running `at_quick_exit` handlers.
$[fn.abi(c), link.name]
export fn quick_exit(status types.int) {
	run_handlers(&g_quick_exit_fns, &g_quick_exit_count);
	std.proc.exit(status cast _);
}

/// Terminates the calling process immediately with `status`.
$[fn.abi(c), link.name]
export fn _Exit(status types.int) {
	std.proc.exit(status cast _);
}

/// Abnormally terminates the calling process.
$[fn.abi(c), link.name]
export fn abort() {
	std.proc.abort();
}

/// Executes `command` via `/bin/sh -c` and returns its termination status.
$[fn.abi(c), link.name]
export fn system(command ?[*]u8) types.int {
	if command == null {
		let ok = sys.linux.syscall2(nr.ACCESS, (c"/bin/sh") cast u64, X_OK);
		return if ok == 0 { 1 } else { 0 };
	}
	let pid = std.proc.fork();
	if pid < 0 {
		*errno.__errno_location() = (-pid) cast _;
		return -1;
	}
	if pid == 0 {
		let mut argv [4]?[*]u8 = [
			(c"sh") cast ?[*]u8,
			(c"-c") cast ?[*]u8,
			command,
			null
		];
		let env_opt = stdlib.env.environ;
		let env_u64 u64 = if env_opt == null { 0 } else { (env_opt cast [*]?[*]u8) cast u64 };
		let _ = sys.linux.syscall3(
			nr.EXECVE,
			(c"/bin/sh") cast u64,
			(&argv[0]) cast u64,
			env_u64
		);
		std.proc.exit(127);
	}
	let mut status types.int = 0;
	for {
		let w = sys.wait.wait4(pid cast _, &status, 0, null);
		if w >= 0 {
			return status;
		}
		if *errno.__errno_location() != EINTR {
			return -1;
		}
	}
	-1
}
