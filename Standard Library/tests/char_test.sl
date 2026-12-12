mod tests.char;
import "harness.sl";
import "std/char.sl";

/// Runs exhaustive ASCII and RFC 3629 UTF-8 unit tests for `std.char`.
pub fn run(s *mut tests.harness.Suite) {
	// Exhaustive 0..255 verification of every ASCII classifier and converter.
	let mut all_ascii_ok = true;
	for let mut v usize = 0; v < 256; v += 1 {
		let c = v cast u8;
		let exp_digit = c >= ('0' cast u8) && c <= ('9' cast u8);
		let exp_lower = c >= ('a' cast u8) && c <= ('z' cast u8);
		let exp_upper = c >= ('A' cast u8) && c <= ('Z' cast u8);
		let exp_alpha = exp_lower || exp_upper;
		let exp_alnum = exp_alpha || exp_digit;
		let exp_blank = c == (' ' cast u8) || c == ('\t' cast u8);
		let exp_cntrl = c < 0x20 || c == 0x7f;
		let exp_graph = c >= 0x21 && c <= 0x7e;
		let exp_print = c >= 0x20 && c <= 0x7e;
		let exp_punct = exp_graph && !exp_alnum;
		let exp_space = c == (' ' cast u8)
			|| c == ('\t' cast u8)
			|| c == ('\n' cast u8)
			|| c == ('\r' cast u8)
			|| c == 0x0b
			|| c == 0x0c;
		let exp_xdigit = exp_digit
			|| (c >= ('a' cast u8) && c <= ('f' cast u8))
			|| (c >= ('A' cast u8) && c <= ('F' cast u8));
		let exp_ascii = c <= 0x7f;

		if std.char.ascii.is.digit(c) != exp_digit
			|| std.char.ascii.is.lower(c) != exp_lower
			|| std.char.ascii.is.upper(c) != exp_upper
			|| std.char.ascii.is.alpha(c) != exp_alpha
			|| std.char.ascii.is.alnum(c) != exp_alnum
			|| std.char.ascii.is.blank(c) != exp_blank
			|| std.char.ascii.is.cntrl(c) != exp_cntrl
			|| std.char.ascii.is.graph(c) != exp_graph
			|| std.char.ascii.is.print(c) != exp_print
			|| std.char.ascii.is.punct(c) != exp_punct
			|| std.char.ascii.is.space(c) != exp_space
			|| std.char.ascii.is.xdigit(c) != exp_xdigit
			|| std.char.ascii.is.ascii(c) != exp_ascii {
			all_ascii_ok = false;
		}
		let exp_to_lower = if exp_upper { c + 32 } else { c };
		let exp_to_upper = if exp_lower { c - 32 } else { c };
		if std.char.ascii.to.lower(c) != exp_to_lower
			|| std.char.ascii.to.upper(c) != exp_to_upper
			|| std.char.ascii.to.ascii(c) != (c & 0x7f) {
			all_ascii_ok = false;
		}
	}
	s.check(all_ascii_ok, "char: exhaustive 0..255 ASCII classifiers & case conversion");

	s.check(std.char.ascii.to.digit_value('7' cast u8).unwrap() == 7, "char: digit_value '7'");
	s.check(std.char.ascii.to.digit_value('a' cast u8).is_none(), "char: digit_value 'a' None");
	s.check(std.char.ascii.to.hex_value('9' cast u8).unwrap() == 9, "char: hex_value '9'");
	s.check(std.char.ascii.to.hex_value('a' cast u8).unwrap() == 10, "char: hex_value 'a'");
	s.check(std.char.ascii.to.hex_value('F' cast u8).unwrap() == 15, "char: hex_value 'F'");
	s.check(std.char.ascii.to.hex_value('g' cast u8).is_none(), "char: hex_value 'g' None");

	// UTF-8 scalar validation & encode/decode round-trips (1, 2, 3, 4 bytes + boundaries).
	s.check(std.char.utf8.is_valid_scalar(0), "char: U+0000 valid");
	s.check(std.char.utf8.is_valid_scalar(0xd7ff), "char: U+D7FF valid");
	s.check(!std.char.utf8.is_valid_scalar(0xd800), "char: U+D800 surrogate rejected");
	s.check(!std.char.utf8.is_valid_scalar(0xdfff), "char: U+DFFF surrogate rejected");
	s.check(std.char.utf8.is_valid_scalar(0xe000), "char: U+E000 valid");
	s.check(std.char.utf8.is_valid_scalar(0x10ffff), "char: U+10FFFF valid");
	s.check(!std.char.utf8.is_valid_scalar(0x110000), "char: U+110000 rejected");

	let cps = [
		0x00 cast u32,
		0x7f,
		0x80,
		0x00fc,
		0x07ff,
		0x0800,
		0x20ac,
		0xffff,
		0x10000,
		0x1f680,
		0x10ffff
	];
	let lens = [1 cast usize, 1, 2, 2, 2, 3, 3, 3, 4, 4, 4];
	let mut roundtrip_ok = true;
	let mut enc [4]u8;
	for let mut i usize = 0; i < cps.len; i += 1 {
		let n = match std.char.utf8.encode(cps[i], enc[..]) {
			.Ok(v) => v,
			.Err(_) => {
				roundtrip_ok = false;
				continue;
			}
		};
		if n != lens[i] || std.char.utf8.sequence_len(enc[0]) != n {
			roundtrip_ok = false;
			continue;
		}
		match std.char.utf8.decode(enc[0..n]) {
			.Ok(d) => {
				if d.codepoint != cps[i] || d.len != n {
					roundtrip_ok = false;
				}
			}
			.Err(_) => roundtrip_ok = false
		}
	}
	s.check(roundtrip_ok, "char: UTF-8 encode/decode boundary round-trips");

	// BufferTooSmall and invalid scalar in encode.
	let mut small [2]u8;
	s.check(
		std.char.utf8.encode(0x20ac, small[..]).unwrap_err() == .BufferTooSmall,
		"char: UTF-8 encode BufferTooSmall"
	);
	s.check(
		std.char.utf8.encode(0xd800, enc[..]).unwrap_err() == .InvalidUtf8,
		"char: UTF-8 encode rejects surrogate"
	);

	// Strict RFC 3629 rejection of overlongs, surrogates, truncation, out-of-range, stray cont.
	let bad_overlong2 = [0xc0 cast u8, 0xaf];
	let bad_overlong3 = [0xe0 cast u8, 0x80, 0xaf];
	let bad_overlong4 = [0xf0 cast u8, 0x80, 0x80, 0xaf];
	let bad_surrogate = [0xed cast u8, 0xa0, 0x80];
	let bad_high = [0xf4 cast u8, 0x90, 0x80, 0x80];
	let bad_trunc = [0xe2 cast u8, 0x82];
	let bad_cont = [0x80 cast u8];
	s.check(!std.char.utf8.validate(bad_overlong2[..]), "char: reject 2-byte overlong");
	s.check(!std.char.utf8.validate(bad_overlong3[..]), "char: reject 3-byte overlong");
	s.check(!std.char.utf8.validate(bad_overlong4[..]), "char: reject 4-byte overlong");
	s.check(!std.char.utf8.validate(bad_surrogate[..]), "char: reject UTF-16 surrogate");
	s.check(!std.char.utf8.validate(bad_high[..]), "char: reject > U+10FFFF");
	s.check(!std.char.utf8.validate(bad_trunc[..]), "char: reject truncated sequence");
	s.check(!std.char.utf8.validate(bad_cont[..]), "char: reject stray continuation");

	// Valid multi-byte + SWAR ASCII fast-path string & scalar count.
	let text = "Hello, Stella! R\xc3\xbcdiger \xe2\x82\xac \xf0\x9f\x9a\x80";
	s.check(std.char.utf8.validate(text), "char: validate mixed ASCII+UTF-8");
	s.check(std.char.utf8.count(text).unwrap() == 26, "char: count mixed ASCII+UTF-8");
	let empty []u8 = "";
	s.check(std.char.utf8.decode(empty).unwrap_err() == .EndOfFile, "char: decode empty EOF");
}
