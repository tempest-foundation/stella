mod tests.rt;
import "harness.sl";
import "std/err.sl";
import "std/start.sl";

/// Runs unit tests for minimal startup metadata (`std.start`), `auxv`, and exit codes.
pub fn run(s *mut tests.harness.Suite) {
	// Process argc/argv captured at startup.
	let argc = std.start.argc();
	let argv = std.start.argv();
	s.check(argc >= 1, "rt: argc >= 1");
	s.check(argv != null, "rt: argv != null");
	if argv != null {
		s.check(argv[0] != null, "rt: argv[0] != null");
		s.check(argv[argc] == null, "rt: argv[argc] == null");
	}

	// Environment vector captured at startup.
	let envp = std.start.envp();
	let envc = std.start.envc();
	s.check(envp != null, "rt: envp != null");
	if envp != null {
		s.check(envp[envc] == null, "rt: envp[envc] == null");
	}

	// Auxiliary vector and AT_PAGESZ.
	let auxv = std.start.auxv();
	s.check(auxv != null, "rt: auxv != null");
	s.check(
		std.start.auxv_get(std.start.auxv_tag.NULL).is_none(),
		"rt: auxv_get(AT_NULL) is None"
	);
	let ps = std.start.page_size();
	s.check(ps >= 4096 && (ps & (ps - 1)) == 0, "rt: page_size is power of two >= 4096");
	match std.start.auxv_get(std.start.auxv_tag.PAGESZ) {
		.Some(at_ps) => s.check(at_ps == ps, "rt: page_size matches AT_PAGESZ"),
		.None => s.check(false, "rt: AT_PAGESZ present in auxv")
	}

	// Exit code conversion helpers.
	s.check(std.start.to_exit_code<u8>(7) == 7, "rt: to_exit_code<u8>");
	s.check(std.start.to_exit_code<i32>(0) == 0, "rt: to_exit_code<i32>(0)");
	s.check(std.start.to_exit_code<i32>(258) == 2, "rt: to_exit_code<i32>(258)");
	s.check(std.start.to_exit_code<std.err.Code>(.Success) == 0, "rt: to_exit_code<Code>(Success)");
	s.check(
		std.start.to_exit_code<std.err.Code>(.InvalidArgument)
			== (std.err.Code.InvalidArgument cast u8),
		"rt: to_exit_code<Code>(Err)"
	);
	let ok_r std.err.Result<(), std.err.Code> = .Ok(());
	let err_r std.err.Result<(), std.err.Code> = .Err(.EndOfFile);
	s.check(
		std.start.to_exit_code(ok_r) == 0,
		"rt: to_exit_code<Result>(Ok)"
	);
	s.check(
		std.start.to_exit_code(err_r) == (std.err.Code.EndOfFile cast u8),
		"rt: to_exit_code<Result>(Err)"
	);
}
