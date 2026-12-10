mod std.tls;
import "./key.sl";
import "std/err.sl";

/// Typed wrapper around a dynamic TLS `Key`.
pub struct Local<T> {
	key Key
}

impl<T> Local<T> {
	/// Allocates a new typed thread-local storage slot.
	pub fn create(dtor std.err.Option<fn(*mut T)>) std.err.Result<Local<T>, std.err.Code> {
		let mut raw_dtor std.err.Option<fn(*mut u8)> = .None;
		match dtor {
			.Some(f) => raw_dtor = .Some(f cast fn(*mut u8)),
			.None => {}
		}
		let key = std.err.try!(Key.create(raw_dtor));
		.Ok(.{ key = key })
	}

	/// Destroys this typed thread-local storage slot.
	pub fn destroy(self Local<T>) std.err.Code {
		self.key.destroy()
	}

	/// Returns the calling thread's pointer stored in this slot, or `null`.
	pub fn get(self Local<T>) ?*mut T {
		self.key.get() cast _
	}

	/// Sets the calling thread's pointer stored in this slot.
	pub fn set(self Local<T>, value ?*mut T) std.err.Code {
		self.key.set(value cast _)
	}
}
