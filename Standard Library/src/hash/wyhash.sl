mod std.hash.wyhash;
import "./trait.sl";
import "std/bit/endian.sl";
import "std/mem/allocator.sl";

const let SECRET [4]u64 = [
	0xa0761d6478bd642f,
	0xe7037ed1a0b428db,
	0x8ebc6af09c88c6e3,
	0x589965cc75374cc3
];

$[opt.inline, fn.pure]
fn wymix(a u64, b u64) u64 {
	let p = a cast u128 *% b cast u128;
	p cast u64 ^ (p >> 64) cast u64
}

$opt.inline
fn read3(s []u8) u64 {
	s[0] cast u64 << 16
		| s[s.len >> 1] cast u64 << 8
		| s[s.len - 1] cast u64
}

$opt.inline
fn read4(s []u8) u64 {
	std.bit.endian.read.le<u32>(s) cast u64
}

$opt.inline
fn read8(s []u8) u64 {
	std.bit.endian.read.le<u64>(s)
}

/// Computes the 64-bit WyHash v4 digest of `data` with optional `seed`.
pub export fn hash(data []u8, seed u64 = 0) u64 {
	let len = data.len;
	let mut s = seed ^ wymix(seed ^ SECRET[0], SECRET[1]);
	let mut a u64 = 0;
	let mut b u64 = 0;

	if len <= 16 {
		if len >= 4 {
			let mid = (len >> 3) << 2;
			a = (read4(data) << 32) | read4(data[mid..]);
			b = (read4(data[len - 4..]) << 32) | read4(data[len - 4 - mid..]);
		} else if len > 0 {
			a = read3(data);
		}
	} else {
		let mut i usize = 0;
		let mut rem = len;
		if rem > 48 {
			let mut see1 = s;
			let mut see2 = s;
			for rem > 48 {
				s = wymix(read8(data[i..]) ^ SECRET[1], read8(data[i + 8..]) ^ s);
				see1 = wymix(read8(data[i + 16..]) ^ SECRET[2], read8(data[i + 24..]) ^ see1);
				see2 = wymix(read8(data[i + 32..]) ^ SECRET[3], read8(data[i + 40..]) ^ see2);
				i += 48;
				rem -= 48;
			}
			s ^= see1 ^ see2;
		}
		for rem > 16 {
			s = wymix(read8(data[i..]) ^ SECRET[1], read8(data[i + 8..]) ^ s);
			i += 16;
			rem -= 16;
		}
		a = read8(data[len - 16..]);
		b = read8(data[len - 8..]);
	}

	wymix(SECRET[1] ^ len cast u64, wymix(a ^ SECRET[1], b ^ s))
}

/// Streaming 64-bit WyHash v4 hasher producing digests bit-identical to `wyhash.hash`.
pub struct Hasher {
	seed u64,
	see1 u64,
	see2 u64,
	total_len u64,
	buf [48]u8,
	buf_len usize,
	prev_tail [16]u8
}

impl Hasher {
	/// Initializes a streaming WyHash hasher with optional `seed`.
	pub export fn init(seed u64 = 0) Self {
		let s = seed ^ wymix(seed ^ SECRET[0], SECRET[1]);
		let mut h Self;
		h.seed = s;
		h.see1 = s;
		h.see2 = s;
		h.total_len = 0;
		h.buf_len = 0;
		std.mem.zero(h.buf[..].ptr, 48);
		std.mem.zero(h.prev_tail[..].ptr, 16);
		h
	}

	fn mix_block(self *mut Self, blk []u8) {
		self.seed = wymix(read8(blk) ^ SECRET[1], read8(blk[8..]) ^ self.seed);
		self.see1 = wymix(read8(blk[16..]) ^ SECRET[2], read8(blk[24..]) ^ self.see1);
		self.see2 = wymix(read8(blk[32..]) ^ SECRET[3], read8(blk[40..]) ^ self.see2);
		std.mem.copy(self.prev_tail[..].ptr, blk[32..48].ptr, 16);
	}
}

impl std.hash.Hasher for Hasher {
	/// Feeds `bytes` into the streaming WyHash state.
	pub export fn write(self *mut Self, bytes []u8) {
		if bytes.len == 0 {
			return;
		}
		self.total_len += bytes.len cast _;
		let mut pos usize = 0;

		if self.buf_len > 0 {
			if self.buf_len == 48 {
				self.mix_block(self.buf[..]);
				self.buf_len = 0;
			} else {
				let want = 48 - self.buf_len;
				let take = if bytes.len < want { bytes.len } else { want };
				std.mem.copy(self.buf[self.buf_len..].ptr, bytes.ptr, take);
				self.buf_len += take;
				pos += take;
				if self.buf_len == 48 && pos < bytes.len {
					self.mix_block(self.buf[..]);
					self.buf_len = 0;
				}
			}
		}

		for bytes.len - pos > 48 {
			self.mix_block(bytes[pos..pos + 48]);
			pos += 48;
		}

		let rem = bytes.len - pos;
		if rem > 0 {
			std.mem.copy(self.buf[self.buf_len..].ptr, bytes[pos..].ptr, rem);
			self.buf_len += rem;
		}
	}

	/// Returns the finalized 64-bit WyHash digest without mutating `self`.
	pub export fn finish(self *Self) u64 {
		if self.total_len <= 48 {
			let data = self.buf[0..self.buf_len];
			let mut s = self.seed;
			let mut a u64 = 0;
			let mut b u64 = 0;
			if data.len <= 16 {
				if data.len >= 4 {
					let mid = (data.len >> 3) << 2;
					a = (read4(data) << 32) | read4(data[mid..]);
					b = (read4(data[data.len - 4..]) << 32) | read4(data[data.len - 4 - mid..]);
				} else if data.len > 0 {
					a = read3(data);
				}
			} else {
				let mut i usize = 0;
				let mut rem = data.len;
				for rem > 16 {
					s = wymix(read8(data[i..]) ^ SECRET[1], read8(data[i + 8..]) ^ s);
					i += 16;
					rem -= 16;
				}
				a = read8(data[data.len - 16..]);
				b = read8(data[data.len - 8..]);
			}
			return wymix(SECRET[1] ^ self.total_len, wymix(a ^ SECRET[1], b ^ s));
		}

		let mut s = self.seed ^ self.see1 ^ self.see2;
		let mut i usize = 0;
		let mut rem = self.buf_len;
		for rem > 16 {
			s = wymix(read8(self.buf[i..]) ^ SECRET[1], read8(self.buf[i + 8..]) ^ s);
			i += 16;
			rem -= 16;
		}

		let mut a u64 = 0;
		let mut b u64 = 0;
		if self.buf_len >= 16 {
			a = read8(self.buf[self.buf_len - 16..]);
			b = read8(self.buf[self.buf_len - 8..]);
		} else {
			let mut last16 [16]u8;
			let from_prev = 16 - self.buf_len;
			std.mem.copy(last16[..].ptr, self.prev_tail[self.buf_len..].ptr, from_prev);
			std.mem.copy(last16[from_prev..].ptr, self.buf[..].ptr, self.buf_len);
			a = read8(last16[0..8]);
			b = read8(last16[8..16]);
		}

		wymix(SECRET[1] ^ self.total_len, wymix(a ^ SECRET[1], b ^ s))
	}
}
