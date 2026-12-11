mod tests.harness;
import "std/io.sl";

/// Tracks pass and failure counts for a test suite run.
pub struct Suite {
	passed usize,
	failed usize
}

impl Suite {
	/// Initializes an empty `Suite` with zero counts.
	pub fn init() Suite {
		.{
			passed = 0,
			failed = 0
		}
	}

	/// Records a check result and prints a failure message when `cond` is false.
	pub fn check(self *mut Self, cond bool, name []u8) {
		if cond {
			self.passed += 1;
		} else {
			self.failed += 1;
			std.io.eprint!("FAIL: {}\n", name);
		}
	}

	/// Prints a summary line and returns `0` if all checks passed, or `1` otherwise.
	pub fn finish(self *Self) u8 {
		std.io.print!(
			"std_tests: {} passed, {} failed\n",
			self.passed,
			self.failed
		);
		if self.failed > 0 { 1 } else { 0 }
	}
}
