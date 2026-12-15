mod tests.rand;
import "harness.sl";
import "std/math/rand/pcg32.sl";
import "std/math/rand/rand.sl";
import "std/math/rand/xoshiro256pp.sl";

fn draw_generic<T u, R std.math.rand.Rng<T>>(rng *mut R) T {
	rng.next()
}

/// Runs unit tests for `std.math.rand.Rng<T>` and generator `range` edge cases.
pub fn run(s *mut tests.harness.Suite) {
	let mut pcg = std.math.rand.pcg32.init(42, 54);
	let mut pcg_ref = std.math.rand.pcg32.init(42, 54);
	// Full u32 range [0, u32::MAX] must not overflow and matches next().
	let full32 = pcg.range(0, 0xffff_ffff);
	let ref32 = pcg_ref.next();
	s.check(full32 == ref32, "rand: pcg32 range(0, u32::MAX) matches next()");
	// min >= max returns min without advancing.
	s.check(pcg.range(7, 7) == 7, "rand: pcg32 range(7, 7) == 7");
	s.check(pcg.range(20, 10) == 20, "rand: pcg32 range(20, 10) == 20");
	// Bounded range stays within [10, 20].
	let mut ok32 = true;
	for let mut i usize = 0; i < 32; i += 1 {
		let v = pcg.range(10, 20);
		if v < 10 || v > 20 {
			ok32 = false;
		}
	}
	s.check(ok32, "rand: pcg32 range(10, 20) in bounds");
	// Generic bound inference `<T u, R Rng<T>>` with only `R` in args.
	let drawn32 = draw_generic(&pcg);
	let _ = drawn32;

	let mut xosh = std.math.rand.xoshiro256pp.init(99);
	let mut xosh_ref = std.math.rand.xoshiro256pp.init(99);
	// Full u64 range [0, u64::MAX] must not overflow and matches next().
	let full64 = xosh.range(0, 0xffff_ffff_ffff_ffff);
	let ref64 = xosh_ref.next();
	s.check(full64 == ref64, "rand: xoshiro256pp range(0, u64::MAX) matches next()");
	// min >= max returns min.
	s.check(xosh.range(9, 9) == 9, "rand: xoshiro256pp range(9, 9) == 9");
	s.check(xosh.range(50, 10) == 50, "rand: xoshiro256pp range(50, 10) == 50");
	let mut ok64 = true;
	for let mut i usize = 0; i < 32; i += 1 {
		let v = xosh.range(100, 200);
		if v < 100 || v > 200 {
			ok64 = false;
		}
	}
	s.check(ok64, "rand: xoshiro256pp range(100, 200) in bounds");
	let drawn64 = draw_generic(&xosh);
	let _ = drawn64;
}
