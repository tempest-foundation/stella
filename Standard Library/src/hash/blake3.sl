mod std.hash.blake3;
import "std/bit/endian.sl";
import "std/bit/rotate.sl";
import "std/mem/allocator.sl";

/// Byte lengths defined by the BLAKE3-256 specification.
pub mod length {
	/// Digest length in bytes for standard BLAKE3-256 output.
	pub export const let DIGEST usize = 32;

	/// Key length in bytes for keyed BLAKE3 hashing.
	pub export const let KEY usize = 32;

	/// Input block length in bytes.
	pub export const let BLOCK usize = 64;

	/// Input chunk length in bytes.
	pub export const let CHUNK usize = 1024;
}

mod flag {
	pub const let START u8 = 1;
	pub const let END u8 = 2;
	pub const let PARENT u8 = 4;
	pub const let ROOT u8 = 8;
	pub const let KEYED u8 = 16;
	mod derive {
		pub const let CONTEXT u8 = 32;
		pub const let MATERIAL u8 = 64;
	}
}

const let IV [8]u32 = [
	0x6A09E667,
	0xBB67AE85,
	0x3C6EF372,
	0xA54FF53A,
	0x510E527F,
	0x9B05688C,
	0x1F83D9AB,
	0x5BE0CD19
];

const let MSG_SCHEDULE [7][16]usize = [
	[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
	[2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8],
	[3, 4, 10, 12, 13, 2, 7, 14, 6, 5, 9, 0, 11, 15, 8, 1],
	[10, 7, 12, 9, 14, 3, 13, 15, 4, 0, 11, 2, 5, 8, 1, 6],
	[12, 13, 9, 11, 15, 10, 14, 8, 7, 2, 5, 3, 0, 1, 6, 4],
	[9, 14, 11, 5, 8, 12, 15, 1, 13, 3, 0, 10, 2, 6, 4, 7],
	[11, 15, 5, 0, 1, 9, 8, 6, 14, 10, 2, 12, 3, 4, 7, 13]
];

$opt.inline
fn words_from_le_bytes(src []u8) [8]u32 {
	let mut out [8]u32;
	for let mut i usize = 0; i < 8; i += 1 {
		out[i] = std.bit.endian.read.le<u32>(src[i * 4..]);
	}
	out
}

$opt.inline
fn first_eight_words(words [16]u32) [8]u32 {
	[words[0], words[1], words[2], words[3], words[4], words[5], words[6], words[7]]
}

$opt.inline
fn g(a *mut u32, b *mut u32, c *mut u32, d *mut u32, mx u32, my u32) {
	*a = *a +% *b +% mx;
	*d = std.bit.rotate.right<u32>(*d ^ *a, 16);
	*c = *c +% *d;
	*b = std.bit.rotate.right<u32>(*b ^ *c, 12);
	*a = *a +% *b +% my;
	*d = std.bit.rotate.right<u32>(*d ^ *a, 8);
	*c = *c +% *d;
	*b = std.bit.rotate.right<u32>(*b ^ *c, 7);
}

fn compress(cv [*]u32, block []u8, block_len u8, counter u64, flags u8) [16]u32 {
	let mut m [16]u32;
	for let mut i usize = 0; i < 16; i += 1 {
		m[i] = std.bit.endian.read.le<u32>(block[i * 4..]);
	}
	let mut v0 = cv[0];
	let mut v1 = cv[1];
	let mut v2 = cv[2];
	let mut v3 = cv[3];
	let mut v4 = cv[4];
	let mut v5 = cv[5];
	let mut v6 = cv[6];
	let mut v7 = cv[7];
	let mut v8 = IV[0];
	let mut v9 = IV[1];
	let mut v10 = IV[2];
	let mut v11 = IV[3];
	let mut v12 = counter cast u32;
	let mut v13 = (counter >> 32) cast u32;
	let mut v14 = block_len cast u32;
	let mut v15 = flags cast u32;

	for let mut r usize = 0; r < 7; r += 1 {
		g(&v0, &v4, &v8, &v12, m[MSG_SCHEDULE[r][0]], m[MSG_SCHEDULE[r][1]]);
		g(&v1, &v5, &v9, &v13, m[MSG_SCHEDULE[r][2]], m[MSG_SCHEDULE[r][3]]);
		g(&v2, &v6, &v10, &v14, m[MSG_SCHEDULE[r][4]], m[MSG_SCHEDULE[r][5]]);
		g(&v3, &v7, &v11, &v15, m[MSG_SCHEDULE[r][6]], m[MSG_SCHEDULE[r][7]]);
		g(&v0, &v5, &v10, &v15, m[MSG_SCHEDULE[r][8]], m[MSG_SCHEDULE[r][9]]);
		g(&v1, &v6, &v11, &v12, m[MSG_SCHEDULE[r][10]], m[MSG_SCHEDULE[r][11]]);
		g(&v2, &v7, &v8, &v13, m[MSG_SCHEDULE[r][12]], m[MSG_SCHEDULE[r][13]]);
		g(&v3, &v4, &v9, &v14, m[MSG_SCHEDULE[r][14]], m[MSG_SCHEDULE[r][15]]);
	}

	[
		v0 ^ v8,
		v1 ^ v9,
		v2 ^ v10,
		v3 ^ v11,
		v4 ^ v12,
		v5 ^ v13,
		v6 ^ v14,
		v7 ^ v15,
		v8 ^ cv[0],
		v9 ^ cv[1],
		v10 ^ cv[2],
		v11 ^ cv[3],
		v12 ^ cv[4],
		v13 ^ cv[5],
		v14 ^ cv[6],
		v15 ^ cv[7]
	]
}

struct Output {
	input_cv [8]u32,
	block [64]u8,
	block_len u8,
	counter u64,
	flags u8
}

impl Output {
	fn chaining_value(self *Self) [8]u32 {
		first_eight_words(
			compress(
				self.input_cv[..].ptr,
				self.block[..],
				self.block_len,
				self.counter,
				self.flags
			)
		)
	}

	fn root_bytes(self *Self, out []mut u8) {
		let mut counter u64 = 0;
		let mut offset usize = 0;
		for offset < out.len {
			let words = compress(
				self.input_cv[..].ptr,
				self.block[..],
				self.block_len,
				counter,
				self.flags | flag.ROOT
			);
			let rem = out.len - offset;
			if rem >= 64 {
				for let mut i usize = 0; i < 16; i += 1 {
					std.bit.endian.write.le<u32>(out[offset + i * 4..], words[i]);
				}
				offset += 64;
			} else {
				let mut block_buf [64]u8;
				for let mut i usize = 0; i < 16; i += 1 {
					std.bit.endian.write.le<u32>(block_buf[i * 4..], words[i]);
				}
				std.mem.copy(out[offset..].ptr, block_buf[..].ptr, rem);
				offset += rem;
			}
			counter += 1;
		}
	}
}

struct ChunkState {
	cv [8]u32,
	chunk_counter u64,
	buf [64]u8,
	buf_len u8,
	blocks_compressed u8,
	flags u8
}

impl ChunkState {
	fn init(key_words [8]u32, chunk_counter u64, flags u8) Self {
		let mut cs Self;
		cs.cv = key_words;
		cs.chunk_counter = chunk_counter;
		std.mem.zero(cs.buf[..].ptr, 64);
		cs.buf_len = 0;
		cs.blocks_compressed = 0;
		cs.flags = flags;
		cs
	}

	$opt.inline
	fn len(self *Self) usize {
		length.BLOCK * self.blocks_compressed cast usize + self.buf_len cast usize
	}

	$opt.inline
	fn start_flag(self *Self) u8 {
		if self.blocks_compressed == 0 { flag.START } else { 0 }
	}

	fn update(self *mut Self, input []u8) {
		let mut pos usize = 0;
		for pos < input.len {
			if self.buf_len cast usize == length.BLOCK {
				self.cv = first_eight_words(
					compress(
						self.cv[..].ptr,
						self.buf[..],
						length.BLOCK cast _,
						self.chunk_counter,
						self.flags | self.start_flag()
					)
				);
				self.blocks_compressed += 1;
				std.mem.zero(self.buf[..].ptr, 64);
				self.buf_len = 0;
			}
			// Compress full 64-byte blocks directly when buffer is empty and more bytes follow.
			if self.buf_len == 0 {
				for input.len - pos > length.BLOCK {
					self.cv = first_eight_words(
						compress(
							self.cv[..].ptr,
							input[pos..pos + length.BLOCK],
							length.BLOCK cast _,
							self.chunk_counter,
							self.flags | self.start_flag()
						)
					);
					self.blocks_compressed += 1;
					pos += length.BLOCK;
				}
			}
			let want = length.BLOCK - self.buf_len cast usize;
			let avail = input.len - pos;
			let take = if want < avail { want } else { avail };
			std.mem.copy(self.buf[self.buf_len cast usize..].ptr, input[pos..].ptr, take);
			self.buf_len += take cast _;
			pos += take;
		}
	}

	fn output(self *Self) Output {
		.{
			input_cv = self.cv,
			block = self.buf,
			block_len = self.buf_len,
			counter = self.chunk_counter,
			flags = self.flags | self.start_flag() | flag.END
		}
	}
}

mod parent {
	pub fn output(left_cv [*]u32, right_cv [*]u32, key_words [8]u32, flags u8) Output {
		let mut out Output;
		out.input_cv = key_words;
		for let mut i usize = 0; i < 8; i += 1 {
			std.bit.endian.write.le<u32>(out.block[i * 4..], left_cv[i]);
			std.bit.endian.write.le<u32>(out.block[32 + i * 4..], right_cv[i]);
		}
		out.block_len = length.BLOCK cast _;
		out.counter = 0;
		out.flags = flag.PARENT | flags;
		out
	}

	pub fn cv(left_cv [*]u32, right_cv [*]u32, key_words [8]u32, flags u8) [8]u32 {
		output(left_cv, right_cv, key_words, flags).chaining_value()
	}
}

/// Streaming BLAKE3 cryptographic hasher (standard, keyed, key-derivation, and XOF modes).
pub struct Hasher {
	chunk_state ChunkState,
	key_words [8]u32,
	cv_stack [54][8]u32,
	cv_stack_len u8,
	flags u8
}

impl Hasher {
	fn init_internal(key_words [8]u32, flags u8) Self {
		let mut h Self;
		h.key_words = key_words;
		h.chunk_state = ChunkState.init(key_words, 0, flags);
		h.cv_stack_len = 0;
		h.flags = flags;
		h
	}

	/// Initializes a standard BLAKE3-256 hasher.
	pub export fn init() Self {
		init_internal(IV, 0)
	}

	/// Initializes a keyed BLAKE3-256 hasher with a 32-byte secret `key`.
	pub export fn init_keyed(key [32]u8) Self {
		init_internal(words_from_le_bytes(key[..]), flag.KEYED)
	}

	/// Initializes a BLAKE3 key-derivation hasher for domain-separation `context`.
	pub export fn init_derive_key(context []u8) Self {
		let mut ctx_hasher = init_internal(IV, flag.derive.CONTEXT);
		ctx_hasher.update(context);
		let ctx_key = ctx_hasher.finalize();
		ctx_hasher.clear();
		init_internal(words_from_le_bytes(ctx_key[..]), flag.derive.MATERIAL)
	}

	/// Zeroizes internal key material and buffered state with volatile writes.
	pub export fn clear(self *mut Self) {
		let raw [*]mut volatile u8 = self cast _;
		for let mut i usize = 0; i < @of.size(Self); i += 1 {
			raw[i] = 0;
		}
	}

	fn push_stack(self *mut Self, cv [8]u32) {
		self.cv_stack[self.cv_stack_len cast usize] = cv;
		self.cv_stack_len += 1;
	}

	fn pop_stack(self *mut Self) [8]u32 {
		self.cv_stack_len -= 1;
		self.cv_stack[self.cv_stack_len cast usize]
	}

	fn add_chunk_chaining_value(self *mut Self, new_cv [8]u32, total_chunks u64) {
		let mut cv = new_cv;
		let mut chunks = total_chunks;
		for (chunks & 1) == 0 {
			let left = self.pop_stack();
			cv = parent.cv(left[..].ptr, cv[..].ptr, self.key_words, self.flags);
			chunks >>= 1;
		}
		self.push_stack(cv);
	}

	fn root_output(self *Self) Output {
		let mut out = self.chunk_state.output();
		let mut parent_nodes = self.cv_stack_len cast usize;
		for parent_nodes > 0 {
			parent_nodes -= 1;
			let right_cv = out.chaining_value();
			out = parent.output(
				self.cv_stack[parent_nodes][..].ptr,
				right_cv[..].ptr,
				self.key_words,
				self.flags
			);
		}
		out
	}

	/// Feeds `input` bytes into the streaming hasher.
	pub export fn update(self *mut Self, input []u8) {
		let mut pos usize = 0;
		for pos < input.len {
			if self.chunk_state.len() == length.CHUNK {
				let total_chunks = self.chunk_state.chunk_counter + 1;
				self.add_chunk_chaining_value(
					self.chunk_state.output().chaining_value(),
					total_chunks
				);
				self.chunk_state = ChunkState.init(self.key_words, total_chunks, self.flags);
			}
			let want = length.CHUNK - self.chunk_state.len();
			let avail = input.len - pos;
			let take = if want < avail { want } else { avail };
			self.chunk_state.update(input[pos..pos + take]);
			pos += take;
		}
	}

	/// Finalizes the hash and writes `out.len` XOF output bytes into `out`.
	pub export fn finalize_into(self *Self, out []mut u8) {
		self.root_output().root_bytes(out);
	}

	/// Finalizes the hash and returns the 32-byte digest.
	pub export fn finalize(self *Self) [32]u8 {
		let mut digest [32]u8;
		self.finalize_into(digest[..]);
		digest
	}
}

/// Computes the 32-byte BLAKE3-256 digest of `data`.
pub export fn hash(data []u8) [32]u8 {
	let mut h = Hasher.init();
	h.update(data);
	h.finalize()
}

/// Computes the 32-byte keyed BLAKE3-256 MAC of `data` using `key`.
pub export fn keyed(key [32]u8, data []u8) [32]u8 {
	let mut h = Hasher.init_keyed(key);
	h.update(data);
	let out = h.finalize();
	h.clear();
	out
}

/// Derives a 32-byte key from domain-separation `context` and input key `material`.
pub export fn derive_key(context []u8, material []u8) [32]u8 {
	let mut h = Hasher.init_derive_key(context);
	h.update(material);
	let out = h.finalize();
	h.clear();
	out
}
