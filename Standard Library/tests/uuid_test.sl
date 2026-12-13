mod tests.uuid;
import "harness.sl";
import "std/str.sl";
import "std/uuid.sl";

/// Runs unit tests for `std.uuid.Uuid` creation, v4, comparison, formatting, and parsing.
pub fn run(s *mut tests.harness.Suite) {
	let nil = std.uuid.Uuid.zero();
	let max = std.uuid.Uuid.max();
	s.check(nil.is_zero(), "uuid: zero().is_zero()");
	s.check(!max.is_zero(), "uuid: !max().is_zero()");
	s.check(nil.eq(&nil) && !nil.eq(&max), "uuid: eq");
	s.check(nil.cmp(&max) == -1 && max.cmp(&nil) == 1 && max.cmp(&max) == 0, "uuid: cmp");

	// u128 round-trip and canonical big-endian byte layout.
	let val u128 = ((0x550e8400e29b41d4 cast u128) << 64) | (0xa716446655440000 cast u128);
	let u = std.uuid.Uuid.from_u128(val);
	s.check(u.to_u128() == val, "uuid: from_u128 / to_u128 round-trip");
	s.check(u.version() == 4 && u.is_rfc_variant(), "uuid: version & RFC variant");

	// Formatting (compact 32-char hex & canonical 36-char hyphenated).
	let mut hex_buf [32]u8;
	u.to_hex(&hex_buf);
	s.check(
		std.str.eq(hex_buf[..], "550e8400e29b41d4a716446655440000"),
		"uuid: to_hex"
	);

	let mut str_buf [36]u8;
	u.to_string(&str_buf);
	s.check(
		std.str.eq(str_buf[..], "550e8400-e29b-41d4-a716-446655440000"),
		"uuid: to_string hyphenated"
	);

	// Parsing hyphenated (lowercase & uppercase), compact hex, and invalid inputs.
	let parsed_hyph = std.uuid.Uuid.parse("550E8400-e29b-41D4-a716-446655440000").unwrap();
	s.check(parsed_hyph.eq(&u), "uuid: parse mixed-case hyphenated");
	let parsed_compact = std.uuid.Uuid.parse("550e8400e29b41d4a716446655440000").unwrap();
	s.check(parsed_compact.eq(&u), "uuid: parse compact 32-char hex");

	s.check(std.uuid.Uuid.parse("short").is_err(), "uuid: parse rejects short");
	s.check(
		std.uuid.Uuid.parse("550e8400xe29b-41d4-a716-446655440000").is_err(),
		"uuid: parse rejects bad hyphen"
	);
	s.check(
		std.uuid.Uuid.parse("550e8400-e29b-41d4-a716-44665544000z").is_err(),
		"uuid: parse rejects non-hex"
	);

	// from_slice validation.
	s.check(std.uuid.Uuid.from_slice(u.bytes[..]).unwrap().eq(&u), "uuid: from_slice ok");
	s.check(
		std.uuid.Uuid.from_slice(u.bytes[0..15]).is_err(),
		"uuid: from_slice rejects len != 16"
	);

	// OS-backed UUIDv4 generation.
	let r1 = std.uuid.Uuid.v4().unwrap();
	let r2 = std.uuid.Uuid.v4().unwrap();
	s.check(r1.version() == 4 && r1.is_rfc_variant(), "uuid: v4 sets version 4 and RFC variant");
	s.check(!r1.is_zero() && !r1.eq(&r2), "uuid: two v4 UUIDs are distinct");
}
