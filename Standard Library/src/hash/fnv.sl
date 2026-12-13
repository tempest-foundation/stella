mod std.hash.fnv;
import "./trait.sl";

/// FNV-1a hashing constants, functions, and streaming hashers.
pub mod v1a {
	/// FNV-1a 32-bit hashing constants, function, and streaming hasher.
	pub mod bits32 {
		/// FNV-1a 32-bit offset basis.
		pub export const let OFFSET u32 = 2166136261;

		/// FNV-1a 32-bit prime.
		pub export const let PRIME u32 = 16777619;

		/// Streaming 32-bit FNV-1a hasher.
		pub struct Hasher {
			state u32
		}

		impl Hasher {
			/// Initializes a 32-bit FNV-1a hasher with `OFFSET`.
			$opt.inline
			pub export fn init() Self {
				.{ state = OFFSET }
			}

			/// Returns the current 32-bit digest.
			$opt.inline
			pub export fn digest(self *Self) u32 {
				self.state
			}
		}

		impl std.hash.Hasher for Hasher {
			/// Feeds `bytes` into the 32-bit FNV-1a state.
			pub export fn write(self *mut Self, bytes []u8) {
				let mut h = self.state;
				for let mut i usize = 0; i < bytes.len; i += 1 {
					h = (h ^ bytes[i] cast u32) *% PRIME;
				}
				self.state = h;
			}

			/// Returns the finalized 32-bit digest zero-extended to `u64`.
			$opt.inline
			pub export fn finish(self *Self) u64 {
				self.state cast u64
			}
		}

		/// Computes the 32-bit FNV-1a hash of `data`.
		pub export fn hash(data []u8) u32 {
			let mut h = OFFSET;
			for let mut i usize = 0; i < data.len; i += 1 {
				h = (h ^ data[i] cast u32) *% PRIME;
			}
			h
		}
	}

	/// FNV-1a 64-bit hashing constants, function, and streaming hasher.
	pub mod bits64 {
		/// FNV-1a 64-bit offset basis.
		pub export const let OFFSET u64 = 14695981039346656037;

		/// FNV-1a 64-bit prime.
		pub export const let PRIME u64 = 1099511628211;

		/// Streaming 64-bit FNV-1a hasher.
		pub struct Hasher {
			state u64
		}

		impl Hasher {
			/// Initializes a 64-bit FNV-1a hasher with `OFFSET`.
			$opt.inline
			pub export fn init() Self {
				.{ state = OFFSET }
			}
		}

		impl std.hash.Hasher for Hasher {
			/// Feeds `bytes` into the 64-bit FNV-1a state.
			pub export fn write(self *mut Self, bytes []u8) {
				let mut h = self.state;
				for let mut i usize = 0; i < bytes.len; i += 1 {
					h = (h ^ bytes[i] cast u64) *% PRIME;
				}
				self.state = h;
			}

			/// Returns the finalized 64-bit digest.
			$opt.inline
			pub export fn finish(self *Self) u64 {
				self.state
			}
		}

		/// Computes the 64-bit FNV-1a hash of `data`.
		pub export fn hash(data []u8) u64 {
			let mut h = OFFSET;
			for let mut i usize = 0; i < data.len; i += 1 {
				h = (h ^ data[i] cast u64) *% PRIME;
			}
			h
		}
	}
}
