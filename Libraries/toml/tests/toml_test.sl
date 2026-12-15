import "std/io.sl";
import "std/mem.sl";
import "std/str.sl";
import "toml.sl";

fn assert_true(cond bool, msg []u8) bool {
	if !cond {
		std.io.eprint!("FAIL: {}\n", msg);
		return false;
	}
	true
}

mod suite {
	pub fn scalars() bool {
	let mut alloc = std.mem.page.Allocator.init();
	let src = "
# Comment
title = \"TOML Example\"
empty = \"\"
lit = 'C:\\Users\\nodejs\\templates'
multi_basic = \"\"\"
Roses are red
Violets are blue\"\"\"
line_cont = \"\"\"\\
  trimmed \\
  world\"\"\"
multi_lit = '''
The first newline is
trimmed in raw strings.'''
int_dec = +99
int_neg = -42
int_min = -9223372036854775808
int_us = 1_000_000
int_hex = 0xdead_beef
int_oct = 0o755
int_bin = 0b1101_0110
flt_std = 3.1415
flt_exp = 5e+22
flt_neg = -0.01
flt_inf = inf
flt_ninf = -inf
flt_nan = nan
b_true = true
b_false = false
";
	let mut doc = match toml.parse(&alloc, src) {
		.Ok(d) => d,
		.Err(e) => {
			std.io.eprint!("parse failed at {}:{}: {}\n", e.line, e.column, e.message);
			return false;
		}
	};
	defer doc.deinit();
	let ok = assert_true(std.str.eq(doc.str("title").unwrap(), "TOML Example"), "title")
		&& assert_true(std.str.eq(doc.str("empty").unwrap(), ""), "empty")
		&& assert_true(
			std.str.eq(doc.str("lit").unwrap(), "C:\\Users\\nodejs\\templates"),
			"lit"
		)
		&& assert_true(
			std.str.eq(doc.str("multi_basic").unwrap(), "Roses are red\nViolets are blue"),
			"multi_basic"
		)
		&& assert_true(
			std.str.eq(doc.str("line_cont").unwrap(), "trimmed world"),
			"line_cont"
		)
		&& assert_true(
			std.str.eq(
				doc.str("multi_lit").unwrap(),
				"The first newline is\ntrimmed in raw strings."
			),
			"multi_lit"
		)
		&& assert_true(doc.int("int_dec").unwrap() == 99, "int_dec")
		&& assert_true(doc.int("int_neg").unwrap() == -42, "int_neg")
		&& assert_true(
			doc.int("int_min").unwrap() == ((0x8000000000000000 cast u64) bitcast i64),
			"int_min"
		)
		&& assert_true(doc.int("int_us").unwrap() == 1000000, "int_us")
		&& assert_true(doc.int("int_hex").unwrap() == 0xdeadbeef, "int_hex")
		&& assert_true(doc.int("int_oct").unwrap() == 493, "int_oct")
		&& assert_true(doc.int("int_bin").unwrap() == 214, "int_bin")
		&& assert_true(doc.bool("b_true").unwrap(), "b_true")
		&& assert_true(!doc.bool("b_false").unwrap(), "b_false");
	ok
}

	pub fn escapes_and_dates() bool {
	let mut alloc = std.mem.page.Allocator.init();
	let src = "
esc = \"a\\tb\\nc\\\"\\\\\\u0041\\U0001F600\"
odt = 1979-05-27T07:32:00Z
odt2 = 1979-05-27 00:32:00.999999-07:00
ldt = 1979-05-27T07:32:00
ld = 1979-05-27
lt = 07:32:00.123
";
	let mut doc = match toml.parse(&alloc, src) {
		.Ok(d) => d,
		.Err(e) => {
			std.io.eprint!("dates parse failed: {}\n", e.message);
			return false;
		}
	};
	defer doc.deinit();
	let esc = doc.str("esc").unwrap();
	if !assert_true(std.str.eq(esc, "a\tb\nc\"\\A\xF0\x9F\x98\x80"), "esc") {
		return false;
	}
	let odt = doc.get("odt");
	let odt2 = doc.get("odt2");
	let ldt = doc.get("ldt");
	let ld = doc.get("ld");
	let lt = doc.get("lt");
	if odt == null || odt2 == null || ldt == null || ld == null || lt == null {
		return false;
	}
	let odt_ok = match *odt {
		.OffsetDateTime(dt) => dt.year == 1979 && dt.month == 5 && dt.day == 27
			&& dt.hour == 7 && dt.minute == 32 && dt.second == 0
			&& dt.has_offset && dt.offset_minutes == 0,
		_ => false
	};
	let odt2_ok = match *odt2 {
		.OffsetDateTime(dt) => dt.nanosecond == 999999000 && dt.offset_minutes == -420,
		_ => false
	};
	let ldt_ok = match *ldt {
		.LocalDateTime(dt) => dt.has_date && dt.has_time && !dt.has_offset,
		_ => false
	};
	let ld_ok = match *ld {
		.LocalDate(dt) => dt.has_date && !dt.has_time && dt.year == 1979,
		_ => false
	};
	let lt_ok = match *lt {
		.LocalTime(dt) => !dt.has_date && dt.has_time && dt.nanosecond == 123000000,
		_ => false
	};
	assert_true(odt_ok, "odt")
		&& assert_true(odt2_ok, "odt2")
		&& assert_true(ldt_ok, "ldt")
		&& assert_true(ld_ok, "ld")
		&& assert_true(lt_ok, "lt")
}

	pub fn tables_and_keys() bool {
	let mut alloc = std.mem.page.Allocator.init();
	let src = "
\"127.0.0.1\" = \"localhost\"
a.b.c = 10
a.\"d.e\" = 20
inline = { x = 1, y.z = \"hi\" }
arr = [
  1,
  \"two\",
  [3, 4]
]

[server]
host = \"0.0.0.0\"
port = 8080

[server.tls]
enabled = true

[[products]]
name = \"Hammer\"
sku = 738594937

[[products]]
name = \"Nail\"
sku = 284758393
";
	let mut doc = match toml.parse(&alloc, src) {
		.Ok(d) => d,
		.Err(e) => {
			std.io.eprint!("tables parse failed at {}:{}: {}\n", e.line, e.column, e.message);
			return false;
		}
	};
	defer doc.deinit();
	let a_tbl = doc.table("a");
	if a_tbl == null {
		return false;
	}
	let ab_tbl = a_tbl.table("b");
	let inl = doc.table("inline");
	if ab_tbl == null || inl == null {
		return false;
	}
	let inl_y = inl.table("y");
	let arr = doc.array("arr");
	let srv = doc.table("server");
	if inl_y == null || arr == null || srv == null {
		return false;
	}
	let tls = srv.table("tls");
	let prods = doc.array("products");
	if tls == null || prods == null {
		return false;
	}
	let p1_val = prods.at(1);
	if p1_val == null {
		return false;
	}
	let p1 = match *p1_val {
		.Table(t) => t,
		_ => return false
	};
	assert_true(std.str.eq(doc.str("127.0.0.1").unwrap(), "localhost"), "quoted key")
		&& assert_true(ab_tbl.int("c").unwrap() == 10, "dotted a.b.c")
		&& assert_true(a_tbl.int("d.e").unwrap() == 20, "dotted a.d.e")
		&& assert_true(inl.int("x").unwrap() == 1, "inline x")
		&& assert_true(std.str.eq(inl_y.str("z").unwrap(), "hi"), "inline y.z")
		&& assert_true(arr.len == 3, "arr len")
		&& assert_true(srv.int("port").unwrap() == 8080, "server port")
		&& assert_true(tls.bool("enabled").unwrap(), "tls enabled")
		&& assert_true(prods.len == 2, "products len")
		&& assert_true(std.str.eq(p1.str("name").unwrap(), "Nail"), "product 1 name")
}

	fn expect_err(src []u8, label []u8) bool {
	let mut alloc = std.mem.page.Allocator.init();
	match toml.parse(&alloc, src) {
		.Ok(mut d) => {
			d.deinit();
			std.io.eprint!("FAIL: expected error for {}\n", label);
			false
		}
		.Err(_) => true
	}
}

	pub fn errors() bool {
	expect_err("a = 1\na = 2\n", "duplicate key")
		&& expect_err("[a]\nx = 1\n[a]\ny = 2\n", "redefined table")
		&& expect_err("a = { x = 1 }\na.y = 2\n", "extend inline table")
		&& expect_err("a = { x = 1, }\n", "inline table trailing comma")
		&& expect_err("a = {\nx = 1\n}\n", "multiline inline table")
		&& expect_err("a = 01\n", "leading zero int")
		&& expect_err("a = 1__2\n", "double underscore")
		&& expect_err("a = 2023-02-29\n", "invalid leap day")
		&& expect_err("a = \"\\uD800\"\n", "surrogate escape")
		&& expect_err("a = \"unterminated\n", "unterminated string")
}

}

/// Test suite entry point for StellaTOML.
pub fn main() u8 {
	if !suite.scalars() || !suite.escapes_and_dates()
		|| !suite.tables_and_keys() || !suite.errors() {
		return 1;
	}
	std.io.print!("all TOML 1.0 tests passed\n");
	0
}
