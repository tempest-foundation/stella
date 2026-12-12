mod tests.debug;
import "harness.sl";
import "std/debug.sl";
import "std/io/dir.sl";
import "std/io/file.sl";
import "std/os/io.sl";
import "std/os/proc.sl";
import "std/str.sl";

fn bump(counter *mut i32) i32 {
	*counter += 1;
	*counter
}

fn contains(haystack []u8, needle []u8) bool {
	if needle.len == 0 {
		return true;
	}
	if haystack.len < needle.len {
		return false;
	}
	for let mut i usize = 0; i + needle.len <= haystack.len; i += 1 {
		if std.str.eq(haystack[i..(i + needle.len)], needle) {
			return true;
		}
	}
	false
}

fn run_abort_case(
	s *mut tests.harness.Suite,
	child_fn fn(),
	expected_msg []u8,
	label []u8
) {
	let path = c"/tmp/stella_debug_test_stderr.log";
	let _ = std.io.dir.remove(path);
	let pid = std.os.proc.fork();
	if pid == 0 {
		let _ = std.os.io.close(2);
		let flags = ((std.io.file.OpenFlags.Write cast u32)
			| (std.io.file.OpenFlags.Create cast u32)
			| (std.io.file.OpenFlags.Truncate cast u32)) cast std.io.file.OpenFlags;
		match std.io.file.open(path, flags, 0o600) {
			.Ok(_) => {}
			.Err(_) => std.os.proc.exit(2)
		}
		child_fn();
		std.os.proc.exit(0);
	}
	let rc = std.os.proc.wait.pid(pid);
	let mut buf [512]u8;
	let mut total usize = 0;
	match std.io.file.open(path, .Read, 0) {
		.Ok(mut f) => {
			match f.read(buf[..]) {
				.Ok(n) => {
					total = n;
				}
				.Err(_) => {}
			}
			let _ = f.close();
		}
		.Err(_) => {}
	}
	let _ = std.io.dir.remove(path);
	let msg = buf[0..total];
	s.check(rc == 134 && contains(msg, expected_msg), label);
}

mod cases {
	pub fn cond() {
		let x i32 = 10;
		std.debug.assert!(x + 1 == 99);
	}

	pub fn eq() {
		let x i32 = 10;
		std.debug.assert_eq!(x, 99);
	}

	pub fn ne() {
		let x i32 = 10;
		std.debug.assert_ne!(x, 10);
	}

	pub fn panic() {
		std.debug.panic!("boom");
	}
}

/// Runs unit tests for `std.debug` assertions, panic, and `#DEBUG` gating.
pub fn run(s *mut tests.harness.Suite) {
	// Passing assertions and single evaluation of operands.
	let mut hits i32 = 0;
	std.debug.assert!(bump(&hits) == 1);
	s.check(hits == 1, "debug: assert! evaluates condition once");

	std.debug.assert_eq!(bump(&hits), 2);
	s.check(hits == 2, "debug: assert_eq! evaluates lhs once");

	std.debug.assert_ne!(bump(&hits), 99);
	s.check(hits == 3, "debug: assert_ne! evaluates lhs once");

	// Debug-only assertions do not abort when #DEBUG is not set.
	std.debug.only.assert!(false);
	std.debug.only.assert_eq!(1, 2);
	std.debug.only.assert_ne!(5, 5);
	s.check(true, "debug: only.* disabled when #DEBUG is off");

	// Failing assertions print stringified expressions and abort with SIGABRT.
	run_abort_case(
		s,
		cases.cond,
		"Assertion failed: x + 1 == 99",
		"debug: assert! failure output + SIGABRT"
	);
	run_abort_case(
		s,
		cases.eq,
		"Assertion failed: x == 99",
		"debug: assert_eq! failure output + SIGABRT"
	);
	run_abort_case(
		s,
		cases.ne,
		"Assertion failed: x != 10",
		"debug: assert_ne! failure output + SIGABRT"
	);
	run_abort_case(
		s,
		cases.panic,
		"Panic: boom",
		"debug: panic! output + SIGABRT"
	);
}
