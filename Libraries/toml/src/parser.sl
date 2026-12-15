mod toml.parser;
import "./scanner.sl";
import "./types.sl";
import "./utf8.sl";
import "std/err.sl";
import "std/mem.sl";

/// Temporary key-segment list allocated in the document arena.
struct KeyPath {
	parts ?[*]mut []u8,
	len usize,
	cap usize
}

impl KeyPath {
	fn init() KeyPath {
		.{ parts = null, len = 0, cap = 0 }
	}

	fn get(self *Self, idx usize) []u8 {
		let p ?[*]mut []u8 = self.parts;
		if p == null {
			return "";
		}
		p[idx]
	}
}

/// Appends `part` to `path`, growing the backing array in `arena` if needed.
pub fn kp.push<A Allocator>(
	path *mut KeyPath,
	arena *mut std.mem.arena.Allocator<A>,
	part []u8
) bool {
	if path.len == path.cap {
		let new_cap usize = if path.cap == 0 { 4 } else { path.cap * 2 };
		let np = match arena.alloc(new_cap * @of.size([]u8), @of.align([]u8)) {
			.Ok(raw) => raw cast [*]mut []u8,
			.Err(_) => return false
		};
		let op ?[*]mut []u8 = path.parts;
		if op != null && path.len > 0 {
			for let mut i usize = 0; i < path.len; i += 1 {
				np[i] = op[i];
			}
		}
		path.parts = np;
		path.cap = new_cap;
	}
	let p ?[*]mut []u8 = path.parts;
	if p == null {
		return false;
	}
	p[path.len] = part;
	path.len += 1;
	true
}

/// Recursive-descent parser for TOML 1.0 documents.
pub mod parse {
	/// Parses a TOML 1.0 document from `src` using `allocator`.
	pub fn document<A Allocator>(
		allocator *mut A,
		src []u8
	) std.err.Result<toml.Document<A>, toml.Error> {
		let mut err_line usize = 1;
		let mut err_col usize = 1;
		if !toml.utf8.validate(src, &err_line, &err_col) {
			return .Err(.{
				kind = .InvalidUtf8,
				line = err_line,
				column = err_col,
				message = "input is not valid UTF-8"
			});
		}
		let mut arena = std.mem.arena.Allocator<A>.init(allocator);
		let mut root = toml.Table.empty(0);
		let mut sc = toml.scanner.Scanner.init(src);
		let mut cur_table *mut toml.Table = &root;
		for {
			if !toml.scanner.skip.trivia(&sc) {
				arena.deinit();
				return .Err(sc.err);
			}
			if sc.at_eof() {
				break;
			}
			if sc.peek(0) == '[' {
				let is_array = sc.peek(1) == '[';
				let _ = sc.advance();
				if is_array {
					let _ = sc.advance();
				}
				toml.scanner.skip.ws(&sc);
				let mut path = KeyPath.init();
				if !key.path(&sc, &arena, &path) {
					arena.deinit();
					return .Err(sc.err);
				}
				toml.scanner.skip.ws(&sc);
				if sc.advance() != ']' {
					sc.fail(.UnexpectedToken, "expected ']'");
					arena.deinit();
					return .Err(sc.err);
				}
				if is_array && sc.advance() != ']' {
					sc.fail(.UnexpectedToken, "expected ']]'");
					arena.deinit();
					return .Err(sc.err);
				}
				if !sc.expect_eol_or_eof() {
					arena.deinit();
					return .Err(sc.err);
				}
				let target = table.header(&sc, &arena, &root, &path, is_array);
				if target == null {
					arena.deinit();
					return .Err(sc.err);
				}
				cur_table = target cast *mut toml.Table;
			} else {
				if !key.pair(&sc, &arena, cur_table) {
					arena.deinit();
					return .Err(sc.err);
				}
				if !sc.expect_eol_or_eof() {
					arena.deinit();
					return .Err(sc.err);
				}
			}
		}
		.Ok(toml.Document<A>.from_parts(root, arena))
	}

	mod key {
		pub fn path<A Allocator>(
			sc *mut toml.scanner.Scanner,
			arena *mut std.mem.arena.Allocator<A>,
			path *mut KeyPath
		) bool {
			for {
				let mut part []u8 = "";
				if !toml.scanner.scan.key_part(sc, arena, &part) {
					return false;
				}
				if !toml.parser.kp.push(path, arena, part) {
					sc.fail(.OutOfMemory, "out of memory");
					return false;
				}
				toml.scanner.skip.ws(sc);
				if sc.peek(0) == '.' {
					let _ = sc.advance();
					toml.scanner.skip.ws(sc);
					continue;
				}
				break;
			}
			true
		}

		pub fn pair<A Allocator>(
			sc *mut toml.scanner.Scanner,
			arena *mut std.mem.arena.Allocator<A>,
			tbl *mut toml.Table
		) bool {
			let mut kpath = KeyPath.init();
			if !path(sc, arena, &kpath) {
				return false;
			}
			toml.scanner.skip.ws(sc);
			if sc.advance() != '=' {
				sc.fail(.UnexpectedToken, "expected '=' after key");
				return false;
			}
			toml.scanner.skip.ws(sc);
			let mut val toml.Value = .Boolean(false);
			if !value(sc, arena, &val) {
				return false;
			}
			let mut cur *mut toml.Table = tbl;
			for let mut i usize = 0; i + 1 < kpath.len; i += 1 {
				let seg = kpath.get(i);
				let existing = cur.get_mut(seg);
				if existing == null {
					let nt = toml.ops.table.alloc(arena, toml.flag.DOTTED);
					if nt == null
						|| toml.ops.table.push(cur, arena, seg, .Table(nt cast _)) == null {
						sc.fail(.OutOfMemory, "out of memory");
						return false;
					}
					cur = nt cast *mut toml.Table;
				} else {
					cur = match *existing {
						.Table(t) => {
							if (t.flags & toml.flag.INLINE) != 0 {
								sc.fail(.ImmutableTable, "cannot extend inline table");
								return false;
							}
							if (t.flags & toml.flag.EXPLICIT) != 0 {
								sc.fail(
									.ImmutableTable,
									"cannot extend explicit table with dotted key"
								);
								return false;
							}
							t.flags |= toml.flag.DOTTED;
							t
						}
						_ => {
							sc.fail(.DuplicateKey, "dotted key conflicts with non-table value");
							return false;
						}
					};
				}
			}
			let last = kpath.get(kpath.len - 1);
			if cur.get(last) != null {
				sc.fail(.DuplicateKey, "duplicate key");
				return false;
			}
			if toml.ops.table.push(cur, arena, last, val) == null {
				sc.fail(.OutOfMemory, "out of memory");
				return false;
			}
			true
		}
	}

	mod table {
		pub fn header<A Allocator>(
			sc *mut toml.scanner.Scanner,
			arena *mut std.mem.arena.Allocator<A>,
			root *mut toml.Table,
			path *KeyPath,
			is_array bool
		) ?*mut toml.Table {
			let mut cur *mut toml.Table = root;
			for let mut i usize = 0; i + 1 < path.len; i += 1 {
				let seg = path.get(i);
				let existing = cur.get_mut(seg);
				if existing == null {
					let nt = toml.ops.table.alloc(arena, 0);
					if nt == null
						|| toml.ops.table.push(cur, arena, seg, .Table(nt cast _)) == null {
						sc.fail(.OutOfMemory, "out of memory");
						return null;
					}
					cur = nt cast *mut toml.Table;
				} else {
					cur = match *existing {
						.Table(t) => {
							if (t.flags & toml.flag.INLINE) != 0 {
								sc.fail(.ImmutableTable, "cannot extend inline table");
								return null;
							}
							t
						}
						.Array(arr) => {
							if arr.is_static || arr.len == 0 {
								sc.fail(.ImmutableTable, "cannot index static or empty array");
								return null;
							}
							let elems ?[*]mut toml.Value = arr.items;
							if elems == null {
								sc.fail(.ImmutableTable, "cannot index empty array");
								return null;
							}
							match elems[arr.len - 1] {
								.Table(t) => t,
								_ => {
									sc.fail(.RedefinedTable, "array element is not a table");
									return null;
								}
							}
						}
						_ => {
							sc.fail(.RedefinedTable, "key is not a table");
							return null;
						}
					};
				}
			}
			let last = path.get(path.len - 1);
			let existing = cur.get_mut(last);
			if is_array {
				if existing == null {
					let arr = toml.ops.array.alloc(arena, false);
					let elem_tbl = toml.ops.table.alloc(arena, toml.flag.ARRAY_ELEM);
					if arr == null || elem_tbl == null {
						sc.fail(.OutOfMemory, "out of memory");
						return null;
					}
					let a = arr cast *mut toml.Array;
					let et = elem_tbl cast *mut toml.Table;
					if toml.ops.array.push(a, arena, .Table(et)) == null
						|| toml.ops.table.push(cur, arena, last, .Array(a)) == null {
						sc.fail(.OutOfMemory, "out of memory");
						return null;
					}
					return et;
				}
				return match *existing {
					.Array(a) => {
						if a.is_static {
							sc.fail(.ImmutableTable, "cannot append to static array");
							return null;
						}
						let elem_tbl = toml.ops.table.alloc(arena, toml.flag.ARRAY_ELEM);
						if elem_tbl == null
							|| toml.ops.array.push(a, arena, .Table(elem_tbl cast _)) == null {
							sc.fail(.OutOfMemory, "out of memory");
							return null;
						}
						elem_tbl cast *mut toml.Table
					}
					_ => {
						sc.fail(.RedefinedTable, "key is not an array of tables");
						null
					}
				};
			}
			if existing == null {
				let nt = toml.ops.table.alloc(arena, toml.flag.EXPLICIT);
				if nt == null
					|| toml.ops.table.push(cur, arena, last, .Table(nt cast _)) == null {
					sc.fail(.OutOfMemory, "out of memory");
					return null;
				}
				return nt cast *mut toml.Table;
			}
			match *existing {
				.Table(t) => {
					let bad_flags = toml.flag.EXPLICIT | toml.flag.INLINE | toml.flag.DOTTED;
					if (t.flags & bad_flags) != 0 {
						sc.fail(.RedefinedTable, "table cannot be redefined");
						return null;
					}
					t.flags |= toml.flag.EXPLICIT;
					t
				}
				_ => {
					sc.fail(.RedefinedTable, "key is not a table");
					null
				}
			}
		}

		pub fn inline_tbl<A Allocator>(
			sc *mut toml.scanner.Scanner,
			arena *mut std.mem.arena.Allocator<A>,
			out *mut toml.Value
		) bool {
			let start_line = sc.line;
			let start_col = sc.col;
			let _ = sc.advance();
			let tbl = toml.ops.table.alloc(arena, toml.flag.INLINE);
			if tbl == null {
				sc.fail(.OutOfMemory, "out of memory");
				return false;
			}
			let t = tbl cast *mut toml.Table;
			toml.scanner.skip.ws(sc);
			if sc.peek(0) == '}' {
				let _ = sc.advance();
				*out = .Table(t);
				return true;
			}
			for {
				toml.scanner.skip.ws(sc);
				if sc.at_eof() || sc.peek(0) == '\n' || sc.peek(0) == '\r' {
					sc.fail_at(
						.UnterminatedInlineTable,
						start_line,
						start_col,
						"unterminated inline table"
					);
					return false;
				}
				if !key.pair(sc, arena, t) {
					return false;
				}
				toml.scanner.skip.ws(sc);
				let b = sc.peek(0);
				if b == ',' {
					let _ = sc.advance();
					toml.scanner.skip.ws(sc);
					if sc.peek(0) == '}' {
						sc.fail(.UnexpectedToken, "trailing comma is not allowed in inline table");
						return false;
					}
					continue;
				}
				if b == '}' {
					let _ = sc.advance();
					*out = .Table(t);
					return true;
				}
				sc.fail(.UnexpectedToken, "expected ',' or '}' in inline table");
				return false;
			}
		}
	}

	fn value<A Allocator>(
		sc *mut toml.scanner.Scanner,
		arena *mut std.mem.arena.Allocator<A>,
		out *mut toml.Value
	) bool {
		let b = sc.peek(0);
		if b == '"' {
			let mut s []u8 = "";
			if !toml.scanner.scan.string.basic(sc, arena, true, &s) {
				return false;
			}
			*out = .String(s);
			return true;
		}
		if b == '\'' {
			let mut s []u8 = "";
			if !toml.scanner.scan.string.literal(sc, arena, true, &s) {
				return false;
			}
			*out = .String(s);
			return true;
		}
		if b == '[' {
			return array(sc, arena, out);
		}
		if b == '{' {
			return table.inline_tbl(sc, arena, out);
		}
		sc.scan_scalar(out)
	}

	fn array<A Allocator>(
		sc *mut toml.scanner.Scanner,
		arena *mut std.mem.arena.Allocator<A>,
		out *mut toml.Value
	) bool {
		let start_line = sc.line;
		let start_col = sc.col;
		let _ = sc.advance();
		let arr = toml.ops.array.alloc(arena, true);
		if arr == null {
			sc.fail(.OutOfMemory, "out of memory");
			return false;
		}
		let a = arr cast *mut toml.Array;
		for {
			if !toml.scanner.skip.trivia(sc) {
				return false;
			}
			if sc.at_eof() {
				sc.fail_at(.UnterminatedArray, start_line, start_col, "unterminated array");
				return false;
			}
			if sc.peek(0) == ']' {
				let _ = sc.advance();
				*out = .Array(a);
				return true;
			}
			let mut elem toml.Value = .Boolean(false);
			if !value(sc, arena, &elem) {
				return false;
			}
			if toml.ops.array.push(a, arena, elem) == null {
				sc.fail(.OutOfMemory, "out of memory");
				return false;
			}
			if !toml.scanner.skip.trivia(sc) {
				return false;
			}
			if sc.peek(0) == ',' {
				let _ = sc.advance();
				continue;
			}
			if sc.peek(0) == ']' {
				let _ = sc.advance();
				*out = .Array(a);
				return true;
			}
			sc.fail(.UnexpectedToken, "expected ',' or ']' in array");
			return false;
		}
	}

}
