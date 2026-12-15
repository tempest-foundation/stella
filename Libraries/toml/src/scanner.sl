mod toml.scanner;
import "./datetime.sl";
import "./number.sl";
import "./types.sl";
import "./utf8.sl";
import "std/mem.sl";
import "std/str.sl";

/// Byte buffer grown in an arena for decoding strings.
pub struct ByteBuf {
	ptr ?[*]mut u8,
	len usize,
	cap usize
}

impl ByteBuf {
	/// Initializes an empty `ByteBuf`.
	pub fn init() ByteBuf {
		.{ ptr = null, len = 0, cap = 0 }
	}

	/// Returns the accumulated bytes as a slice.
	pub fn as_slice(self *Self) []u8 {
		let p ?[*]mut u8 = self.ptr;
		if p == null || self.len == 0 {
			return "";
		}
		(p cast [*]u8)[0..self.len]
	}
}

/// Arena-backed byte buffer helpers.
pub mod buf {
	/// Appends a single byte `b` to `out_buf`.
	pub fn push<A Allocator>(
		out_buf *mut ByteBuf,
		arena *mut std.mem.arena.Allocator<A>,
		b u8
	) bool {
		if out_buf.len == out_buf.cap {
			let new_cap usize = if out_buf.cap == 0 { 32 } else { out_buf.cap * 2 };
			let np = match arena.alloc(new_cap, 1) {
				.Ok(raw) => raw cast [*]mut u8,
				.Err(_) => return false
			};
			let op ?[*]mut u8 = out_buf.ptr;
			if op != null && out_buf.len > 0 {
				std.mem.copy(np, op, out_buf.len);
			}
			out_buf.ptr = np;
			out_buf.cap = new_cap;
		}
		let p ?[*]mut u8 = out_buf.ptr;
		if p == null {
			return false;
		}
		p[out_buf.len] = b;
		out_buf.len += 1;
		true
	}

	/// Encodes Unicode scalar value `cp` as UTF-8 and appends it to `out_buf`.
	pub fn push_utf8<A Allocator>(
		out_buf *mut ByteBuf,
		arena *mut std.mem.arena.Allocator<A>,
		cp u32
	) bool {
		if cp <= 0x7F {
			return push(out_buf, arena, cp cast u8);
		}
		if cp <= 0x7FF {
			return push(out_buf, arena, (0xC0 | (cp >> 6)) cast u8)
				&& push(out_buf, arena, (0x80 | (cp & 0x3F)) cast u8);
		}
		if cp <= 0xFFFF {
			if cp >= 0xD800 && cp <= 0xDFFF {
				return false;
			}
			return push(out_buf, arena, (0xE0 | (cp >> 12)) cast u8)
				&& push(out_buf, arena, (0x80 | ((cp >> 6) & 0x3F)) cast u8)
				&& push(out_buf, arena, (0x80 | (cp & 0x3F)) cast u8);
		}
		if cp <= 0x10FFFF {
			return push(out_buf, arena, (0xF0 | (cp >> 18)) cast u8)
				&& push(out_buf, arena, (0x80 | ((cp >> 12) & 0x3F)) cast u8)
				&& push(out_buf, arena, (0x80 | ((cp >> 6) & 0x3F)) cast u8)
				&& push(out_buf, arena, (0x80 | (cp & 0x3F)) cast u8);
		}
		false
	}
}

/// Character classification predicates for TOML 1.0.
pub mod char_is {
	/// Returns true for valid bare-key characters (`[A-Za-z0-9_-]`).
	pub export fn bare_key(b u8) bool {
		(b >= 'A' && b <= 'Z') || (b >= 'a' && b <= 'z') || (b >= '0' && b <= '9')
			|| b == '_' || b == '-'
	}

	/// Returns true for control characters disallowed in comments and strings.
	pub export fn disallowed_control(b u8) bool {
		(b <= 0x08) || (b >= 0x0A && b <= 0x1F) || b == 0x7F
	}

	/// Returns true for ASCII decimal digits.
	pub export fn digit(b u8) bool {
		b >= '0' && b <= '9'
	}
}

/// Cursor over a UTF-8 TOML source buffer with line/column tracking.
pub struct Scanner {
	/// Full source slice being scanned.
	pub src []u8,
	/// Current byte offset.
	pub pos usize,
	/// Current one-based line number.
	pub line usize,
	/// Current one-based column number.
	pub col usize,
	/// True once an error has been recorded.
	pub has_err bool,
	/// First recorded scan error.
	pub err toml.Error
}

impl Scanner {
	/// Initializes a `Scanner` at the start of `src`.
	pub export fn init(src []u8) Scanner {
		.{
			src = src,
			pos = 0,
			line = 1,
			col = 1,
			has_err = false,
			err = .{ kind = .UnexpectedToken, line = 1, column = 1, message = "" }
		}
	}

	/// Records an error at the current position if none has been recorded yet.
	pub export fn fail(self *mut Self, kind toml.ErrorKind, msg []u8) {
		if !self.has_err {
			self.has_err = true;
			self.err = .{
				kind = kind,
				line = self.line,
				column = self.col,
				message = msg
			};
		}
	}

	/// Records an error at explicit `(line, col)` if none has been recorded yet.
	pub export fn fail_at(
		self *mut Self,
		kind toml.ErrorKind,
		line usize,
		col usize,
		msg []u8
	) {
		if !self.has_err {
			self.has_err = true;
			self.err = .{
				kind = kind,
				line = line,
				column = col,
				message = msg
			};
		}
	}

	/// Returns true when at end of input.
	pub export fn at_eof(self *Self) bool {
		self.pos >= self.src.len
	}

	/// Peeks the byte at `pos + offset`, or `0` if out of bounds.
	pub export fn peek(self *Self, offset usize) u8 {
		if self.pos + offset >= self.src.len {
			return 0;
		}
		self.src[self.pos + offset]
	}

	/// Advances by one byte, updating `line` and `col`.
	pub export fn advance(self *mut Self) u8 {
		if self.pos >= self.src.len {
			return 0;
		}
		let b = self.src[self.pos];
		self.pos += 1;
		if b == '\n' {
			self.line += 1;
			self.col = 1;
		} else if (b & 0xC0) != 0x80 {
			self.col += 1;
		}
		b
	}

	/// Consumes an LF or CRLF newline if present.
	pub export fn accept_newline(self *mut Self) bool {
		if self.peek(0) == '\n' {
			let _ = self.advance();
			return true;
		}
		if self.peek(0) == '\r' && self.peek(1) == '\n' {
			let _ = self.advance();
			let _ = self.advance();
			return true;
		}
		false
	}

	/// Consumes end-of-line (optional whitespace, optional comment, then newline or EOF).
	pub export fn expect_eol_or_eof(self *mut Self) bool {
		skip.ws(self);
		if self.peek(0) == '#' {
			if !skip.comment(self) {
				return false;
			}
		}
		if self.at_eof() || self.accept_newline() {
			return true;
		}
		self.fail(.UnexpectedToken, "expected newline or end of file");
		false
	}

	/// Scans a scalar token (boolean, integer, float, or date-time).
	pub export fn scan_scalar(self *mut Self, out *mut toml.Value) bool {
		let start = self.pos;
		let start_line = self.line;
		let start_col = self.col;
		for !self.at_eof() {
			let b = self.peek(0);
			if b == ',' || b == ']' || b == '}' || b == '#' || b == '\n' || b == '\r' {
				break;
			}
			if b == ' ' || b == '\t' {
				if self.pos - start == 10
					&& toml.datetime.is.date_prefix(self.src[start..self.pos])
					&& char_is.digit(self.peek(1)) {
					let _ = self.advance();
					continue;
				}
				break;
			}
			let _ = self.advance();
		}
		let tok = self.src[start..self.pos];
		if tok.len == 0 {
			self.fail_at(.UnexpectedToken, start_line, start_col, "expected value");
			return false;
		}
		if std.str.eq(tok, "true") {
			*out = .Boolean(true);
			return true;
		}
		if std.str.eq(tok, "false") {
			*out = .Boolean(false);
			return true;
		}
		if std.str.eq(tok, "inf") || std.str.eq(tok, "+inf") {
			*out = .Float((0x7FF0000000000000 cast u64) bitcast _);
			return true;
		}
		if std.str.eq(tok, "-inf") {
			*out = .Float((0xFFF0000000000000 cast u64) bitcast _);
			return true;
		}
		if std.str.eq(tok, "nan") || std.str.eq(tok, "+nan") {
			*out = .Float((0x7FF8000000000000 cast u64) bitcast _);
			return true;
		}
		if std.str.eq(tok, "-nan") {
			*out = .Float((0xFFF8000000000000 cast u64) bitcast _);
			return true;
		}
		if toml.datetime.looks_like(tok) {
			let mut dt toml.DateTime = .{
				year = 0,
				month = 0,
				day = 0,
				hour = 0,
				minute = 0,
				second = 0,
				nanosecond = 0,
				offset_minutes = 0,
				has_date = false,
				has_time = false,
				has_offset = false
			};
			if !toml.datetime.parse(tok, &dt) {
				self.fail_at(.InvalidDateTime, start_line, start_col, "invalid date-time");
				return false;
			}
			if dt.has_date && dt.has_time && dt.has_offset {
				*out = .OffsetDateTime(dt);
			} else if dt.has_date && dt.has_time {
				*out = .LocalDateTime(dt);
			} else if dt.has_date {
				*out = .LocalDate(dt);
			} else {
				*out = .LocalTime(dt);
			}
			return true;
		}
		if toml.number.looks_like_float(tok) {
			let mut f f64 = 0.0;
			if !toml.number.parse.float(tok, &f) {
				self.fail_at(.InvalidNumber, start_line, start_col, "invalid float");
				return false;
			}
			*out = .Float(f);
			return true;
		}
		let mut iv i64 = 0;
		if !toml.number.parse.int(tok, &iv) {
			self.fail_at(.InvalidNumber, start_line, start_col, "invalid integer");
			return false;
		}
		*out = .Integer(iv);
		true
	}
}

/// Whitespace and comment skipping helpers for `Scanner`.
pub mod skip {
	/// Skips horizontal TOML whitespace (space and tab).
	pub export fn ws(sc *mut Scanner) {
		for !sc.at_eof() {
			let b = sc.peek(0);
			if b == ' ' || b == '\t' {
				let _ = sc.advance();
			} else {
				break;
			}
		}
	}

	/// Skips `# ...` comment to end of line, rejecting disallowed control characters.
	pub export fn comment(sc *mut Scanner) bool {
		if sc.peek(0) != '#' {
			return true;
		}
		let _ = sc.advance();
		for !sc.at_eof() {
			let b = sc.peek(0);
			if b == '\n' || (b == '\r' && sc.peek(1) == '\n') {
				break;
			}
			if char_is.disallowed_control(b) {
				sc.fail(.UnexpectedToken, "disallowed control character in comment");
				return false;
			}
			let _ = sc.advance();
		}
		true
	}

	/// Skips whitespace, newlines, and `#` comments.
	pub export fn trivia(sc *mut Scanner) bool {
		for !sc.at_eof() {
			ws(sc);
			if sc.peek(0) == '#' {
				if !comment(sc) {
					return false;
				}
			}
			if sc.accept_newline() {
				continue;
			}
			break;
		}
		true
	}
}

/// Token scanning helpers for keys and strings.
pub mod scan {
	/// Scans a single key segment (bare key, basic string, or literal string).
	pub fn key_part<A Allocator>(
		sc *mut Scanner,
		arena *mut std.mem.arena.Allocator<A>,
		out *mut []u8
	) bool {
		let b = sc.peek(0);
		if b == '"' {
			if sc.peek(1) == '"' && sc.peek(2) == '"' {
				sc.fail(.InvalidKey, "multiline strings are not allowed as keys");
				return false;
			}
			return string.basic(sc, arena, false, out);
		}
		if b == '\'' {
			if sc.peek(1) == '\'' && sc.peek(2) == '\'' {
				sc.fail(.InvalidKey, "multiline strings are not allowed as keys");
				return false;
			}
			return string.literal(sc, arena, false, out);
		}
		if !char_is.bare_key(b) {
			sc.fail(.InvalidKey, "expected key");
			return false;
		}
		let start = sc.pos;
		for !sc.at_eof() && char_is.bare_key(sc.peek(0)) {
			let _ = sc.advance();
		}
		match toml.dupe_bytes(arena, sc.src[start..sc.pos]) {
			.Some(s) => {
				*out = s;
				true
			}
			.None => {
				sc.fail(.OutOfMemory, "out of memory");
				false
			}
		}
	}

	/// String literal scanning helpers.
	pub mod string {
		/// Scans a basic string (`"..."`) or multiline basic string (`"""..."""`).
		pub fn basic<A Allocator>(
			sc *mut Scanner,
			arena *mut std.mem.arena.Allocator<A>,
			allow_multiline bool,
			out *mut []u8
		) bool {
			let start_line = sc.line;
			let start_col = sc.col;
			let is_multi = allow_multiline && sc.peek(1) == '"' && sc.peek(2) == '"';
			let _ = sc.advance();
			if is_multi {
				let _ = sc.advance();
				let _ = sc.advance();
				let _ = sc.accept_newline();
			}
			let mut out_buf = ByteBuf.init();
			for !sc.at_eof() {
				let b = sc.peek(0);
				if is_multi {
					if b == '"' && sc.peek(1) == '"' && sc.peek(2) == '"' {
						let _ = sc.advance();
						let _ = sc.advance();
						let _ = sc.advance();
						let mut extra usize = 0;
						for extra < 2 && sc.peek(0) == '"' {
							if !buf.push(&out_buf, arena, sc.advance()) {
								sc.fail(.OutOfMemory, "out of memory");
								return false;
							}
							extra += 1;
						}
						if sc.peek(0) == '"' {
							sc.fail(.UnexpectedToken, "too many quotes in multiline string");
							return false;
						}
						*out = out_buf.as_slice();
						return true;
					}
					if b == '\n' {
						let _ = sc.advance();
						if !buf.push(&out_buf, arena, '\n') {
							sc.fail(.OutOfMemory, "out of memory");
							return false;
						}
						continue;
					}
					if b == '\r' && sc.peek(1) == '\n' {
						let _ = sc.advance();
						let _ = sc.advance();
						if !buf.push(&out_buf, arena, '\r') || !buf.push(&out_buf, arena, '\n') {
							sc.fail(.OutOfMemory, "out of memory");
							return false;
						}
						continue;
					}
				} else {
					if b == '"' {
						let _ = sc.advance();
						*out = out_buf.as_slice();
						return true;
					}
					if b == '\n' || (b == '\r' && sc.peek(1) == '\n') {
						sc.fail_at(
							.UnterminatedString,
							start_line,
							start_col,
							"unterminated string"
						);
						return false;
					}
				}
				if b == '\\' {
					let _ = sc.advance();
					let esc = sc.peek(0);
					if is_multi && (esc == ' ' || esc == '\t' || esc == '\n'
						|| (esc == '\r' && sc.peek(1) == '\n')) {
						skip.ws(sc);
						if !sc.accept_newline() {
							sc.fail(.InvalidEscape, "invalid line-ending backslash");
							return false;
						}
						for !sc.at_eof() {
							skip.ws(sc);
							if !sc.accept_newline() {
								break;
							}
						}
						continue;
					}
					if !decode_escape(sc, arena, &out_buf) {
						return false;
					}
					continue;
				}
				if char_is.disallowed_control(b) {
					sc.fail(.UnexpectedToken, "disallowed control character in string");
					return false;
				}
				if !buf.push(&out_buf, arena, sc.advance()) {
					sc.fail(.OutOfMemory, "out of memory");
					return false;
				}
			}
			sc.fail_at(.UnterminatedString, start_line, start_col, "unterminated string");
			false
		}

		/// Scans a literal string (`'...'`) or multiline literal string (`'''...'''`).
		pub fn literal<A Allocator>(
			sc *mut Scanner,
			arena *mut std.mem.arena.Allocator<A>,
			allow_multiline bool,
			out *mut []u8
		) bool {
			let start_line = sc.line;
			let start_col = sc.col;
			let is_multi = allow_multiline && sc.peek(1) == '\'' && sc.peek(2) == '\'';
			let _ = sc.advance();
			if is_multi {
				let _ = sc.advance();
				let _ = sc.advance();
				let _ = sc.accept_newline();
			}
			let mut out_buf = ByteBuf.init();
			for !sc.at_eof() {
				let b = sc.peek(0);
				if is_multi {
					if b == '\'' && sc.peek(1) == '\'' && sc.peek(2) == '\'' {
						let _ = sc.advance();
						let _ = sc.advance();
						let _ = sc.advance();
						let mut extra usize = 0;
						for extra < 2 && sc.peek(0) == '\'' {
							if !buf.push(&out_buf, arena, sc.advance()) {
								sc.fail(.OutOfMemory, "out of memory");
								return false;
							}
							extra += 1;
						}
						if sc.peek(0) == '\'' {
							sc.fail(.UnexpectedToken, "too many quotes in multiline literal");
							return false;
						}
						*out = out_buf.as_slice();
						return true;
					}
					if b == '\n' {
						let _ = sc.advance();
						if !buf.push(&out_buf, arena, '\n') {
							sc.fail(.OutOfMemory, "out of memory");
							return false;
						}
						continue;
					}
					if b == '\r' && sc.peek(1) == '\n' {
						let _ = sc.advance();
						let _ = sc.advance();
						if !buf.push(&out_buf, arena, '\r') || !buf.push(&out_buf, arena, '\n') {
							sc.fail(.OutOfMemory, "out of memory");
							return false;
						}
						continue;
					}
				} else {
					if b == '\'' {
						let _ = sc.advance();
						*out = out_buf.as_slice();
						return true;
					}
					if b == '\n' || (b == '\r' && sc.peek(1) == '\n') {
						sc.fail_at(
							.UnterminatedString,
							start_line,
							start_col,
							"unterminated literal string"
						);
						return false;
					}
				}
				if char_is.disallowed_control(b) {
					sc.fail(.UnexpectedToken, "disallowed control character in literal string");
					return false;
				}
				if !buf.push(&out_buf, arena, sc.advance()) {
					sc.fail(.OutOfMemory, "out of memory");
					return false;
				}
			}
			sc.fail_at(.UnterminatedString, start_line, start_col, "unterminated literal string");
			false
		}
	}

	fn decode_escape<A Allocator>(
		sc *mut Scanner,
		arena *mut std.mem.arena.Allocator<A>,
		out_buf *mut ByteBuf
	) bool {
		if sc.at_eof() {
			sc.fail(.InvalidEscape, "unexpected EOF in escape sequence");
			return false;
		}
		let esc = sc.advance();
		let mut out_b u8 = 0;
		let mut single = true;
		if esc == 'b' {
			out_b = 0x08;
		} else if esc == 't' {
			out_b = '\t';
		} else if esc == 'n' {
			out_b = '\n';
		} else if esc == 'f' {
			out_b = 0x0C;
		} else if esc == 'r' {
			out_b = '\r';
		} else if esc == '"' {
			out_b = '"';
		} else if esc == '\\' {
			out_b = '\\';
		} else {
			single = false;
		}
		if single {
			if !buf.push(out_buf, arena, out_b) {
				sc.fail(.OutOfMemory, "out of memory");
				return false;
			}
			return true;
		}
		if esc == 'u' || esc == 'U' {
			let digits usize = if esc == 'u' { 4 } else { 8 };
			let mut cp u32 = 0;
			for let mut i usize = 0; i < digits; i += 1 {
				let h = sc.peek(0);
				let mut d u32 = 0;
				if !toml.utf8.hex_digit(h, &d) {
					sc.fail(.InvalidEscape, "invalid unicode escape");
					return false;
				}
				let _ = sc.advance();
				cp = (cp << 4) | d;
			}
			if !buf.push_utf8(out_buf, arena, cp) {
				sc.fail(.InvalidEscape, "invalid unicode scalar value");
				return false;
			}
			return true;
		}
		sc.fail(.InvalidEscape, "unknown escape sequence");
		false
	}

}
