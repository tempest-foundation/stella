mod std.err;

/// Optional value representing either a present value or absence.
pub enum Option<T> u8 {
	None,
	Some(T)
}

impl<T> Option<T> {
	/// Returns true if `self` is `.Some`.
	$[opt.inline, fn.pure]
	pub fn is_some(self Self) bool {
		match self {
			.Some(_) => true,
			.None => false
		}
	}

	/// Returns true if `self` is `.None`.
	$[opt.inline, fn.pure]
	pub fn is_none(self Self) bool {
		match self {
			.Some(_) => false,
			.None => true
		}
	}

	/// Returns the contained `.Some` value, or traps if `.None`.
	$opt.inline
	pub fn unwrap(self Self) T {
		match self {
			.Some(v) => v,
			.None => @rt.trap()
		}
	}

	/// Returns the contained `.Some` value or `default` if `.None`.
	$[opt.inline, fn.pure]
	pub fn unwrap_or(self Self, default T) T {
		match self {
			.Some(v) => v,
			.None => default
		}
	}

	/// Returns the contained `.Some` value or computes a fallback from `f`.
	$opt.inline
	pub fn unwrap_or_else(self Self, f fn() T) T {
		match self {
			.Some(v) => v,
			.None => f()
		}
	}

	/// Maps an `Option<T>` to `Option<U>` by applying `f` to a `.Some` value.
	$opt.inline
	pub fn map<U>(self Self, f fn(T) U) Option<U> {
		match self {
			.Some(v) => .Some(f(v)),
			.None => .None
		}
	}

	/// Returns `.None` if `self` is `.None`, otherwise invokes `f` with the wrapped value.
	$opt.inline
	pub fn and_then<U>(self Self, f fn(T) Option<U>) Option<U> {
		match self {
			.Some(v) => f(v),
			.None => .None
		}
	}

	/// Returns `self` if `.Some`, otherwise computes a fallback `Option<T>` from `f`.
	$opt.inline
	pub fn or_else(self Self, f fn() Option<T>) Option<T> {
		match self {
			.Some(v) => .Some(v),
			.None => f()
		}
	}

	/// Returns `.Some(v)` if `self` is `.Some(v)` and `pred(&v)` returns true; otherwise `.None`.
	$opt.inline
	pub fn filter(self Self, pred fn(*T) bool) Option<T> {
		match self {
			.Some(v) => if pred(&v) { .Some(v) } else { .None },
			.None => .None
		}
	}
}

/// Propagates `.None` from an `Option` to the enclosing function, or yields the `.Some` value.
pub macro try_opt<T>(opt std.err.Option<T>) T {
	match opt {
		.Some(v) => v,
		.None => return .None
	}
}
