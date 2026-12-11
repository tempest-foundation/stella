mod tests.arch;
import "harness.sl";
import "std/arch/sync.sl";
import "std/err.sl";
import "std/os/errno.sl";
import "std/os/fs.sl";
import "std/os/io.sl";
import "std/os/mem.sl";
import "std/os/proc.sl";

/// Runs tests for the Linux OS and architecture syscall layer.
pub fn run(s *mut tests.harness.Suite) {
	// Errno boundary & gap verification.
	s.check(!std.os.errno.is_err(0), "errno: 0 is not error");
	s.check(!std.os.errno.is_err(0 -% 4096), "errno: -4096 is not error");
	s.check(std.os.errno.is_err(0 -% 4095), "errno: -4095 is error");
	s.check(std.os.errno.is_err(0 -% 1), "errno: -1 is error");
	s.check(
		std.os.errno.decode(0 -% 4) == .InterruptedSystemCall,
		"errno: EINTR (4)"
	);
	s.check(
		std.os.errno.to_code(40) == .TooManyLevelsOfSymbolicLinks,
		"errno: ELOOP (40)"
	);
	s.check(std.os.errno.to_code(41) == .Unknown, "errno: gap 41 -> Unknown");
	s.check(
		std.os.errno.to_code(42) == .NoMessageOfDesiredType,
		"errno: ENOMSG (42)"
	);
	s.check(std.os.errno.to_code(57) == .InvalidSlot, "errno: EBADSLT (57)");
	s.check(std.os.errno.to_code(58) == .Unknown, "errno: gap 58 -> Unknown");
	s.check(
		std.os.errno.to_code(59) == .BadFontFileFormat,
		"errno: EBFONT (59)"
	);
	s.check(
		std.os.errno.to_code(88) == .SocketOperationOnNonSocket,
		"errno: ENOTSOCK (88)"
	);
	s.check(
		std.os.errno.to_code(98) == .AddressAlreadyInUse,
		"errno: EADDRINUSE (98)"
	);
	s.check(
		std.os.errno.to_code(104) == .ConnectionResetByPeer,
		"errno: ECONNRESET (104)"
	);
	s.check(
		std.os.errno.to_code(110) == .ConnectionTimedOut,
		"errno: ETIMEDOUT (110)"
	);
	s.check(
		std.os.errno.to_code(111) == .ConnectionRefused,
		"errno: ECONNREFUSED (111)"
	);
	s.check(
		std.os.errno.to_code(115) == .OperationNowInProgress,
		"errno: EINPROGRESS (115)"
	);
	s.check(
		std.os.errno.to_code(132) == .OperationNotPossibleDueToRfKill,
		"errno: ERFKILL (132)"
	);
	s.check(
		std.os.errno.to_code(133) == .MemoryPageHasHardwareError,
		"errno: EHWPOISON (133)"
	);
	s.check(
		std.os.errno.from_code(.ConnectionRefused) == 111,
		"errno: from_code(ConnectionRefused) == 111"
	);
	s.check(
		std.os.errno.from_code(.AddressAlreadyInUse) == 98,
		"errno: from_code(AddressAlreadyInUse) == 98"
	);

	// StatBuf & filesystem stat_path.
	match std.os.fs.stat_path(c"/", true) {
		.Ok(info) => s.check(info.kind == .Directory, "fs: stat_path('/') is Directory"),
		.Err(_) => s.check(false, "fs: stat_path('/') succeeded")
	}

	// Memory syscalls: mmap -> write -> mremap -> mprotect -> munmap.
	match std.os.mem.mmap(
		null,
		4096,
		std.os.mem.prot.READ | std.os.mem.prot.WRITE,
		std.os.mem.map.PRIVATE | std.os.mem.map.ANONYMOUS,
		-1,
		0
	) {
		.Ok(p) => {
			let bytes = p cast [*]mut u8;
			bytes[0] = 0xAB;
			bytes[4095] = 0xCD;
			match std.os.mem.mremap(
				p,
				4096,
				8192,
				std.os.mem.mremap_flag.MAYMOVE
			) {
				.Ok(p2) => {
					let b2 = p2 cast [*]mut u8;
					s.check(
						b2[0] == 0xAB && b2[4095] == 0xCD && b2[8191] == 0,
						"mem: mremap preserves content and zeroes extension"
					);
					let pc = std.os.mem.mprotect(p2, 8192, std.os.mem.prot.READ);
					s.check(pc == .Success, "mem: mprotect READ succeeds");
					let uc = std.os.mem.munmap(p2, 8192);
					s.check(uc == .Success, "mem: munmap succeeds");
				}
				.Err(_) => {
					let _ = std.os.mem.munmap(p, 4096);
					s.check(false, "mem: mremap succeeded");
				}
			}
		}
		.Err(_) => s.check(false, "mem: mmap succeeded")
	}

	// Pipe & I/O syscalls.
	let mut fds [2]i32 = [-1, -1];
	let pcode = std.os.io.pipe(&fds);
	s.check(pcode == .Success && fds[0] >= 0 && fds[1] >= 0, "io: pipe succeeds");
	if pcode == .Success {
		let msg = "hello-os";
		let mut rbuf [16]u8;
		match std.os.io.write(fds[1] cast isize, msg.ptr, msg.len) {
			.Ok(w) => s.check(w == msg.len, "io: pipe write full length"),
			.Err(_) => s.check(false, "io: pipe write succeeded")
		}
		match std.os.io.read(fds[0] cast isize, rbuf[..].ptr, rbuf.len) {
			.Ok(r) => s.check(
				r == msg.len && rbuf[0] == 'h' && rbuf[7] == 's',
				"io: pipe read matches written bytes"
			),
			.Err(_) => s.check(false, "io: pipe read succeeded")
		}
		s.check(std.os.io.close(fds[0] cast isize) == .Success, "io: close read fd");
		s.check(std.os.io.close(fds[1] cast isize) == .Success, "io: close write fd");
	}

	// OS entropy via getrandom.
	let mut entropy [32]u8;
	for let mut i usize = 0; i < 32; i += 1 {
		entropy[i] = 0;
	}
	match std.os.io.getrandom(entropy[..].ptr, entropy.len, 0) {
		.Ok(n) => {
			let mut any_nonzero = false;
			for let mut i usize = 0; i < n; i += 1 {
				if entropy[i] != 0 {
					any_nonzero = true;
				}
			}
			s.check(n == 32 && any_nonzero, "io: getrandom returns 32 non-zero bytes");
		}
		.Err(_) => s.check(false, "io: getrandom succeeded")
	}

	// Proc & sync primitives.
	s.check(std.os.proc.getpid() > 0, "proc: getpid > 0");
	s.check(std.os.proc.gettid() > 0, "proc: gettid > 0");
	std.arch.sync.relax();
	s.check(true, "sync: relax executes");
}
