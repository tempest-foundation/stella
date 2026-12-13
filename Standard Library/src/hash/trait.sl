mod std.hash;
import "std/bit/endian.sl";

/// Stateful 64-bit non-cryptographic hasher interface.
pub trait Hasher {
	/// Feeds `bytes` into the hasher state.
	fn write(self *mut Self, bytes []u8);

	/// Returns the finalized 64-bit hash value without mutating `self`.
	fn finish(self *Self) u64;

	/// Feeds a single byte into the hasher state.
	fn write_u8(self *mut Self, val u8) {
		let buf [1]u8 = [val];
		self.write(buf[..]);
	}

	/// Feeds `val` in little-endian byte order into the hasher state.
	fn write_u16(self *mut Self, val u16) {
		let mut buf [2]u8;
		std.bit.endian.write.le<u16>(buf[..], val);
		self.write(buf[..]);
	}

	/// Feeds `val` in little-endian byte order into the hasher state.
	fn write_u32(self *mut Self, val u32) {
		let mut buf [4]u8;
		std.bit.endian.write.le<u32>(buf[..], val);
		self.write(buf[..]);
	}

	/// Feeds `val` in little-endian byte order into the hasher state.
	fn write_u64(self *mut Self, val u64) {
		let mut buf [8]u8;
		std.bit.endian.write.le<u64>(buf[..], val);
		self.write(buf[..]);
	}

	/// Feeds `val` in little-endian byte order into the hasher state.
	fn write_usize(self *mut Self, val usize) {
		const if @of.size(usize) == 8 {
			self.write_u64(val cast _);
		} else {
			self.write_u32(val cast _);
		}
	}
}

/// Types whose values can be hashed into any `std.hash.Hasher`.
pub trait Hash {
	/// Feeds this value into `state`.
	fn hash<H Hasher>(self *Self, state *mut H);
}
