mod std.math.rand;

/// Contract for pseudorandom number generators producing unsigned integer values of type `T`.
pub trait Rng<T u> {
	/// Advances the generator and returns its next value.
	fn next(generator *mut Self) T;
	/// Returns a value below `bound`, or zero when `bound` is zero.
	fn below(generator *mut Self, bound T) T;
	/// Returns a pseudorandom value in `[min, max]` inclusive.
	fn range(generator *mut Self, min T, max T) T {
		if min >= max {
			return min;
		}
		let span = max - min;
		if span == (~(0 cast T)) {
			return generator.next();
		}
		min + generator.below(span + 1)
	}
}
