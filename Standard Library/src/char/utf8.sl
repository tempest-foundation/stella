mod std.char.utf8;
import "std/bit/endian.sl";
import "std/err.sl";

/// Maximum valid Unicode scalar value (`U+10FFFF`).
pub export const let MAX_CODEPOINT u32 = 0x10ffff;

/// Unicode replacement character (`U+FFFD`).
pub export const let REPLACEMENT u32 = 0xfffd;

/// A decoded Unicode scalar value and its UTF-8 byte length (`1..=4`).
pub struct Decoded {
	pub codepoint u32,
	pub len usize
}

/// Reports whether `cp` is a valid Unicode scalar value (excluding UTF-16 surrogates).
$[opt.inline, fn.pure]
pub export fn is_valid_scalar(cp u32) bool {
	cp <= MAX_CODEPOINT && (cp < 0xd800 || cp > 0xdfff)
}

/// Returns the UTF-8 encoded byte length of `cp` (`1..=4`), or `0` if invalid.
$[opt.inline, fn.pure]
pub export fn encoded_len(cp u32) usize {
	if !is_valid_scalar(cp) {
		return 0;
	}
	if cp <= 0x7f {
		return 1;
	}
	if cp <= 0x7ff {
		return 2;
	}
	if cp <= 0xffff {
		return 3;
	}
	4
}

/// Returns the expected UTF-8 sequence length (`1..=4`) from its leading byte, or `0` if invalid.
$[opt.inline, fn.pure]
pub export fn sequence_len(first u8) usize {
	if first < 0x80 {
		return 1;
	}
	if first >= 0xc2 && first <= 0xdf {
		return 2;
	}
	if first >= 0xe0 && first <= 0xef {
		return 3;
	}
	if first >= 0xf0 && first <= 0xf4 {
		return 4;
	}
	0
}

$[opt.inline, fn.pure]
fn is_cont(b u8) bool {
	(b & 0xc0) == 0x80
}

/// Decodes one RFC 3629 UTF-8 scalar value from the start of `bytes`.
pub export fn decode(bytes []u8) std.err.Result<Decoded, std.err.Code> {
	if bytes.len == 0 {
		return .Err(.EndOfFile);
	}
	let b0 = bytes[0];
	if b0 < 0x80 {
		return .Ok(.{ codepoint = b0 cast u32, len = 1 });
	}
	if b0 >= 0xc2 && b0 <= 0xdf {
		if bytes.len < 2 {
			return .Err(.InvalidUtf8);
		}
		let b1 = bytes[1];
		if !is_cont(b1) {
			return .Err(.InvalidUtf8);
		}
		let cp = (((b0 & 0x1f) cast u32) << 6) | ((b1 & 0x3f) cast u32);
		return .Ok(.{ codepoint = cp, len = 2 });
	}
	if b0 >= 0xe0 && b0 <= 0xef {
		if bytes.len < 3 {
			return .Err(.InvalidUtf8);
		}
		let b1 = bytes[1];
		let b2 = bytes[2];
		if !is_cont(b1) || !is_cont(b2) {
			return .Err(.InvalidUtf8);
		}
		if (b0 == 0xe0 && b1 < 0xa0) || (b0 == 0xed && b1 >= 0xa0) {
			return .Err(.InvalidUtf8);
		}
		let cp = (((b0 & 0x0f) cast u32) << 12)
			| (((b1 & 0x3f) cast u32) << 6)
			| ((b2 & 0x3f) cast u32);
		return .Ok(.{ codepoint = cp, len = 3 });
	}
	if b0 >= 0xf0 && b0 <= 0xf4 {
		if bytes.len < 4 {
			return .Err(.InvalidUtf8);
		}
		let b1 = bytes[1];
		let b2 = bytes[2];
		let b3 = bytes[3];
		if !is_cont(b1) || !is_cont(b2) || !is_cont(b3) {
			return .Err(.InvalidUtf8);
		}
		if (b0 == 0xf0 && b1 < 0x90) || (b0 == 0xf4 && b1 >= 0x90) {
			return .Err(.InvalidUtf8);
		}
		let cp = (((b0 & 0x07) cast u32) << 18)
			| (((b1 & 0x3f) cast u32) << 12)
			| (((b2 & 0x3f) cast u32) << 6)
			| ((b3 & 0x3f) cast u32);
		return .Ok(.{ codepoint = cp, len = 4 });
	}
	.Err(.InvalidUtf8)
}

/// Encodes Unicode scalar value `cp` into `dst`, returning the number of bytes written (`1..=4`).
pub export fn encode(cp u32, dst []mut u8) std.err.Result<usize, std.err.Code> {
	let need = encoded_len(cp);
	if need == 0 {
		return .Err(.InvalidUtf8);
	}
	if dst.len < need {
		return .Err(.BufferTooSmall);
	}
	if need == 1 {
		dst[0] = cp cast u8;
	} else if need == 2 {
		dst[0] = (0xc0 | (cp >> 6)) cast u8;
		dst[1] = (0x80 | (cp & 0x3f)) cast u8;
	} else if need == 3 {
		dst[0] = (0xe0 | (cp >> 12)) cast u8;
		dst[1] = (0x80 | ((cp >> 6) & 0x3f)) cast u8;
		dst[2] = (0x80 | (cp & 0x3f)) cast u8;
	} else {
		dst[0] = (0xf0 | (cp >> 18)) cast u8;
		dst[1] = (0x80 | ((cp >> 12) & 0x3f)) cast u8;
		dst[2] = (0x80 | ((cp >> 6) & 0x3f)) cast u8;
		dst[3] = (0x80 | (cp & 0x3f)) cast u8;
	}
	.Ok(need)
}

/// Reports whether `bytes` contains strictly valid RFC 3629 UTF-8.
pub export fn validate(bytes []u8) bool {
	let mut i usize = 0;
	for i < bytes.len {
		for i + 8 <= bytes.len {
			let word = std.bit.endian.read.le<u64>(bytes[i..(i + 8)]);
			if (word & 0x8080808080808080) != 0 {
				break;
			}
			i += 8;
		}
		if i >= bytes.len {
			break;
		}
		if bytes[i] < 0x80 {
			i += 1;
			continue;
		}
		match decode(bytes[i..bytes.len]) {
			.Ok(d) => i += d.len,
			.Err(_) => return false
		}
	}
	true
}

/// Counts the number of Unicode scalar values in `bytes`, failing on invalid UTF-8.
pub export fn count(bytes []u8) std.err.Result<usize, std.err.Code> {
	let mut i usize = 0;
	let mut total usize = 0;
	for i < bytes.len {
		if bytes[i] < 0x80 {
			i += 1;
			total += 1;
			continue;
		}
		match decode(bytes[i..bytes.len]) {
			.Ok(d) => {
				i += d.len;
				total += 1;
			}
			.Err(e) => return .Err(e)
		}
	}
	.Ok(total)
}
