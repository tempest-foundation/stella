mod std.hash.fnv;

/// FNV-1a hashing constants and functions.
pub mod v1a {
	/// FNV-1a 32-bit hashing constants and function.
	pub mod bits32 {
		/// FNV-1a 32-bit offset basis.
		pub export const let OFFSET u32 = 2166136261;

		/// FNV-1a 32-bit prime.
		pub export const let PRIME u32 = 16777619;

		/// Computes the 32-bit FNV-1a hash of `data`.
		pub export fn hash(data []u8) u32 {
			let mut h = OFFSET;
			for let mut i usize = 0; i < data.len; i += 1 {
				h = (h ^ (data[i] cast u32)) *% PRIME;
			}
			h
		}
	}

	/// FNV-1a 64-bit hashing constants and function.
	pub mod bits64 {
		/// FNV-1a 64-bit offset basis.
		pub export const let OFFSET u64 = 14695981039346656037;

		/// FNV-1a 64-bit prime.
		pub export const let PRIME u64 = 1099511628211;

		/// Computes the 64-bit FNV-1a hash of `data`.
		pub export fn hash(data []u8) u64 {
			let mut h = OFFSET;
			for let mut i usize = 0; i < data.len; i += 1 {
				h = (h ^ (data[i] cast u64)) *% PRIME;
			}
			h
		}
	}
}
