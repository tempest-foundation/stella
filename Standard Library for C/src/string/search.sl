mod string.search;
import "../types.sl";
import "std/str/c.sl";
import "std/str/find.sl";

let mut g_strtok_save ?[*]mut u8 = null;

fn build_byte_set(set [*]u8) [4]u64 {
	let mut table [4]u64 = [0, 0, 0, 0];
	let mut i usize = 0;
	for set[i] != 0; i += 1 {
		let b = set[i] cast usize;
		table[b >> 6] |= (1 cast u64) << (b & 63);
	}
	table
}

fn byte_set_contains(table *[4]u64, ch u8) bool {
	let b = ch cast usize;
	((*table)[b >> 6] & ((1 cast u64) << ((b & 63) cast u64))) != 0
}

/// Returns a pointer to the first occurrence of `c` in `s`, or `null`.
$[fn.abi(c), link.name]
export fn strchr(s [*]u8, c types.int) ?[*]mut u8 {
	let target = c cast u8;
	let slen = std.str.c.len(s);
	if target == 0 {
		return ((&s[slen]) mutcast) cast _;
	}
	let mut needle [1]u8 = [target];
	match std.str.find.substring(s[0..slen], needle[..], false) {
		.Some(found) => return (found.ptr mutcast) cast _,
		.None => {}
	}
	null
}

/// Returns a pointer to the last occurrence of `c` in `s`, or `null`.
$[fn.abi(c), link.name]
export fn strrchr(s [*]u8, c types.int) ?[*]mut u8 {
	let target = c cast u8;
	let mut last ?[*]mut u8 = null;
	let mut i usize = 0;
	for {
		if s[i] == target {
			last = ((&s[i]) mutcast) cast _;
		}
		if s[i] == 0 {
			return last;
		}
		i += 1;
	}
	last
}

/// Finds the first occurrence of `needle` in `haystack`, or `null`.
$[fn.abi(c), link.name]
export fn strstr(haystack [*]u8, needle [*]u8) ?[*]mut u8 {
	let hay = std.str.c.from(haystack);
	let ndl = std.str.c.from(needle);
	match std.str.find.substring(hay, ndl, false) {
		.Some(found) => return (found.ptr mutcast) cast _,
		.None => {}
	}
	null
}

/// Returns the length of the initial segment of `s` consisting of bytes in `accept`.
$[fn.abi(c), link.name]
export fn strspn(s [*]u8, accept [*]u8) types.size_t {
	let table = build_byte_set(accept);
	let mut i usize = 0;
	for s[i] != 0 && byte_set_contains(&table, s[i]); i += 1 {}
	i
}

/// Returns the length of the initial segment of `s` consisting of bytes not in `reject`.
$[fn.abi(c), link.name]
export fn strcspn(s [*]u8, reject [*]u8) types.size_t {
	let table = build_byte_set(reject);
	let mut i usize = 0;
	for s[i] != 0 && !byte_set_contains(&table, s[i]); i += 1 {}
	i
}

/// Locates the first occurrence in `s` of any byte in `accept`, or `null`.
$[fn.abi(c), link.name]
export fn strpbrk(s [*]u8, accept [*]u8) ?[*]mut u8 {
	let table = build_byte_set(accept);
	let mut i usize = 0;
	for s[i] != 0; i += 1 {
		if byte_set_contains(&table, s[i]) {
			return ((&s[i]) mutcast) cast _;
		}
	}
	null
}

/// Splits `s` into tokens delimited by bytes in `delim`, storing state in `saveptr`.
$[fn.abi(c), link.name]
export fn strtok_r(s ?[*]mut u8, delim [*]u8, saveptr *mut ?[*]mut u8) ?[*]mut u8 {
	let cur = if s != null { s } else { *saveptr };
	if cur == null {
		return null;
	}
	let p = cur cast [*]mut u8;
	let start_off = strspn(p, delim);
	let tok = (&p[start_off]) cast [*]mut u8;
	if tok[0] == 0 {
		*saveptr = tok;
		return null;
	}
	let end_off = strcspn(tok, delim);
	if tok[end_off] == 0 {
		*saveptr = (&tok[end_off]) cast _;
	} else {
		tok[end_off] = 0;
		*saveptr = (&tok[end_off + 1]) cast _;
	}
	tok
}

/// Splits `s` into tokens delimited by bytes in `delim`.
$[fn.abi(c), link.name]
export fn strtok(s ?[*]mut u8, delim [*]u8) ?[*]mut u8 {
	strtok_r(s, delim, &g_strtok_save)
}
