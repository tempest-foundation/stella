mod tests.str;
import "harness.sl";
import "std/mem.sl";
import "std/str.sl";

/// Runs unit tests for `std.str` (basic, find, trim, split, and C-string helpers).
pub fn run(s *mut tests.harness.Suite) {
	// eq, eq_ignore_ascii_case, cmp, starts_with, ends_with, strip_prefix, strip_suffix.
	s.check(std.str.eq("", ""), "str: eq empty");
	s.check(std.str.eq("hello world 1234567890", "hello world 1234567890"), "str: eq long");
	s.check(!std.str.eq("hello world 1234567890", "hello world 1234567891"), "str: eq diff tail");
	s.check(
		std.str.eq_ignore_ascii_case("HeLLo-123!", "hello-123!"),
		"str: eq_ignore_ascii_case equal"
	);
	s.check(!std.str.eq_ignore_ascii_case("abc", "abd"), "str: eq_ignore_ascii_case unequal");
	s.check(std.str.cmp("abc", "abc") == 0, "str: cmp equal");
	s.check(std.str.cmp("ab", "abc") < 0 && std.str.cmp("abc", "ab") > 0, "str: cmp prefix");
	s.check(std.str.cmp("abc", "abd") < 0 && std.str.cmp("abd", "abc") > 0, "str: cmp lex");
	s.check(std.str.starts_with("stella-lang", "stella"), "str: starts_with true");
	s.check(!std.str.starts_with("st", "stella"), "str: starts_with shorter");
	s.check(std.str.ends_with("stella-lang", "lang"), "str: ends_with true");
	s.check(!std.str.ends_with("ng", "lang"), "str: ends_with shorter");
	s.check(
		std.str.eq(std.str.strip_prefix("stella-lang", "stella-").unwrap(), "lang"),
		"str: strip_prefix match"
	);
	s.check(std.str.strip_prefix("stella", "other").is_none(), "str: strip_prefix miss");
	s.check(
		std.str.eq(std.str.strip_suffix("stella-lang", "-lang").unwrap(), "stella"),
		"str: strip_suffix match"
	);
	s.check(std.str.strip_suffix("stella", "other").is_none(), "str: strip_suffix miss");

	// Overlapping copy (dst > src).
	let mut buf [16]u8;
	let _ = std.str.copy(buf[0..8], "abcdefgh");
	let copied = std.str.copy(buf[2..10], buf[0..8]);
	s.check(copied == 8 && std.str.eq(buf[2..10], "abcdefgh"), "str: overlapping copy safe");

	// trim.start / trim.end / trim.both.
	s.check(std.str.eq(std.str.trim.start(" \t\r\nhi "), "hi "), "str: trim.start");
	s.check(std.str.eq(std.str.trim.end(" hi \t\r\n"), " hi"), "str: trim.end");
	s.check(std.str.eq(std.str.trim.both(" \t hi \n"), "hi"), "str: trim.both");
	s.check(std.str.eq(std.str.trim.both("   \t\n"), ""), "str: trim.both all whitespace");

	// find.index / find.substring / contains (1-byte miss, Two-Way periodic & non-periodic, icase).
	s.check(std.str.find.index("abcdef", "z").is_none(), "str.find: 1-byte miss returns None");
	s.check(std.str.find.index("abcdef", "d").unwrap() == 3, "str.find: 1-byte hit");
	s.check(
		std.str.find.index("abcdef", "D", true).unwrap() == 3,
		"str.find: 1-byte ignore_case hit"
	);
	s.check(
		std.str.find.index("abcdef", "Z", true).is_none(),
		"str.find: 1-byte ignore_case miss"
	);
	s.check(
		std.str.find.index("ababaababaaba", "abaaba").unwrap() == 2,
		"str.find: Two-Way periodic needle"
	);
	s.check(
		std.str.find.index("the quick brown fox jumps over the lazy dog", "jumps").unwrap() == 20,
		"str.find: Two-Way non-periodic needle"
	);
	s.check(
		std.str.eq(std.str.find.substring("Hello World", "WORLD", true).unwrap(), "World"),
		"str.find: substring ignore_case"
	);
	s.check(std.str.contains("hello stella", "stella"), "str: contains true");
	s.check(!std.str.contains("hello stella", "rust"), "str: contains false");

	// find.byte (pub mod byte, SWAR alignment offsets, last, bitmap any).
	let long_s = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ!";
	s.check(std.str.find.byte.index(long_s, '!').unwrap() == 62, "str.find.byte: SWAR tail hit");
	s.check(std.str.find.byte.index(long_s[3..], 'Z').unwrap() == 58, "str.find.byte: unaligned");
	s.check(std.str.find.byte.index(long_s, '?').is_none(), "str.find.byte: miss");
	s.check(
		std.str.eq(std.str.find.byte.first("a/b/c", '/').unwrap(), "/b/c"),
		"str.find.byte: first"
	);
	s.check(
		std.str.eq(std.str.find.byte.last("a/b/c", '/').unwrap(), "/c"),
		"str.find.byte: last"
	);
	s.check(std.str.find.byte.last_index("a/b/c", '/').unwrap() == 3, "str.find.byte: last_index");
	s.check(
		std.str.eq(std.str.find.byte.any("hello:world;end", ";:").unwrap(), ":world;end"),
		"str.find.byte: any bitmap hit"
	);
	s.check(std.str.find.byte.any("hello", "xyz").is_none(), "str.find.byte: any miss");
	s.check(std.str.find.byte.any("hello", "").is_none(), "str.find.byte: any empty accept");

	// split.byte / split.by / split.lines.
	let mut bs = std.str.split.byte("a,b,,c", ',');
	s.check(std.str.eq(bs.next().unwrap(), "a"), "str.split.byte: 0");
	s.check(std.str.eq(bs.next().unwrap(), "b"), "str.split.byte: 1");
	s.check(std.str.eq(bs.next().unwrap(), ""), "str.split.byte: 2 empty");
	s.check(std.str.eq(bs.next().unwrap(), "c"), "str.split.byte: 3");
	s.check(bs.next().is_none(), "str.split.byte: done");

	let mut ss = std.str.split.by("std::mem::heap", "::");
	s.check(std.str.eq(ss.next().unwrap(), "std"), "str.split.by: 0");
	s.check(std.str.eq(ss.next().unwrap(), "mem"), "str.split.by: 1");
	s.check(std.str.eq(ss.next().unwrap(), "heap"), "str.split.by: 2");
	s.check(ss.next().is_none(), "str.split.by: done");

	let mut ls = std.str.split.lines("one\ntwo\r\nthree\n");
	s.check(std.str.eq(ls.next().unwrap(), "one"), "str.split.lines: 0");
	s.check(std.str.eq(ls.next().unwrap(), "two"), "str.split.lines: 1 crlf");
	s.check(std.str.eq(ls.next().unwrap(), "three"), "str.split.lines: 2");
	s.check(ls.next().is_none(), "str.split.lines: done");

	// std.str.c: SWAR len across alignments, len_bounded, eq, to (rejects interior NUL), from.
	let c_long = c"0123456789abcdefghijklmnopqrstuvwxyz";
	s.check(std.str.c.len(null) == 0, "str.c: len(null) == 0");
	s.check(std.str.c.len(c_long) == 36, "str.c: SWAR len");
	s.check(std.str.c.len(c_long + (3 cast usize)) == 33, "str.c: SWAR len unaligned");
	s.check(std.str.c.len_bounded(c_long, 10) == 10, "str.c: len_bounded clamped");
	s.check(std.str.c.len_bounded(c_long, 100) == 36, "str.c: len_bounded full");
	s.check(std.str.c.eq(c"abc", c"abc") && !std.str.c.eq(c"abc", c"abd"), "str.c: eq");
	s.check(std.str.c.eq(null, null) && !std.str.c.eq(null, c""), "str.c: eq null");

	let mut backing [64]u8;
	let mut fa = std.mem.fixed.Allocator.init(backing[..]);
	let cs = std.str.c.to(&fa, "stella").unwrap();
	s.check(std.str.eq(std.str.c.from(cs), "stella"), "str.c: to + from roundtrip");
	let with_nul [4]u8 = ['a', 0, 'b', 'c'];
	s.check(
		std.str.c.to(&fa, with_nul[..]).unwrap_err() == .InvalidArgument,
		"str.c: to rejects interior NUL"
	);
}
