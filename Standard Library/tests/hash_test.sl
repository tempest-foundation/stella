mod tests.hash;
import "harness.sl";
import "std/hash.sl";
import "std/mem.sl";

fn hex_nibble(c u8) u8 {
	if c >= '0' && c <= '9' {
		return c - '0';
	}
	if c >= 'a' && c <= 'f' {
		return c - 'a' + 10;
	}
	c - 'A' + 10
}

fn digest_eq_hex(digest []u8, hex []u8) bool {
	if digest.len * 2 != hex.len {
		return false;
	}
	for let mut i usize = 0; i < digest.len; i += 1 {
		let want = (hex_nibble(hex[i * 2]) << 4) | hex_nibble(hex[i * 2 + 1]);
		if digest[i] != want {
			return false;
		}
	}
	true
}

fn fill_pattern(buf []mut u8) {
	for let mut i usize = 0; i < buf.len; i += 1 {
		buf[i] = (i % 251) cast _;
	}
}

/// Runs unit tests for `std.hash` (`Hasher`, `fnv`, `wyhash`, and `blake3`).
pub fn run(s *mut tests.harness.Suite) {
	// FNV-1a 32-bit and 64-bit known vectors and streaming Hasher parity.
	s.check(std.hash.fnv.v1a.bits32.hash("") == 0x811c9dc5, "hash.fnv32: empty");
	s.check(std.hash.fnv.v1a.bits32.hash("foobar") == 0xbf9cf968, "hash.fnv32: foobar");
	s.check(std.hash.fnv.v1a.bits64.hash("") == 0xcbf29ce484222325, "hash.fnv64: empty");
	s.check(std.hash.fnv.v1a.bits64.hash("foobar") == 0x85944171f73967e8, "hash.fnv64: foobar");

	let mut f32 = std.hash.fnv.v1a.bits32.Hasher.init();
	f32.write("foo");
	f32.write("bar");
	s.check(f32.digest() == 0xbf9cf968 && f32.finish() == 0xbf9cf968, "hash.fnv32: streaming");

	let mut f64 = std.hash.fnv.v1a.bits64.Hasher.init();
	f64.write("foo");
	f64.write("bar");
	s.check(f64.finish() == 0x85944171f73967e8, "hash.fnv64: streaming");

	// WyHash: streaming == one-shot across every length class and chunk split.
	let mut wy_buf [256]u8;
	fill_pattern(wy_buf[..]);
	let wy_lens [_]usize = [0, 1, 2, 3, 4, 8, 15, 16, 17, 48, 49, 63, 64, 250];
	let mut wy_ok = true;
	for let mut li usize = 0; li < wy_lens.len; li += 1 {
		let n = wy_lens[li];
		let data = wy_buf[0..n];
		let one = std.hash.wyhash.hash(data, 0x123456789abcdef0);

		let mut h1 = std.hash.wyhash.Hasher.init(0x123456789abcdef0);
		for let mut i usize = 0; i < n; i += 1 {
			h1.write(data[i..i + 1]);
		}
		if h1.finish() != one {
			wy_ok = false;
		}

		let mut h7 = std.hash.wyhash.Hasher.init(0x123456789abcdef0);
		let mut pos usize = 0;
		for pos < n {
			let step = if n - pos < 7 { n - pos } else { 7 };
			h7.write(data[pos..pos + step]);
			pos += step;
		}
		if h7.finish() != one {
			wy_ok = false;
		}
	}
	s.check(wy_ok, "hash.wyhash: streaming matches one-shot across all lengths");
	s.check(
		std.hash.wyhash.hash("stella", 0) != std.hash.wyhash.hash("stella", 1),
		"hash.wyhash: seed changes digest"
	);
	s.check(
		std.hash.wyhash.hash("stella", 0) != std.hash.wyhash.hash("stellb", 0),
		"hash.wyhash: 1-bit input change changes digest"
	);

	// Generic trait default write_int<T u | i> helper (explicit and inferred).
	let mut wh = std.hash.wyhash.Hasher.init(0);
	wh.write_int<u32>(0x04030201);
	let le4 [4]u8 = [1, 2, 3, 4];
	s.check(
		wh.finish() == std.hash.wyhash.hash(le4[..], 0),
		"hash.Hasher: write_int<u32> little-endian"
	);
	let mut fh = std.hash.fnv.v1a.bits64.Hasher.init();
	let v16 u16 = 0x0201;
	let v8 i8 = -1;
	fh.write_int(v16);
	fh.write_int(v8);
	let le3 [3]u8 = [1, 2, 0xff];
	s.check(
		fh.finish() == std.hash.fnv.v1a.bits64.hash(le3[..]),
		"hash.Hasher: write_int inferred u16/i8"
	);

	// BLAKE3 official test vectors.
	let b_empty = std.hash.blake3.hash("");
	s.check(
		digest_eq_hex(
			b_empty[..],
			"af1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262"
		),
		"hash.blake3: empty vector"
	);
	let b_abc = std.hash.blake3.hash("abc");
	s.check(
		digest_eq_hex(
			b_abc[..],
			"6437b3ac38465133ffb63b75273a8db548c558465d79db03fd359c6cd5bd9d85"
		),
		"hash.blake3: abc vector"
	);

	let mut pat [2049]u8;
	fill_pattern(pat[..]);
	let b64 = std.hash.blake3.hash(pat[0..64]);
	s.check(
		digest_eq_hex(
			b64[..],
			"4eed7141ea4a5cd4b788606bd23f46e212af9cacebacdc7d1f4c6dc7f2511b98"
		),
		"hash.blake3: 64-byte vector"
	);
	let b65 = std.hash.blake3.hash(pat[0..65]);
	s.check(
		digest_eq_hex(
			b65[..],
			"de1e5fa0be70df6d2be8fffd0e99ceaa8eb6e8c93a63f2d8d1c30ecb6b263dee"
		),
		"hash.blake3: 65-byte vector"
	);
	let b1024 = std.hash.blake3.hash(pat[0..1024]);
	s.check(
		digest_eq_hex(
			b1024[..],
			"42214739f095a406f3fc83deb889744ac00df831c10daa55189b5d121c855af7"
		),
		"hash.blake3: 1024-byte chunk boundary vector"
	);
	let b1025 = std.hash.blake3.hash(pat[0..1025]);
	s.check(
		digest_eq_hex(
			b1025[..],
			"d00278ae47eb27b34faecf67b4fe263f82d5412916c1ffd97c8cb7fb814b8444"
		),
		"hash.blake3: 1025-byte multi-chunk vector"
	);
	let b2049 = std.hash.blake3.hash(pat[0..2049]);
	s.check(
		digest_eq_hex(
			b2049[..],
			"5f4d72f40d7a5f82b15ca2b2e44b1de3c2ef86c426c95c1af0b6879522563030"
		),
		"hash.blake3: 2049-byte 3-chunk tree vector"
	);

	// Streaming BLAKE3 with odd chunk size matches one-shot on 2049 bytes.
	let mut bh = std.hash.blake3.Hasher.init();
	let mut p usize = 0;
	for p < 2049 {
		let take = if 2049 - p < 37 { 2049 - p } else { 37 };
		bh.update(pat[p..p + take]);
		p += take;
	}
	let b2049_stream = bh.finalize();
	s.check(
		std.mem.eq(b2049[..].ptr, b2049_stream[..].ptr, 32),
		"hash.blake3: streaming == one-shot"
	);

	// Keyed hash, derive_key, and XOF (131 bytes).
	let mut key [32]u8;
	let key_str = "whats the Elvish word for friend";
	std.mem.copy(key[..].ptr, key_str.ptr, 32);
	let b_keyed = std.hash.blake3.keyed(key, pat[0..65]);
	s.check(
		digest_eq_hex(
			b_keyed[..],
			"c0a4edefa2d2accb9277c371ac12fcdbb52988a86edc54f0716e1591b4326e72"
		),
		"hash.blake3: keyed vector"
	);

	let ctx = "BLAKE3 2019-12-27 16:29:52 test vectors context";
	let b_dk = std.hash.blake3.derive_key(ctx, pat[0..65]);
	s.check(
		digest_eq_hex(
			b_dk[..],
			"51fd05c3c1cfbc8ed67d139ad76f5cf8236cd2acd26627a30c104dfd9d3ff8a8"
		),
		"hash.blake3: derive_key vector"
	);

	let mut xof_h = std.hash.blake3.Hasher.init();
	xof_h.update(pat[0..3]);
	let mut xof_out [131]u8;
	xof_h.finalize_into(xof_out[..]);
	s.check(
		digest_eq_hex(
			xof_out[0..32],
			"e1be4d7a8ab5560aa4199eea339849ba8e293d55ca0a81006726d184519e647f"
		) && digest_eq_hex(
			xof_out[99..131],
			"d0e448328a8e7a683b9a6af8b0af94fa09010d9186890b096a08471e4230a134"
		),
		"hash.blake3: XOF 131-byte vector"
	);
	xof_h.clear();
}
