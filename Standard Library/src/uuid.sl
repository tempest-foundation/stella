mod std.uuid;

fn hex_nibble(v u8) u8 {
	if v < 10 { ('0' cast u8) + v } else { ('a' cast u8) + (v - 10) }
}

/// 128-bit universally unique identifier.
pub struct Uuid {
	/// Raw 16-byte UUID value.
	pub bytes [16]u8
}

impl Uuid {
	/// Returns the all-zeros `Uuid`.
	pub fn zero() Uuid {
		let mut u Uuid;
		for let mut i usize = 0; i < 16; i += 1 {
			u.bytes[i] = 0;
		}
		u
	}

	/// Returns `true` if all 16 bytes are zero.
	pub fn is_zero(self *Self) bool {
		for let mut i usize = 0; i < 16; i += 1 {
			if self.bytes[i] != 0 {
				return false;
			}
		}
		true
	}

	/// Returns `true` if `self` and `other` are byte-for-byte equal.
	pub fn eq(self *Self, other *Self) bool {
		for let mut i usize = 0; i < 16; i += 1 {
			if self.bytes[i] != other.bytes[i] {
				return false;
			}
		}
		true
	}

	/// Lexicographically compares `self` and `other`.
	pub fn cmp(self *Self, other *Self) i32 {
		for let mut i usize = 0; i < 16; i += 1 {
			if self.bytes[i] < other.bytes[i] {
				return -1;
			}
			if self.bytes[i] > other.bytes[i] {
				return 1;
			}
		}
		0
	}

	/// Writes the 32-character lowercase hex representation into `out`.
	pub fn to_hex(self *Self, out *mut [32]u8) {
		for let mut i usize = 0; i < 16; i += 1 {
			let b = self.bytes[i];
			(*out)[i * 2] = hex_nibble((b >> 4) & 0x0F);
			(*out)[i * 2 + 1] = hex_nibble(b & 0x0F);
		}
	}
}
