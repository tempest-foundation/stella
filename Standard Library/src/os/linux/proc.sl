mod std.os.proc;
import "./errno.sl";
import "std/err.sl";
import "std/os/sys/syscall.sl";

const let SIGABRT usize = 6;

const let SIG_UNBLOCK usize = 1;

const let SIGSET_SIZE usize = 8;

/// Kernel `struct sigaction` layout on 64-bit Linux.
$[mem.repr(c), mem.layout(32, 8)]
pub struct SigAction {
	pub handler usize,
	pub flags usize,
	pub restorer usize,
	pub mask u64
}

fn portable_error(raw usize) isize {
	-(std.os.errno.decode(raw) cast isize)
}

/// Terminates all threads in the current process with `code`.
pub export fn exit(code u8) never {
	let _ = std.os.sys.syscall.call1(std.os.sys.syscall.nr.EXIT_GROUP, code cast usize);
	@rt.trap();
}

/// Returns the process identifier (PID) of the current process.
$opt.inline
pub export fn getpid() usize {
	std.os.sys.syscall.call0(std.os.sys.syscall.nr.GETPID)
}

/// Returns the thread identifier (TID) of the calling thread.
$opt.inline
pub export fn gettid() usize {
	std.os.sys.syscall.call0(std.os.sys.syscall.nr.GETTID)
}

/// Sends signal `sig` to thread `tid` in process `pid`.
pub export fn tgkill(pid usize, tid usize, sig usize) std.err.Code {
	let raw = std.os.sys.syscall.call3(std.os.sys.syscall.nr.TGKILL, pid, tid, sig);
	std.os.errno.decode(raw)
}

/// Updates the calling thread's blocked signal mask via `rt_sigprocmask`.
pub export fn sigprocmask(how usize, set ?*u64, oldset ?*mut u64) std.err.Code {
	let raw = std.os.sys.syscall.call4(
		std.os.sys.syscall.nr.RT_SIGPROCMASK,
		how,
		set cast usize,
		oldset cast usize,
		SIGSET_SIZE
	);
	std.os.errno.decode(raw)
}

/// Installs a signal disposition via `rt_sigaction`.
pub export fn sigaction(
	sig usize,
	act ?*SigAction,
	oldact ?*mut SigAction
) std.err.Code {
	let raw = std.os.sys.syscall.call4(
		std.os.sys.syscall.nr.RT_SIGACTION,
		sig,
		act cast usize,
		oldact cast usize,
		SIGSET_SIZE
	);
	std.os.errno.decode(raw)
}

/// Resets and unblocks `SIGABRT`, raises `SIGABRT` on the current thread, and traps on return.
pub export fn abort() never {
	let dfl SigAction = .{
		handler = 0,
		flags = 0,
		restorer = 0,
		mask = 0
	};
	let _ = sigaction(SIGABRT, &dfl, null);
	let mask u64 = (1 cast u64) << ((SIGABRT - 1) cast u64);
	let _ = sigprocmask(SIG_UNBLOCK, &mask, null);
	let _ = tgkill(getpid(), gettid(), SIGABRT);
	@rt.trap();
}

/// Creates a child process using the architecture's Linux fork/clone syscall.
pub export fn fork() isize {
	let raw = std.os.sys.syscall.fork_raw();
	if std.os.errno.is_err(raw) {
		return portable_error(raw);
	}
	raw cast isize
}

/// Replaces the current process image via Linux `execve`.
pub export fn execve(
	path [*]u8,
	arguments [*]?[*]u8,
	environment ?[*]?[*]u8
) std.err.Code {
	let raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.EXECVE,
		path cast usize,
		arguments cast usize,
		environment cast usize
	);
	std.os.errno.decode(raw)
}

/// Waits for a child process via Linux `wait4`, retrying on `EINTR`.
pub export fn wait4(
	pid isize,
	status ?*mut u32,
	options u32
) std.err.Result<isize, std.err.Code> {
	let mut raw = std.os.sys.syscall.call4(
		std.os.sys.syscall.nr.WAIT4,
		pid cast usize,
		status cast usize,
		options cast usize,
		0
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call4(
			std.os.sys.syscall.nr.WAIT4,
			pid cast usize,
			status cast usize,
			options cast usize,
			0
		);
	}
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	.Ok(raw cast isize)
}

/// Process waiting helpers.
pub mod wait {
	fn collect(target isize, out_pid ?*mut isize) isize {
		let mut status u32 = 0;
		let waited = match wait4(target, &status, 0) {
			.Ok(p) => p,
			.Err(e) => return -(e cast isize)
		};
		if out_pid != null {
			*out_pid = waited;
		}
		if (status & 0x7f) == 0 {
			return ((status >> 8) & 0xff) cast isize;
		}
		(128 + (status & 0x7f)) cast isize
	}

	/// Waits for child process `child` to exit and returns its status or negative `Code`.
	pub export fn pid(child isize) isize {
		if child <= 0 {
			return -(std.err.Code.InvalidArgument cast isize);
		}
		collect(child, null)
	}

	/// Waits for any child process to exit and optionally writes its PID to `out_pid`.
	pub export fn any(out_pid ?*mut isize) isize {
		collect(-1, out_pid)
	}
}

/// Process spawning helpers with explicit environment arrays.
pub mod env {
	/// Forks a child process and executes `program` with `arguments` and `environment`.
	pub export fn spawn(
		program [*]u8,
		arguments [*]?[*]u8,
		environment ?[*]?[*]u8
	) isize {
		let child = fork();
		if child < 0 {
			return child;
		}
		if child == 0 {
			let _ = execve(program, arguments, environment);
			exit(127);
		}
		child
	}

	/// Spawns `program` with `arguments` and `environment` and waits for it to finish.
	pub export fn exec(
		program [*]u8,
		arguments [*]?[*]u8,
		environment ?[*]?[*]u8
	) isize {
		let child = spawn(program, arguments, environment);
		if child < 0 {
			return child;
		}
		wait.pid(child)
	}
}

/// Runs `command` through `/bin/sh -c` and waits for completion.
pub export fn shell(command [*]u8) isize {
	let shell_path = c"/bin/sh";
	let mut argv [4]?[*]u8;
	argv[0] = shell_path;
	argv[1] = c"-c";
	argv[2] = command;
	argv[3] = null;
	let child = fork();
	if child < 0 {
		return child;
	}
	if child == 0 {
		let _ = execve(shell_path, argv[..].ptr, null);
		exit(127);
	}
	wait.pid(child)
}
