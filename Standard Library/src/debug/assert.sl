mod std.debug;
import "std/io/out.sl";
import "std/proc.sl";

/// Prints a formatted assertion failure to stderr and aborts the process.
$!opt.inline
pub export fn fail(expr []u8, file []u8, line usize, func []u8) never {
	std.io.eprint!("Assertion failed: {} ({}:{} in {})\n", expr, file, line, func);
	std.proc.abort();
}

/// Prints a formatted comparison assertion failure to stderr and aborts the process.
$!opt.inline
pub export fn fail_cmp(
	lhs []u8,
	op []u8,
	rhs []u8,
	file []u8,
	line usize,
	func []u8
) never {
	std.io.eprint!(
		"Assertion failed: {} {} {} ({}:{} in {})\n",
		lhs,
		op,
		rhs,
		file,
		line,
		func
	);
	std.proc.abort();
}

/// Prints a formatted panic message to stderr and aborts the process.
$!opt.inline
pub export fn panic_at(msg []u8, file []u8, line usize, func []u8) never {
	std.io.eprint!("Panic: {} ({}:{} in {})\n", msg, file, line, func);
	std.proc.abort();
}

/// Aborts execution unconditionally with `msg` and the caller's source location.
pub macro panic(msg []u8) never {
	std.debug.panic_at(msg, @src.file(), @src.line(), @src.fn());
}

/// Aborts execution unconditionally if `condition` evaluates to false.
pub macro assert(condition bool) {
	if !condition {
		std.debug.fail(@syn.stringify(condition), @src.file(), @src.line(), @src.fn());
	}
}

/// Aborts execution unconditionally if `lhs != rhs`.
pub macro assert_eq<T>(lhs T, rhs T) {
	if lhs != rhs {
		std.debug.fail_cmp(
			@syn.stringify(lhs),
			"==",
			@syn.stringify(rhs),
			@src.file(),
			@src.line(),
			@src.fn()
		);
	}
}

/// Aborts execution unconditionally if `lhs == rhs`.
pub macro assert_ne<T>(lhs T, rhs T) {
	if lhs == rhs {
		std.debug.fail_cmp(
			@syn.stringify(lhs),
			"!=",
			@syn.stringify(rhs),
			@src.file(),
			@src.line(),
			@src.fn()
		);
	}
}

/// Debug-only assertions gated on `#DEBUG` (`--src.flag=DEBUG`).
pub mod only {
	/// Aborts execution when `#DEBUG` is defined and `condition` evaluates to false.
	pub macro assert(condition bool) {
		const if #DEBUG {
			if !condition {
				std.debug.fail(@syn.stringify(condition), @src.file(), @src.line(), @src.fn());
			}
		}
	}

	/// Aborts execution when `#DEBUG` is defined and `lhs != rhs`.
	pub macro assert_eq<T>(lhs T, rhs T) {
		const if #DEBUG {
			if lhs != rhs {
				std.debug.fail_cmp(
					@syn.stringify(lhs),
					"==",
					@syn.stringify(rhs),
					@src.file(),
					@src.line(),
					@src.fn()
				);
			}
		}
	}

	/// Aborts execution when `#DEBUG` is defined and `lhs == rhs`.
	pub macro assert_ne<T>(lhs T, rhs T) {
		const if #DEBUG {
			if lhs == rhs {
				std.debug.fail_cmp(
					@syn.stringify(lhs),
					"!=",
					@syn.stringify(rhs),
					@src.file(),
					@src.line(),
					@src.fn()
				);
			}
		}
	}
}
