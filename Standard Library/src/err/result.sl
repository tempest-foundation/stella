mod std.err;
import "./option.sl";

/// Result value representing either success (`Ok`) or failure (`Err`).
$!diag.discard("handle or propagate Result")
pub enum Result<T, E> u8 {
	Ok(T),
	Err(E)
}

impl<T, E> Result<T, E> {
	/// Returns the contained `.Ok` value, or traps if `.Err`.
	pub fn unwrap(self Self) T {
		match self {
			.Ok(v) => v,
			.Err(_) => {
				@rt.trap();
				unreachable;
			}
		}
	}

	/// Converts from `Result<T, E>` to `Option<T>`, discarding any error.
	pub fn ok(self Self) Option<T> {
		match self {
			.Ok(v) => .Some(v),
			.Err(_) => .None
		}
	}

	/// Converts from `Result<T, E>` to `Option<E>`, discarding any success value.
	pub fn err(self Self) Option<E> {
		match self {
			.Ok(_) => .None,
			.Err(e) => .Some(e)
		}
	}
}

impl<T> Option<T> {
	/// Transforms `Option<T>` into `Result<T, E>`, mapping `.Some(v)` to `.Ok(v)`
	/// and `.None` to `.Err(err)`.
	pub fn ok_or<E>(self Self, err E) Result<T, E> {
		match self {
			.Some(v) => .Ok(v),
			.None => .Err(err)
		}
	}
}

/// Helper functions for `Result<T, E>`.
pub mod result {
	/// Returns true if `res` is `.Ok`.
	pub fn is_ok<T, E>(res Result<T, E>) bool {
		match res {
			.Ok(_) => true,
			.Err(_) => false
		}
	}

	/// Returns true if `res` is `.Err`.
	pub fn is_err<T, E>(res Result<T, E>) bool {
		match res {
			.Ok(_) => false,
			.Err(_) => true
		}
	}

	/// Returns the contained `.Ok` value or `default` if `.Err`.
	pub fn unwrap_or<T, E>(res Result<T, E>, default T) T {
		match res {
			.Ok(v) => v,
			.Err(_) => default
		}
	}

	/// Returns the contained `.Err` value, or traps if `.Ok`.
	pub fn unwrap_err<T, E>(res Result<T, E>) E {
		match res {
			.Ok(_) => {
				@rt.trap();
				unreachable;
			}
			.Err(e) => e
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
