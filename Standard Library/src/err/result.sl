mod std.err;
import "./option.sl";

/// Result value representing either success (`Ok`) or failure (`Err`).
$!diag.discard("handle or propagate Result")
pub enum Result<T, E> u8 {
	Ok(T),
	Err(E)
}

impl<T, E> Result<T, E> {
	/// Returns true if `self` is `.Ok`.
	$[opt.inline, fn.pure]
	pub fn is_ok(self Self) bool {
		match self {
			.Ok(_) => true,
			.Err(_) => false
		}
	}

	/// Returns true if `self` is `.Err`.
	$[opt.inline, fn.pure]
	pub fn is_err(self Self) bool {
		match self {
			.Ok(_) => false,
			.Err(_) => true
		}
	}

	/// Returns the contained `.Ok` value, or traps if `.Err`.
	$opt.inline
	pub fn unwrap(self Self) T {
		match self {
			.Ok(v) => v,
			.Err(_) => @rt.trap()
		}
	}

	/// Returns the contained `.Err` value, or traps if `.Ok`.
	$opt.inline
	pub fn unwrap_err(self Self) E {
		match self {
			.Ok(_) => @rt.trap(),
			.Err(e) => e
		}
	}

	/// Returns the contained `.Ok` value or `default` if `.Err`.
	$[opt.inline, fn.pure]
	pub fn unwrap_or(self Self, default T) T {
		match self {
			.Ok(v) => v,
			.Err(_) => default
		}
	}

	/// Returns the contained `.Ok` value or computes a fallback from `f(err)`.
	$opt.inline
	pub fn unwrap_or_else(self Self, f fn(E) T) T {
		match self {
			.Ok(v) => v,
			.Err(e) => f(e)
		}
	}

	/// Converts from `Result<T, E>` to `Option<T>`, discarding any error.
	$[opt.inline, fn.pure]
	pub fn ok(self Self) Option<T> {
		match self {
			.Ok(v) => .Some(v),
			.Err(_) => .None
		}
	}

	/// Converts from `Result<T, E>` to `Option<E>`, discarding any success value.
	$[opt.inline, fn.pure]
	pub fn err(self Self) Option<E> {
		match self {
			.Ok(_) => .None,
			.Err(e) => .Some(e)
		}
	}

	/// Maps a `Result<T, E>` to `Result<U, E>` by applying `f` to an `.Ok` value.
	$opt.inline
	pub fn map<U>(self Self, f fn(T) U) Result<U, E> {
		match self {
			.Ok(v) => .Ok(f(v)),
			.Err(e) => .Err(e)
		}
	}

	/// Maps a `Result<T, E>` to `Result<T, F>` by applying `f` to an `.Err` value.
	$opt.inline
	pub fn map_err<F>(self Self, f fn(E) F) Result<T, F> {
		match self {
			.Ok(v) => .Ok(v),
			.Err(e) => .Err(f(e))
		}
	}

	/// Chains a fallible operation `f` onto an `.Ok` value.
	$opt.inline
	pub fn and_then<U>(self Self, f fn(T) Result<U, E>) Result<U, E> {
		match self {
			.Ok(v) => f(v),
			.Err(e) => .Err(e)
		}
	}

	/// Recovers from an `.Err` value by invoking `f`.
	$opt.inline
	pub fn or_else<F>(self Self, f fn(E) Result<T, F>) Result<T, F> {
		match self {
			.Ok(v) => .Ok(v),
			.Err(e) => f(e)
		}
	}
}

impl<T> Option<T> {
	/// Transforms `Option<T>` into `Result<T, E>`, mapping `.Some(v)` to `.Ok(v)`
	/// and `.None` to `.Err(err)`.
	$[opt.inline, fn.pure]
	pub fn ok_or<E>(self Self, err E) Result<T, E> {
		match self {
			.Some(v) => .Ok(v),
			.None => .Err(err)
		}
	}

	/// Transforms `Option<T>` into `Result<T, E>`, lazily constructing the error via `f`.
	$opt.inline
	pub fn ok_or_else<E>(self Self, f fn() E) Result<T, E> {
		match self {
			.Some(v) => .Ok(v),
			.None => .Err(f())
		}
	}
}

/// Propagates `Err` from a `Result` to the enclosing function, or yields the `Ok` value.
pub macro try<T, E>(res std.err.Result<T, E>) T {
	match res {
		.Ok(v) => v,
		.Err(e) => return .Err(e)
	}
}
