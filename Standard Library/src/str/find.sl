mod std.str.find;
import "std/char/ascii/to.sl";
import "std/err.sl";
import "std/mem/allocator.sl";

mod word {
	pub const let SIZE usize = @of.size(usize);
	pub const let MASK usize = SIZE - 1;
	pub const let ONES usize = std.mem.MAX_USIZE / 255;
	pub const let HIGHS usize = ONES * 128;
}

$[opt.inline, fn.pure]
fn has_zero_byte(w usize) bool {
	((w -% word.ONES) & ~w & word.HIGHS) != 0
}

$[opt.inline, fn.pure]
fn normalize(byte u8, ignore_case bool) u8 {
	if ignore_case { std.char.ascii.to.lower(byte) } else { byte }
}

/// Finds the critical suffix and its period for the Two-Way algorithm.
fn max_suffix(
	needle []u8,
	reverse bool,
	ignore_case bool,
	period_out *mut usize
) usize {
	let needle_length = needle.len;
	let mut suffix_start usize = 0;
	let mut candidate_start usize = 0;
	let mut match_length usize = 1;
	let mut period usize = 1;

	for candidate_start < needle_length
		&& match_length < needle_length - candidate_start {
		let suffix_byte = normalize(needle[suffix_start + match_length - 1], ignore_case);
		let candidate_byte = normalize(needle[candidate_start + match_length], ignore_case);

		let is_smaller = if reverse {
			candidate_byte > suffix_byte
		} else {
			candidate_byte < suffix_byte
		};

		if is_smaller {
			candidate_start += match_length;
			match_length = 1;
			period = candidate_start + 1 - suffix_start;
		} else if suffix_byte == candidate_byte {
			if match_length == period {
				candidate_start += period;
				match_length = 1;
			} else {
				match_length += 1;
			}
		} else {
			suffix_start = candidate_start + 1;
			candidate_start = suffix_start;
			match_length = 1;
			period = 1;
		}
	}

	*period_out = period;
	suffix_start
}

/// Finds the starting byte index of `needle` within `haystack` using the Two-Way algorithm.
pub export fn index(
	haystack []u8,
	needle []u8,
	ignore_case bool = false
) std.err.Option<usize> {
	let needle_length = needle.len;
	let haystack_length = haystack.len;

	if needle_length == 0 {
		return .Some(0);
	}
	if haystack_length < needle_length {
		return .None;
	}

	if needle_length == 1 {
		if !ignore_case {
			return byte.index(haystack, needle[0]);
		}
		let target = std.char.ascii.to.lower(needle[0]);
		for let mut i usize = 0; i < haystack_length; i += 1 {
			if std.char.ascii.to.lower(haystack[i]) == target {
				return .Some(i);
			}
		}
		return .None;
	}

	let mut period1 usize = 0;
	let mut period2 usize = 0;
	let suffix1 = max_suffix(needle, false, ignore_case, &period1);
	let suffix2 = max_suffix(needle, true, ignore_case, &period2);

	let mut critical_position usize = 0;
	let mut period usize = 0;
	if suffix1 > suffix2 {
		critical_position = suffix1;
		period = period1;
	} else {
		critical_position = suffix2;
		period = period2;
	}

	let mut is_periodic = period <= needle_length - critical_position;
	if is_periodic {
		for let mut i usize = 0; i < critical_position; i += 1 {
			if normalize(needle[i], ignore_case) != normalize(needle[period + i], ignore_case) {
				is_periodic = false;
				break;
			}
		}
	}

	if !is_periodic {
		let right_len = needle_length - critical_position;
		period = (if critical_position > right_len { critical_position } else { right_len }) + 1;
	}

	let mut i usize = 0;
	let mut memory usize = 0;

	for i <= haystack_length - needle_length {
		let mut right = if critical_position < memory { memory } else { critical_position };

		for right < needle_length; right += 1 {
			if normalize(haystack[i + right], ignore_case)
				!= normalize(needle[right], ignore_case) {
				break;
			}
		}

		if right < needle_length {
			i += right - critical_position + 1;
			memory = 0;
		} else {
			let mut left = critical_position;
			let mut is_match = true;

			for left > memory {
				left -= 1;
				if normalize(haystack[i + left], ignore_case)
					!= normalize(needle[left], ignore_case) {
					is_match = false;
					break;
				}
			}

			if is_match {
				return .Some(i);
			}

			i += period;
			memory = if is_periodic { needle_length - period } else { 0 };
		}
	}

	.None
}

/// Finds `needle` within `haystack` using the Two-Way algorithm, returning the matching slice.
pub export fn substring(
	haystack []u8,
	needle []u8,
	ignore_case bool = false
) std.err.Option<[]u8> {
	match index(haystack, needle, ignore_case) {
		.Some(pos) => .Some(haystack[pos .. pos + needle.len]),
		.None => .None
	}
}

/// Single-byte and byte-set search helpers.
pub mod byte {
	/// Returns the index of the first occurrence of `target` in `s`, or `None`.
	pub export fn index(s []u8, target u8) std.err.Option<usize> {
		let n = s.len;
		let mut i usize = 0;
		if n >= word.SIZE * 2 {
			let base usize = s.ptr cast _;
			let lead = (word.SIZE - (base & word.MASK)) & word.MASK;
			for i < lead {
				if s[i] == target {
					return .Some(i);
				}
				i += 1;
			}
			let pat = (target cast usize) *% word.ONES;
			let wp [*]usize = (s.ptr + i) cast _;
			let words = (n - i) / word.SIZE;
			let mut w usize = 0;
			for w < words {
				if has_zero_byte(wp[w] ^ pat) {
					let off = i + w * word.SIZE;
					for let mut k usize = 0; k < word.SIZE; k += 1 {
						if s[off + k] == target {
							return .Some(off + k);
						}
					}
				}
				w += 1;
			}
			i += words * word.SIZE;
		}
		for i < n {
			if s[i] == target {
				return .Some(i);
			}
			i += 1;
		}
		.None
	}

	/// Returns the index of the last occurrence of `target` in `s`, or `None`.
	pub export fn last_index(s []u8, target u8) std.err.Option<usize> {
		let mut i = s.len;
		for i > 0 {
			i -= 1;
			if s[i] == target {
				return .Some(i);
			}
		}
		.None
	}

	/// Returns the tail slice starting at the first occurrence of `target`, or `None`.
	pub export fn first(s []u8, target u8) std.err.Option<[]u8> {
		match index(s, target) {
			.Some(pos) => .Some(s[pos..]),
			.None => .None
		}
	}

	/// Returns the tail slice starting at the last occurrence of `target`, or `None`.
	pub export fn last(s []u8, target u8) std.err.Option<[]u8> {
		match last_index(s, target) {
			.Some(pos) => .Some(s[pos..]),
			.None => .None
		}
	}

	/// Returns the index of the first byte in `s` contained in `accept`, or `None`.
	pub export fn any_index(s []u8, accept []u8) std.err.Option<usize> {
		if s.len == 0 || accept.len == 0 {
			return .None;
		}
		if accept.len == 1 {
			return index(s, accept[0]);
		}
		let mut table [4]u64 = [0, 0, 0, 0];
		for let mut j usize = 0; j < accept.len; j += 1 {
			let b = accept[j] cast usize;
			table[b >> 6] |= (1 cast u64) << ((b & 63) cast u64);
		}
		for let mut i usize = 0; i < s.len; i += 1 {
			let b = s[i] cast usize;
			if (table[b >> 6] & ((1 cast u64) << ((b & 63) cast u64))) != 0 {
				return .Some(i);
			}
		}
		.None
	}

	/// Returns the tail slice starting at the first byte in `s` contained in `accept`,
	/// or `None`.
	pub export fn any(s []u8, accept []u8) std.err.Option<[]u8> {
		match any_index(s, accept) {
			.Some(pos) => .Some(s[pos..]),
			.None => .None
		}
	}
}
