import "arch_test.sl";
import "bit_test.sl";
import "char_test.sl";
import "debug_test.sl";
import "err_test.sl";
import "harness.sl";
import "hash_test.sl";
import "mem_test.sl";
import "rand_test.sl";
import "rt_test.sl";
import "std/str.sl";
import "str_test.sl";
import "uuid_test.sl";

/// Entry point for the Standard Library test suite.
pub fn main() u8 {
	let mut s = tests.harness.Suite.init();
	s.check(std.str.eq("stella", "stella"), "smoke: str.eq equal");
	s.check(!std.str.eq("stella", "other"), "smoke: str.eq unequal");
	tests.arch.run(&s);
	tests.bit.run(&s);
	tests.char.run(&s);
	tests.debug.run(&s);
	tests.err.run(&s);
	tests.hash.run(&s);
	tests.mem.run(&s);
	tests.rand.run(&s);
	tests.rt.run(&s);
	tests.str.run(&s);
	tests.uuid.run(&s);
	s.finish()
}
