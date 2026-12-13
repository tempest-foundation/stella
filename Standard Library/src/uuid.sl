mod std.uuid;
import "std/bit/endian.sl";
import "std/char/ascii/to.sl";
import "std/err.sl";
import "std/os/io.sl";

const let HEX_LOWER []u8 = "0123456789abcdef";

/// 128-bit RFC 9562 universally unique identifier.
pub struct Uuid {
	/// Raw 16-byte UUID value in network (big-endian) byte order.
	pub bytes [16]u8
}

fn parse_byte(hi u8, lo u8) std.err.Option<u8> {
	let h = match std.char.ascii.to.hex_value(hi) {
		.Some(v) => v,
		.None => return .None
	};
	let l = match std.char.ascii.to.hex_value(lo) {
		.Some(v) => v,
		.None => return .None
	};
	.Some((h << 4) | l)
}

impl Uuid {
	/// Returns the RFC 9562 Nil UUID (all zeros).
	$[opt.inline, fn.pure]
	pub export fn zero() Uuid {
		.{ bytes = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] }
	}

	/// Returns the RFC 9562 Max UUID (all ones).
	$[opt.inline, fn.pure]
	pub export fn max() Uuid {
		.{
			bytes = [
				0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
				0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff
			]
		}
	}

	/// Constructs a `Uuid` from a 16-byte big-endian array.
	$[opt.inline, fn.pure]
	pub export fn from_bytes(bytes [16]u8) Uuid {
		.{ bytes = bytes }
	}

	/// Constructs a `Uuid` from a 16-byte slice, failing if `slice.len != 16`.
	pub export fn from_slice(slice []u8) std.err.Result<Uuid, std.err.Code> {
		if slice.len != 16 {
			return .Err(.InvalidArgument);
		}
		let mut u Uuid;
		for let mut i usize = 0; i < 16; i += 1 {
			u.bytes[i] = slice[i];
		}
		.Ok(u)
	}

	/// Constructs a `Uuid` from a 128-bit unsigned integer (big-endian canonical order).
	$opt.inline
	pub export fn from_u128(v u128) Uuid {
		let mut u Uuid;
		std.bit.endian.write.be<u64>(u.bytes[0..8], (v >> 64) cast u64);
		std.bit.endian.write.be<u64>(u.bytes[8..16], v cast u64);
		u
	}

	/// Converts `self` into a 128-bit unsigned integer (big-endian canonical order).
	$opt.inline
	pub export fn to_u128(self *Self) u128 {
		let hi = std.bit.endian.read.be<u64>(self.bytes[0..8]) cast u128;
		let lo = std.bit.endian.read.be<u64>(self.bytes[8..16]) cast u128;
		(hi << 64) | lo
	}

	/// Stamps RFC 9562 version 4 and variant 1 bits onto `raw`.
	$[opt.inline, fn.pure]
	pub export fn v4_from_bytes(raw [16]u8) Uuid {
		let mut b = raw;
		b[6] = (b[6] & 0x0f) | 0x40;
		b[8] = (b[8] & 0x3f) | 0x80;
		.{ bytes = b }
	}

	/// Generates a random RFC 9562 version 4 UUID using OS entropy (`getrandom`).
	pub export fn v4() std.err.Result<Uuid, std.err.Code> {
		let mut raw [16]u8;
		let mut filled usize = 0;
		for filled < 16 {
			match std.os.io.getrandom((&raw[filled]) cast [*]mut u8, 16 - filled, 0) {
				.Ok(n) => {
					if n == 0 {
						return .Err(.InputOutputError);
					}
					filled += n;
				}
				.Err(e) => return .Err(e)
			}
		}
		.Ok(Uuid.v4_from_bytes(raw))
	}

	/// Returns the 4-bit UUID version field.
	$opt.inline
	pub export fn version(self *Self) u8 {
		(self.bytes[6] >> 4) & 0x0f
	}

	/// Returns `true` if `self` has the RFC 9562 variant (`10xx_xxxx`).
	$opt.inline
	pub export fn is_rfc_variant(self *Self) bool {
		(self.bytes[8] & 0xc0) == 0x80
	}

	/// Returns `true` if all 16 bytes are zero.
	$opt.inline
	pub export fn is_zero(self *Self) bool {
		let hi = std.bit.endian.read.be<u64>(self.bytes[0..8]);
		let lo = std.bit.endian.read.be<u64>(self.bytes[8..16]);
		(hi | lo) == 0
	}

	/// Returns `true` if `self` and `other` are byte-for-byte equal.
	$opt.inline
	pub export fn eq(self *Self, other *Self) bool {
		let a_hi = std.bit.endian.read.be<u64>(self.bytes[0..8]);
		let b_hi = std.bit.endian.read.be<u64>(other.bytes[0..8]);
		if a_hi != b_hi {
			return false;
		}
		std.bit.endian.read.be<u64>(self.bytes[8..16])
			== std.bit.endian.read.be<u64>(other.bytes[8..16])
	}

	/// Lexicographically compares `self` and `other` (`-1`, `0`, or `1`).
	$opt.inline
	pub export fn cmp(self *Self, other *Self) i32 {
		let a_hi = std.bit.endian.read.be<u64>(self.bytes[0..8]);
		let b_hi = std.bit.endian.read.be<u64>(other.bytes[0..8]);
		if a_hi < b_hi {
			return -1;
		}
		if a_hi > b_hi {
			return 1;
		}
		let a_lo = std.bit.endian.read.be<u64>(self.bytes[8..16]);
		let b_lo = std.bit.endian.read.be<u64>(other.bytes[8..16]);
		if a_lo < b_lo {
			return -1;
		}
		if a_lo > b_lo {
			return 1;
		}
		0
	}

	/// Writes the 32-character lowercase compact hex representation into `out`.
	pub export fn to_hex(self *Self, out *mut [32]u8) {
		for let mut i usize = 0; i < 16; i += 1 {
			let b = self.bytes[i];
			(*out)[i * 2] = HEX_LOWER[(b >> 4) cast usize];
			(*out)[i * 2 + 1] = HEX_LOWER[(b & 0x0f) cast usize];
		}
	}

	/// Writes the canonical 36-character RFC 9562 hyphenated representation into `out`.
	pub export fn to_string(self *Self, out *mut [36]u8) {
		let mut pos usize = 0;
		for let mut i usize = 0; i < 16; i += 1 {
			if i == 4 || i == 6 || i == 8 || i == 10 {
				(*out)[pos] = '-' cast u8;
				pos += 1;
			}
			let b = self.bytes[i];
			(*out)[pos] = HEX_LOWER[(b >> 4) cast usize];
			(*out)[pos + 1] = HEX_LOWER[(b & 0x0f) cast usize];
			pos += 2;
		}
	}

	/// Parses a 36-character hyphenated (`8-4-4-4-12`) or 32-character hex UUID string.
	pub export fn parse(text []u8) std.err.Result<Uuid, std.err.Code> {
		let hyphenated = if text.len == 36 {
			true
		} else if text.len == 32 {
			false
		} else {
			return .Err(.InvalidArgument);
		};
		let mut u Uuid;
		let mut pos usize = 0;
		for let mut i usize = 0; i < 16; i += 1 {
			if hyphenated && (i == 4 || i == 6 || i == 8 || i == 10) {
				if text[pos] != ('-' cast u8) {
					return .Err(.InvalidArgument);
				}
				pos += 1;
			}
			match parse_byte(text[pos], text[pos + 1]) {
				.Some(b) => u.bytes[i] = b,
				.None => return .Err(.InvalidArgument)
			}
			pos += 2;
		}
		.Ok(u)
	}
}
