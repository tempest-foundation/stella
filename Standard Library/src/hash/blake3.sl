mod std.hash.blake3;
import "std/bit/rotate.sl";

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
}

const let IV [8]u32 = [
	0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
	0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19
];

const let MSG_PERMUTATION [16]usize = [
	2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8
];

mod le {
	pub fn decode(src [*]u8, offset usize) u32 {
		(src[offset] cast u32)
			| ((src[offset + 1] cast u32) << 8)
			| ((src[offset + 2] cast u32) << 16)
			| ((src[offset + 3] cast u32) << 24)
	}

	pub fn encode(dst [*]mut u8, offset usize, val u32) {
		dst[offset] = (val & 0xFF) cast u8;
		dst[offset + 1] = ((val >> 8) & 0xFF) cast u8;
		dst[offset + 2] = ((val >> 16) & 0xFF) cast u8;
		dst[offset + 3] = ((val >> 24) & 0xFF) cast u8;
	}
}

fn words_from_le_bytes(src [*]u8, dst [*]mut u32) {
	for let mut i usize = 0; i < 8; i += 1 {
		dst[i] = le.decode(src, i * 4);
	}
}

fn first_eight_words(words [*]u32) [8]u32 {
	let mut out [8]u32;
	for let mut i usize = 0; i < 8; i += 1 {
		out[i] = words[i];
	}
	out
}

fn g(
	state [*]mut u32,
	a usize,
	b usize,
	c usize,
	d usize,
	mx u32,
	my u32
) {
	state[a] = state[a] +% state[b] +% mx;
	state[d] = std.bit.rotate.right<u32>(state[d] ^ state[a], 16);
	state[c] = state[c] +% state[d];
	state[b] = std.bit.rotate.right<u32>(state[b] ^ state[c], 12);
	state[a] = state[a] +% state[b] +% my;
	state[d] = std.bit.rotate.right<u32>(state[d] ^ state[a], 8);
	state[c] = state[c] +% state[d];
	state[b] = std.bit.rotate.right<u32>(state[b] ^ state[c], 7);
}

fn round_fn(state [*]mut u32, m [*]u32) {
	g(state, 0, 4, 8, 12, m[0], m[1]);
	g(state, 1, 5, 9, 13, m[2], m[3]);
	g(state, 2, 6, 10, 14, m[4], m[5]);
	g(state, 3, 7, 11, 15, m[6], m[7]);
	g(state, 0, 5, 10, 15, m[8], m[9]);
	g(state, 1, 6, 11, 12, m[10], m[11]);
	g(state, 2, 7, 8, 13, m[12], m[13]);
	g(state, 3, 4, 9, 14, m[14], m[15]);
}

fn permute(m [*]mut u32) {
	let mut permuted [16]u32;
	for let mut i usize = 0; i < 16; i += 1 {
		permuted[i] = m[MSG_PERMUTATION[i]];
	}
	for let mut i usize = 0; i < 16; i += 1 {
		m[i] = permuted[i];
	}
}

fn compress(
	cv [*]u32,
	block [*]u8,
	block_len u8,
	counter u64,
	flags u8
) [16]u32 {
	let mut m [16]u32;
	for let mut i usize = 0; i < 16; i += 1 {
		m[i] = le.decode(block, i * 4);
	}
	let mut state [16]u32 = [
		cv[0], cv[1], cv[2], cv[3],
		cv[4], cv[5], cv[6], cv[7],
		IV[0], IV[1], IV[2], IV[3],
		(counter & 0xFFFFFFFF) cast u32,
		((counter >> 32) & 0xFFFFFFFF) cast u32,
		block_len cast u32,
		flags cast u32
	];

	round_fn(state[..].ptr, m[..].ptr);
	permute(m[..].ptr);
	round_fn(state[..].ptr, m[..].ptr);
	permute(m[..].ptr);
	round_fn(state[..].ptr, m[..].ptr);
	permute(m[..].ptr);
	round_fn(state[..].ptr, m[..].ptr);
	permute(m[..].ptr);
	round_fn(state[..].ptr, m[..].ptr);
	permute(m[..].ptr);
	round_fn(state[..].ptr, m[..].ptr);
	permute(m[..].ptr);
	round_fn(state[..].ptr, m[..].ptr);

	for let mut i usize = 0; i < 8; i += 1 {
		state[i] ^= state[i + 8];
		state[i + 8] ^= cv[i];
	}
	state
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
		let words = compress(
			self.input_cv[..].ptr,
			self.block[..].ptr,
			self.block_len,
			self.counter,
			self.flags
		);
		first_eight_words(words[..].ptr)
	}

	fn root_bytes(self *Self, out [*]mut u8, out_len usize) {
		let mut counter u64 = 0;
		let mut offset usize = 0;
		for offset < out_len {
			let words = compress(
				self.input_cv[..].ptr,
				self.block[..].ptr,
				self.block_len,
				counter,
				self.flags | flag.ROOT
			);
			let mut block_buf [64]u8;
			for let mut i usize = 0; i < 16; i += 1 {
				le.encode(block_buf[..].ptr, i * 4, words[i]);
			}
			let rem = out_len - offset;
			let take = if rem < 64 { rem } else { 64 };
			for let mut i usize = 0; i < take; i += 1 {
				out[offset + i] = block_buf[i];
			}
			offset += take;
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
	fn init(key_words [*]u32, chunk_counter u64, flags u8) ChunkState {
		let mut cs ChunkState;
		for let mut i usize = 0; i < 8; i += 1 {
			cs.cv[i] = key_words[i];
		}
		cs.chunk_counter = chunk_counter;
		for let mut i usize = 0; i < 64; i += 1 {
			cs.buf[i] = 0;
		}
		cs.buf_len = 0;
		cs.blocks_compressed = 0;
		cs.flags = flags;
		cs
	}

	fn len(self *Self) usize {
		(length.BLOCK * (self.blocks_compressed cast usize)) + (self.buf_len cast usize)
	}

	fn start_flag(self *Self) u8 {
		if self.blocks_compressed == 0 { flag.START } else { 0 }
	}

	fn update(self *mut Self, input []u8) {
		let mut pos usize = 0;
		for pos < input.len {
			if (self.buf_len cast usize) == length.BLOCK {
				let block_flags = self.flags | self.start_flag();
				let words = compress(
					self.cv[..].ptr,
					self.buf[..].ptr,
					length.BLOCK cast u8,
					self.chunk_counter,
					block_flags
				);
				self.cv = first_eight_words(words[..].ptr);
				self.blocks_compressed += 1;
				for let mut i usize = 0; i < 64; i += 1 {
					self.buf[i] = 0;
				}
				self.buf_len = 0;
			}
			let want = length.BLOCK - (self.buf_len cast usize);
			let avail = input.len - pos;
			let take = if want < avail { want } else { avail };
			for let mut i usize = 0; i < take; i += 1 {
				self.buf[(self.buf_len cast usize) + i] = input[pos + i];
			}
			self.buf_len += take cast u8;
			pos += take;
		}
	}

	fn output(self *Self) Output {
		let mut out Output;
		for let mut i usize = 0; i < 8; i += 1 {
			out.input_cv[i] = self.cv[i];
		}
		for let mut i usize = 0; i < 64; i += 1 {
			out.block[i] = self.buf[i];
		}
		out.block_len = self.buf_len;
		out.counter = self.chunk_counter;
		out.flags = self.flags | self.start_flag() | flag.END;
		out
	}
}

mod parent {
	pub fn output(
		left_cv [*]u32,
		right_cv [*]u32,
		key_words [*]u32,
		flags u8
	) Output {
		let mut out Output;
		for let mut i usize = 0; i < 8; i += 1 {
			out.input_cv[i] = key_words[i];
			le.encode(out.block[..].ptr, i * 4, left_cv[i]);
			le.encode(out.block[..].ptr, 32 + i * 4, right_cv[i]);
		}
		out.block_len = length.BLOCK cast u8;
		out.counter = 0;
		out.flags = flag.PARENT | flags;
		out
	}

	pub fn cv(
		left_cv [*]u32,
		right_cv [*]u32,
		key_words [*]u32,
		flags u8
	) [8]u32 {
		let out = output(left_cv, right_cv, key_words, flags);
		out.chaining_value()
	}
}

/// Streaming BLAKE3-256 cryptographic hasher.
pub struct Hasher {
	chunk_state ChunkState,
	key_words [8]u32,
	cv_stack [54][8]u32,
	cv_stack_len u8,
	flags u8
}

impl Hasher {
	fn init_internal(key_words [*]u32, flags u8) Hasher {
		let mut h Hasher;
		for let mut i usize = 0; i < 8; i += 1 {
			h.key_words[i] = key_words[i];
		}
		h.chunk_state = ChunkState.init(key_words, 0, flags);
		h.cv_stack_len = 0;
		h.flags = flags;
		h
	}

	/// Initializes a standard BLAKE3-256 hasher.
	pub fn init() Hasher {
		init_internal(IV[..].ptr, 0)
	}

	/// Initializes a keyed BLAKE3-256 hasher with a 32-byte secret `key`.
	pub fn init_keyed(key [*]u8) Hasher {
		let mut kw [8]u32;
		words_from_le_bytes(key, kw[..].ptr);
		init_internal(kw[..].ptr, flag.KEYED)
	}

	fn push_stack(self *mut Self, cv [*]u32) {
		let idx = self.cv_stack_len cast usize;
		for let mut i usize = 0; i < 8; i += 1 {
			self.cv_stack[idx][i] = cv[i];
		}
		self.cv_stack_len += 1;
	}

	fn pop_stack(self *mut Self) [8]u32 {
		self.cv_stack_len -= 1;
		let idx = self.cv_stack_len cast usize;
		let mut cv [8]u32;
		for let mut i usize = 0; i < 8; i += 1 {
			cv[i] = self.cv_stack[idx][i];
		}
		cv
	}

	fn add_chunk_chaining_value(self *mut Self, new_cv [8]u32, total_chunks u64) {
		let mut cv = new_cv;
		let mut chunks = total_chunks;
		for (chunks & 1) == 0 {
			let left = self.pop_stack();
			cv = parent.cv(left[..].ptr, cv[..].ptr, self.key_words[..].ptr, self.flags);
			chunks >>= 1;
		}
		self.push_stack(cv[..].ptr);
	}

	/// Feeds `input` bytes into the streaming hasher.
	pub fn update(self *mut Self, input []u8) {
		let mut pos usize = 0;
		for pos < input.len {
			if self.chunk_state.len() == length.CHUNK {
				let chunk_cv = self.chunk_state.output().chaining_value();
				let total_chunks = self.chunk_state.chunk_counter + 1;
				self.add_chunk_chaining_value(chunk_cv, total_chunks);
				self.chunk_state = ChunkState.init(
					self.key_words[..].ptr,
					total_chunks,
					self.flags
				);
			}
			let want = length.CHUNK - self.chunk_state.len();
			let avail = input.len - pos;
			let take = if want < avail { want } else { avail };
			self.chunk_state.update(input[pos..(pos + take)]);
			pos += take;
		}
	}

	/// Finalizes the hash and returns the 32-byte digest.
	pub fn finalize(self *Self) [32]u8 {
		let mut out = self.chunk_state.output();
		let mut parent_nodes = self.cv_stack_len cast usize;
		for parent_nodes > 0 {
			parent_nodes -= 1;
			let right_cv = out.chaining_value();
			out = parent.output(
				self.cv_stack[parent_nodes][..].ptr,
				right_cv[..].ptr,
				self.key_words[..].ptr,
				self.flags
			);
		}
		let mut digest [32]u8;
		out.root_bytes(digest[..].ptr, length.DIGEST);
		digest
	}
}

/// Computes the 32-byte BLAKE3-256 digest of `data`.
pub export fn hash(data []u8) [32]u8 {
	let mut h = Hasher.init();
	h.update(data);
	h.finalize()
}
