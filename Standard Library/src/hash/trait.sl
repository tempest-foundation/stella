mod std.hash;

/// Stateful 64-bit non-cryptographic hasher interface.
pub trait Hasher {
	/// Feeds `bytes` into the hasher state.
	fn write(self *mut Self, bytes []u8);

	/// Returns the finalized 64-bit hash value without mutating `self`.
	fn finish(self *Self) u64;

	/// Feeds any integer `val` in little-endian byte order into the hasher state.
	fn write_int<T u | i>(self *mut Self, val T) {
		const if @of.size(T) == 1 {
			let buf [1]u8 = [val cast _];
			self.write(buf[..]);
		} else {
			let mut buf [@of.size(T)]u8;
			for let mut i usize = 0; i < @of.size(T); i += 1 {
				buf[i] = (val >> (i * 8) cast T) cast _;
			}
			self.write(buf[..]);
		}
	}
}

/// Types whose values can be hashed into any `std.hash.Hasher`.
pub trait Hash {
	/// Feeds this value into `state`.
	fn hash<H Hasher>(self *Self, state *mut H);
}
