mod std.err;

/// Optional value representing either a present value or absence.
pub enum Option<T> u8 {
	None,
	Some(T)
}

impl<T> Option<T> {
	/// Returns the contained `.Some` value, or traps if `.None`.
	pub fn unwrap(self Self) T {
		match self {
			.Some(v) => v,
			.None => {
				@rt.trap();
				unreachable;
			}
		}
	}
}

/// Helper functions for `Option<T>`.
pub mod option {
	/// Returns true if `opt` is `.Some`.
	pub fn is_some<T>(opt Option<T>) bool {
		match opt {
			.Some(_) => true,
			.None => false
		}
	}

	/// Returns true if `opt` is `.None`.
	pub fn is_none<T>(opt Option<T>) bool {
		match opt {
			.Some(_) => false,
			.None => true
		}
	}

	/// Returns the contained `.Some` value or `default` if `.None`.
	pub fn unwrap_or<T>(opt Option<T>, default T) T {
		match opt {
			.Some(v) => v,
			.None => default
		}
	}
}
