mod wctype;
import "./ctype.sl";
import "./types.sl";
import "std/str/basic.sl";
import "std/str/c.sl";

fn is_ascii(wc types.wint_t) bool {
	wc <= 127
}

/// Checks for an alphanumeric wide character.
$[fn.abi(c), link.name]
pub export fn iswalnum(wc types.wint_t) types.int {
	if is_ascii(wc) { ctype.isalnum(wc cast _) } else { 0 }
}

/// Checks for an alphabetic wide character.
$[fn.abi(c), link.name]
pub export fn iswalpha(wc types.wint_t) types.int {
	if is_ascii(wc) { ctype.isalpha(wc cast _) } else { 0 }
}

/// Checks for a blank wide character.
$[fn.abi(c), link.name]
pub export fn iswblank(wc types.wint_t) types.int {
	if is_ascii(wc) { ctype.isblank(wc cast _) } else { 0 }
}

/// Checks for a control wide character.
$[fn.abi(c), link.name]
pub export fn iswcntrl(wc types.wint_t) types.int {
	if is_ascii(wc) { ctype.iscntrl(wc cast _) } else { 0 }
}

/// Checks for a decimal digit wide character.
$[fn.abi(c), link.name]
pub export fn iswdigit(wc types.wint_t) types.int {
	if is_ascii(wc) { ctype.isdigit(wc cast _) } else { 0 }
}

/// Checks for a printable wide character other than space.
$[fn.abi(c), link.name]
pub export fn iswgraph(wc types.wint_t) types.int {
	if is_ascii(wc) { ctype.isgraph(wc cast _) } else { 0 }
}

/// Checks for a lowercase wide character.
$[fn.abi(c), link.name]
pub export fn iswlower(wc types.wint_t) types.int {
	if is_ascii(wc) { ctype.islower(wc cast _) } else { 0 }
}

/// Checks for any printable wide character including space.
$[fn.abi(c), link.name]
pub export fn iswprint(wc types.wint_t) types.int {
	if is_ascii(wc) { ctype.isprint(wc cast _) } else { 0 }
}

/// Checks for a punctuation wide character.
$[fn.abi(c), link.name]
pub export fn iswpunct(wc types.wint_t) types.int {
	if is_ascii(wc) { ctype.ispunct(wc cast _) } else { 0 }
}

/// Checks for a whitespace wide character.
$[fn.abi(c), link.name]
pub export fn iswspace(wc types.wint_t) types.int {
	if is_ascii(wc) { ctype.isspace(wc cast _) } else { 0 }
}

/// Checks for an uppercase wide character.
$[fn.abi(c), link.name]
pub export fn iswupper(wc types.wint_t) types.int {
	if is_ascii(wc) { ctype.isupper(wc cast _) } else { 0 }
}

/// Checks for a hexadecimal digit wide character.
$[fn.abi(c), link.name]
pub export fn iswxdigit(wc types.wint_t) types.int {
	if is_ascii(wc) { ctype.isxdigit(wc cast _) } else { 0 }
}

/// Looks up a wide character property descriptor by name.
$[fn.abi(c), link.name]
export fn wctype(property [*]u8) types.wctype_t {
	let s = std.str.c.from(property);
	if std.str.eq(s, "alnum") { return 1; }
	if std.str.eq(s, "alpha") { return 2; }
	if std.str.eq(s, "blank") { return 3; }
	if std.str.eq(s, "cntrl") { return 4; }
	if std.str.eq(s, "digit") { return 5; }
	if std.str.eq(s, "graph") { return 6; }
	if std.str.eq(s, "lower") { return 7; }
	if std.str.eq(s, "print") { return 8; }
	if std.str.eq(s, "punct") { return 9; }
	if std.str.eq(s, "space") { return 10; }
	if std.str.eq(s, "upper") { return 11; }
	if std.str.eq(s, "xdigit") { return 12; }
	0
}

/// Tests whether `wc` has the property described by `desc`.
$[fn.abi(c), link.name]
export fn iswctype(wc types.wint_t, desc types.wctype_t) types.int {
	match desc {
		1 => iswalnum(wc),
		2 => iswalpha(wc),
		3 => iswblank(wc),
		4 => iswcntrl(wc),
		5 => iswdigit(wc),
		6 => iswgraph(wc),
		7 => iswlower(wc),
		8 => iswprint(wc),
		9 => iswpunct(wc),
		10 => iswspace(wc),
		11 => iswupper(wc),
		12 => iswxdigit(wc),
		_ => 0
	}
}

/// Converts an uppercase wide character to lowercase.
$[fn.abi(c), link.name]
pub export fn towlower(wc types.wint_t) types.wint_t {
	if is_ascii(wc) { ctype.tolower(wc cast _) cast _ } else { wc }
}

/// Converts a lowercase wide character to uppercase.
$[fn.abi(c), link.name]
pub export fn towupper(wc types.wint_t) types.wint_t {
	if is_ascii(wc) { ctype.toupper(wc cast _) cast _ } else { wc }
}
