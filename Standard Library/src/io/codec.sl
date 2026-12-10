mod std.io.codec;
import "std/collections.sl";
import "std/err.sl";
import "std/mem.sl";

/// Bounds-checked little-endian binary reader over an immutable byte slice.
pub struct Reader {
	buf []u8,
	pos usize
}

impl Reader {
	/// Creates a `Reader` positioned at the start of `buf`.
	pub fn init(buf []u8) Reader {
		.{ buf = buf, pos = 0 }
	}

	/// Returns the number of unread bytes remaining.
	pub fn remaining(self *Self) usize {
		self.buf.len - self.pos
	}

	/// Returns `true` if all bytes have been consumed.
	pub fn at_end(self *Self) bool {
		self.pos == self.buf.len
	}

	/// Reads a single byte.
	pub fn u8(self *mut Self) std.err.Result<u8, std.err.Code> {
		if self.remaining() < 1 {
			return .Err(.InvalidArgument);
		}
		let v = self.buf[self.pos];
		self.pos += 1;
		.Ok(v)
	}

	/// Reads a little-endian `u16`.
	pub fn u16(self *mut Self) std.err.Result<u16, std.err.Code> {
		if self.remaining() < 2 {
			return .Err(.InvalidArgument);
		}
		let p = self.pos;
		let v = (self.buf[p] cast u16) | ((self.buf[p + 1] cast u16) << 8);
		self.pos += 2;
		.Ok(v)
	}

	/// Reads a little-endian `u32`.
	pub fn u32(self *mut Self) std.err.Result<u32, std.err.Code> {
		if self.remaining() < 4 {
			return .Err(.InvalidArgument);
		}
		let p = self.pos;
		let v = (self.buf[p] cast u32)
			| ((self.buf[p + 1] cast u32) << 8)
			| ((self.buf[p + 2] cast u32) << 16)
			| ((self.buf[p + 3] cast u32) << 24);
		self.pos += 4;
		.Ok(v)
	}

	/// Reads a little-endian `u64`.
	pub fn u64(self *mut Self) std.err.Result<u64, std.err.Code> {
		if self.remaining() < 8 {
			return .Err(.InvalidArgument);
		}
		let p = self.pos;
		let mut v u64 = 0;
		for let mut i usize = 0; i < 8; i += 1 {
			v |= (self.buf[p + i] cast u64) << ((i * 8) cast u64);
		}
		self.pos += 8;
		.Ok(v)
	}

	/// Reads a little-endian `i16`.
	pub fn i16(self *mut Self) std.err.Result<i16, std.err.Code> {
		match self.u16() {
			.Ok(v) => .Ok(v cast i16),
			.Err(e) => .Err(e)
		}
	}

	/// Reads a little-endian `i64`.
	pub fn i64(self *mut Self) std.err.Result<i64, std.err.Code> {
		match self.u64() {
			.Ok(v) => .Ok(v cast i64),
			.Err(e) => .Err(e)
		}
	}

	/// Returns a borrowed slice of `len` bytes without copying.
	pub fn bytes(self *mut Self, len usize) std.err.Result<[]u8, std.err.Code> {
		if self.remaining() < len {
			return .Err(.InvalidArgument);
		}
		let s = self.buf[self.pos..(self.pos + len)];
		self.pos += len;
		.Ok(s)
	}

	/// Reads `dst.len` bytes into `dst`.
	pub fn exact(self *mut Self, dst []mut u8) std.err.Code {
		if self.remaining() < dst.len {
			return .InvalidArgument;
		}
		for let mut i usize = 0; i < dst.len; i += 1 {
			dst[i] = self.buf[self.pos + i];
		}
		self.pos += dst.len;
		.Success
	}
}

/// Growable little-endian binary writer backed by an `Allocator`.
pub struct Writer<A Allocator> {
	buf std.collections.Vector<u8, A>
}

impl<A Allocator> Writer<A> {
	/// Creates an empty `Writer` using `allocator`.
	pub fn init(allocator *mut A) Writer<A> {
		.{ buf = std.collections.Vector<u8, A>.init(allocator) }
	}

	/// Releases the backing buffer.
	pub fn deinit(self *mut Self) {
		self.buf.deinit();
	}

	/// Returns the written bytes as an immutable slice.
	pub fn as_slice(self *Self) []u8 {
		self.buf.as_slice()
	}

	/// Appends a single byte.
	pub fn u8(self *mut Self, v u8) std.err.Code {
		self.buf.push(v)
	}

	/// Appends a little-endian `u16`.
	pub fn u16(self *mut Self, v u16) std.err.Code {
		let mut raw [2]u8 = [(v & 0xFF) cast u8, ((v >> 8) & 0xFF) cast u8];
		self.buf.extend_from_slice(raw[..])
	}

	/// Appends a little-endian `u32`.
	pub fn u32(self *mut Self, v u32) std.err.Code {
		let mut raw [4]u8 = [
			(v & 0xFF) cast u8,
			((v >> 8) & 0xFF) cast u8,
			((v >> 16) & 0xFF) cast u8,
			((v >> 24) & 0xFF) cast u8
		];
		self.buf.extend_from_slice(raw[..])
	}

	/// Appends a little-endian `u64`.
	pub fn u64(self *mut Self, v u64) std.err.Code {
		let mut raw [8]u8;
		for let mut i usize = 0; i < 8; i += 1 {
			raw[i] = ((v >> ((i * 8) cast u64)) & 0xFF) cast u8;
		}
		self.buf.extend_from_slice(raw[..])
	}

	/// Appends a little-endian `i16`.
	pub fn i16(self *mut Self, v i16) std.err.Code {
		self.u16(v cast u16)
	}

	/// Appends a little-endian `i64`.
	pub fn i64(self *mut Self, v i64) std.err.Code {
		self.u64(v cast u64)
	}

	/// Appends `data` bytes.
	pub fn bytes(self *mut Self, data []u8) std.err.Code {
		self.buf.extend_from_slice(data)
	}
}
