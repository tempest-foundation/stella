mod std.debug;
import "std/io/out.sl";
import "std/proc.sl";

fn fail(expr []u8, file []u8, line u32, func []u8) {
	std.io.eprint!("Assertion failed: {} ({}: {}: {})\n", expr, file, func, line);
	std.proc.abort();
}

/// Aborts execution in debug builds if `condition` evaluates to false.
pub macro assert(condition bool) {
	if #DEBUG && !condition {
		fail(@syn.stringify(condition), @src.file, @src.line, @src.func);
	}
}
