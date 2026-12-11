mod std.proc;
import "std/arch/proc.sl";
import "std/collections.sl";
import "std/env.sl";
import "std/err.sl";
import "std/io/dir.sl";
import "std/io/file.sl";
import "std/io/fs.sl";
import "std/io/out.sl";
import "std/mem.sl";

/// Terminates the process with the supplied exit code.
pub export fn exit(code u8) {
	std.arch.proc.exit(code);
}

/// Abnormally terminates the process.
pub export fn abort() never {
	std.arch.proc.abort();
}

/// Abnormally terminates the process with a panic message and source location.
pub export fn panic(msg []u8, file []u8, line usize, func []u8) never {
	std.io.eprint!("panic: {}\n  --> {}:{}\n   in {}\n", msg, file, line, func);
	@rt.trap();
}

/// Terminates the process on an unrecoverable panic.
pub macro panic(msg []u8) never {
	std.proc.panic(msg, @src.file(), @src.line(), @src.fn());
}

mod run {
	pub fn exact(program [*]u8, argv [*]?[*]u8, async bool) isize {
		let mut alloc = std.mem.page.Allocator.init();
		let mut raw = std.collections.Vector<u8, std.mem.page.Allocator>.init(&alloc);
		let mut ptrs = std.collections.Vector<?[*]u8, std.mem.page.Allocator>.init(&alloc);
		defer raw.deinit();
		defer ptrs.deinit();

		let mut has_env = false;
		match std.io.file.open(c"/proc/self/environ", .Read, 0) {
			.Ok(mut f) => {
				let mut chunk [4096]u8;
				for {
					match f.read(chunk[..]) {
						.Ok(n) => {
							if n == 0 {
								break;
							}
							let _ = raw.extend_from_slice(chunk[0..n]);
						}
						.Err(e) => {
							if e == .InterruptedSystemCall {
								continue;
							}
							break;
						}
					}
				}
				let _ = f.close();
				let buf = raw.as_mut_slice();
				let mut start usize = 0;
				for let mut i usize = 0; i < buf.len; i += 1 {
					if buf[i] == 0 {
						if i > start {
							let _ = ptrs.push((&buf[start]) cast [*]u8);
						}
						start = i + 1;
					}
				}
				if ptrs.len() > 0 {
					let _ = ptrs.push(null);
					has_env = true;
				}
			}
			.Err(_) => {}
		}
		let mut envp ?[*]?[*]u8 = null;
		if has_env {
			envp = ptrs.as_slice().ptr;
		}
		if async {
			return std.arch.proc.env.spawn(program, argv, envp);
		}
		std.arch.proc.env.exec(program, argv, envp)
	}

	pub fn in_path(program []u8, argv [*]?[*]u8, async bool) isize {
		if program.len == 0 {
			return -(std.err.Code.InvalidArgument cast isize);
		}
		let mut has_slash = false;
		for let mut i usize = 0; i < program.len; i += 1 {
			if program[i] == ('/' cast u8) {
				has_slash = true;
				break;
			}
		}
		if has_slash {
			let mut cbuf [4096]u8;
			if program.len >= 4096 {
				return -(std.err.Code.FileNameTooLong cast isize);
			}
			std.mem.copy(cbuf[..].ptr, program.ptr, program.len);
			cbuf[program.len] = 0;
			return exact(cbuf[..].ptr, argv, async);
		}
		let mut path_buf [4096]u8;
		let mut path_val []u8 = "";
		match std.env.get("PATH", path_buf[0..4096]) {
			.Some(v) => path_val = v,
			.None => return -(std.err.Code.NoSuchFileOrDirectory cast isize)
		}
		let mut cand [4096]u8;
		let mut start usize = 0;
		for start <= path_val.len {
			let mut end = start;
			for end < path_val.len && path_val[end] != (':' cast u8) {
				end += 1;
			}
			let seg_len = end - start;
			let total usize = (if seg_len == 0 { 1 } else { seg_len }) + 1 + program.len;
			if total < 4096 {
				let mut pos usize = 0;
				if seg_len == 0 {
					cand[0] = '.' cast u8;
					pos = 1;
				} else {
					std.mem.copy(cand[..].ptr, path_val[start..end].ptr, seg_len);
					pos = seg_len;
				}
				cand[pos] = '/' cast u8;
				pos += 1;
				std.mem.copy(cand[pos..].ptr, program.ptr, program.len);
				cand[pos + program.len] = 0;
				match std.io.dir.stat(cand[..].ptr, true) {
					.Ok(info) => {
						if info.kind == .Regular {
							return exact(cand[..].ptr, argv, async);
						}
					}
					.Err(_) => {}
				}
			}
			start = end + 1;
		}
		-(std.err.Code.NoSuchFileOrDirectory cast isize)
	}
}

/// Creates a child process, returning `0` in the child and the child PID in the parent.
pub export fn fork() isize {
	std.arch.proc.fork()
}

/// Spawns `program` with `argv` (NULL-terminated), returning the child PID.
pub export fn spawn(program [*]u8, argv [*]?[*]u8) isize {
	run.exact(program, argv, true)
}

/// Waits for child processes.
pub mod wait {
	/// Waits for child `child` and returns its exit status.
	pub export fn pid(child isize) isize {
		std.arch.proc.wait.pid(child)
	}

	/// Waits for any child process and returns its exit status, storing its PID in `out_pid`.
	pub export fn any(out_pid *mut isize) isize {
		std.arch.proc.wait.any(out_pid)
	}
}

/// Executes `program` with `argv` (NULL-terminated), inheriting the parent environment.
pub export fn exec(program [*]u8, argv [*]?[*]u8) isize {
	run.exact(program, argv, false)
}

/// PATH-searching process execution helpers.
pub mod in_path {
	/// Spawns `program` (searching `PATH` if `program` contains no `/`) with `argv`.
	pub export fn spawn(program []u8, argv [*]?[*]u8) isize {
		run.in_path(program, argv, true)
	}

	/// Executes `program` (searching `PATH` if `program` contains no `/`) with `argv`.
	pub export fn exec(program []u8, argv [*]?[*]u8) isize {
		run.in_path(program, argv, false)
	}
}

/// Runs `command` through `/bin/sh -c` and returns its exit status.
/// Returns a negative `std.err.Code` value if the process could not be started
/// or its status could not be collected. The shell starts with an empty
/// environment; if it is terminated by a signal, the result is 128 plus the
/// signal number.
pub export fn shell(command [*]u8) isize {
	std.arch.proc.shell(command)
}
