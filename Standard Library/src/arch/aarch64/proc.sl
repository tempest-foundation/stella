mod std.arch.proc;
import "./code.sl";
import "std/err.sl";

mod syscall_number {
	/// Linux syscall number for creating a process or thread.
	pub export const let CLONE u64 = 220;
	/// Linux syscall number for replacing the current process image.
	pub export const let EXECVE u64 = 221;
	/// Linux syscall number for waiting on a child process.
	pub export const let WAIT4 u64 = 260;
	/// Linux syscall number for terminating all process threads.
	pub export const let EXIT_GROUP u64 = 94;
	/// Linux syscall number for retrieving the process identifier.
	pub export const let GETPID u64 = 172;
	/// Linux syscall number for retrieving the thread identifier.
	pub export const let GETTID u64 = 178;
	/// Linux syscall number for sending a signal to a thread.
	pub export const let TGKILL u64 = 131;
}

mod wait {
	/// Linux error value used when a wait operation is interrupted.
	pub export const let INTERRUPTED isize = -4;
}

mod syscall {
	/// Invokes Linux clone with the requested process flags.
	pub export fn clone(flags usize) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.proc.syscall_number.CLONE),
			"{x0}" (flags), "{x1}" (null), "{x2}" (null),
			"{x3}" (null), "{x4}" (null)
			: "memory"
		};
		result
	}

	/// Replaces the process image with the requested program and argument arrays.
	pub export fn execve(path [*]u8, arguments [*]?[*]u8, environment ?[*]?[*]u8) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.proc.syscall_number.EXECVE),
			"{x0}" (path), "{x1}" (arguments),
			"{x2}" (environment)
			: "memory"
		};
		result
	}

	/// Waits for a child process and writes its status when available.
	pub export fn wait4(pid isize, status *mut u32) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.proc.syscall_number.WAIT4),
			"{x0}" (pid), "{x1}" (status), "{x2}" (0),
			"{x3}" (null)
			: "memory"
		};
		result
	}

	/// Terminates all threads in the current process with the supplied code.
	pub export fn exit_group(code u8) {
		asm volatile {
			"svc #0"
			:
			: "{w8}" (std.arch.proc.syscall_number.EXIT_GROUP),
			"{x0}" (code cast usize)
			: "memory"
		};
	}

	/// Returns the process identifier of the current process.
	pub export fn getpid() usize {
		let mut pid usize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (pid)
			: "{w8}" (std.arch.proc.syscall_number.GETPID)
			: "memory"
		};
		pid
	}

	/// Returns the thread identifier of the current thread.
	pub export fn gettid() usize {
		let mut tid usize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (tid)
			: "{w8}" (std.arch.proc.syscall_number.GETTID)
			: "memory"
		};
		tid
	}

	/// Sends a signal to the specified thread in the specified process.
	pub export fn tgkill(pid usize, tid usize, sig isize) isize {
		let mut result isize = 0;
		asm volatile {
			"svc #0"
			: "=x0" (result)
			: "{w8}" (std.arch.proc.syscall_number.TGKILL),
			"{x0}" (pid), "{x1}" (tid), "{x2}" (sig)
			: "memory"
		};
		result
	}
}

fn portable_error(result isize) isize {
	let native = (0 cast isize) - result;
	if native > 255 {
		return -(std.err.Code.Unknown cast isize);
	}
	let backend std.arch.err.Code = (native cast u8) cast _;
	-(std.arch.err.to_portable(backend) cast isize)
}

/// Terminates the process using the Linux exit_group syscall.
pub export fn exit(code u8) {
	std.arch.proc.syscall.exit_group(code);
}

/// Raises SIGABRT for the calling thread, then forces process termination if
/// the signal is blocked or handled.
pub export fn abort() never {
	let pid = std.arch.proc.syscall.getpid();
	let tid = std.arch.proc.syscall.gettid();
	let _ = std.arch.proc.syscall.tgkill(pid, tid, 6);
	std.arch.proc.syscall.exit_group(134);
	for {}
}

/// Creates a child process, returning `0` in the child and the child PID in the parent.
pub export fn fork() isize {
	// 17 = SIGCHLD
	let pid = std.arch.proc.syscall.clone(17);
	if pid < 0 {
		return portable_error(pid);
	}
	pid
}

/// Waits for child processes.
pub mod wait {
	fn collect(target isize, out_pid *mut isize) isize {
		let mut status u32 = 0;
		let mut result = std.arch.proc.syscall.wait4(target, &status);
		for result == std.arch.proc.wait.INTERRUPTED {
			result = std.arch.proc.syscall.wait4(target, &status);
		}
		if result < 0 {
			return portable_error(result);
		}
		*out_pid = result;
		if (status & 127) == 0 {
			return ((status >> 8) & 255) cast isize;
		}
		(128 + (status & 127)) cast isize
	}

	/// Waits for child `child` to finish and returns its exit status.
	pub export fn pid(child isize) isize {
		let mut dummy isize = 0;
		collect(child, &dummy)
	}

	/// Waits for any child process to finish, storing its PID in `out_pid`.
	pub export fn any(out_pid *mut isize) isize {
		collect(-1, out_pid)
	}
}

/// Environment-explicit process execution.
pub mod env {
	/// Spawns `program` with `argv` and `envp` without waiting, returning the child PID.
	pub export fn spawn(program [*]u8, argv [*]?[*]u8, envp ?[*]?[*]u8) isize {
		// 17 = SIGCHLD
		let child = std.arch.proc.syscall.clone(17);
		if child < 0 {
			return portable_error(child);
		}
		if child == 0 {
			let _ = std.arch.proc.syscall.execve(program, argv, envp);
			std.arch.proc.syscall.exit_group(127);
			for {
				// The exit syscall should not return.
			}
		}
		child
	}

	/// Executes `program` with `argv` and `envp` and waits for it to finish.
	pub export fn exec(program [*]u8, argv [*]?[*]u8, envp ?[*]?[*]u8) isize {
		let child = spawn(program, argv, envp);
		if child < 0 {
			return child;
		}
		wait.pid(child)
	}
}

/// Executes `program` with `argv` and waits for it to finish.
pub export fn exec(program [*]u8, argv [*]?[*]u8) isize {
	env.exec(program, argv, null)
}

/// Runs `command` in `/bin/sh` and waits for the shell to finish.
pub export fn shell(command [*]u8) isize {
	let mut arguments [4]?[*]u8;
	arguments[0] = c"sh";
	arguments[1] = c"-c";
	arguments[2] = command;
	arguments[3] = null;
	exec(c"/bin/sh", arguments[..].ptr)
}
