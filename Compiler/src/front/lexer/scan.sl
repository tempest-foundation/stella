mod front.lexer;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "std/mem.sl";
import "std/str.sl";

/// Represents the `Lexer` data structure.

impl Lexer {
	/// Executes `lex_number`.
	pub fn lex_number(self *mut Lexer) bool {
		let start_pos = self.pos;
		let mut start = self.cur_loc();
		let mut base u8 = 10;
		if self.peek(0) == '0' && self.peek(1) == 'x' {
			base = 16;
			let _ = self.adv();
			let _ = self.adv();
		} else if self.peek(0) == '0' && self.peek(1) == 'o' {
			base = 8;
			let _ = self.adv();
			let _ = self.adv();
		} else if self.peek(0) == '0' && self.peek(1) == 'b' {
			base = 2;
			let _ = self.adv();
			let _ = self.adv();
		}

		let mut is_float = false;
		let mut has_digits = false;
		if !self.consume_digits(base, start, start_pos, &has_digits) {
			return false;
		}
		if !has_digits {
			start.length = char.span_len(self.pos, start_pos);
			if base == 16 {
				self.report_diag(
					front.log.Level.Error,
					start,
					"missing digits after '0x'",
					front.log.DiagCode.LexInvalidNumber
				);
			} else if base == 8 {
				self.report_diag(
					front.log.Level.Error,
					start,
					"missing digits after '0o'",
					front.log.DiagCode.LexInvalidNumber
				);
			} else if base == 2 {
				self.report_diag(
					front.log.Level.Error,
					start,
					"missing digits after '0b'",
					front.log.DiagCode.LexInvalidNumber
				);
			} else {
				self.report_diag(
					front.log.Level.Error,
					start,
					"invalid number literal",
					front.log.DiagCode.LexInvalidNumber
				);
			}
			return false;
		}

		let allows_float = (base == 10 || base == 16) && !self.prev_is_dot;
		if allows_float && self.peek(0) == '.' {
			let next_c = self.peek(1);
			if char.digit.for_base(next_c, base) {
				is_float = true;
				let _ = self.adv();
				let mut frac_digits = false;
				if !self.consume_digits(base, start, start_pos, &frac_digits) {
					return false;
				}
			} else if next_c == '_' {
				start.length = (self.pos - start_pos) cast i32;
				self.report_diag(
					front.log.Level.Error,
					start,
					"numeric separator '_' must appear between valid digits",
					front.log.DiagCode.LexInvalidNumber
				);
				return false;
			}
		}

		if allows_float && ((base == 16 && (self.peek(0) == 'p' || self.peek(0) == 'P'))
						|| (base == 10 && (self.peek(0) == 'e' || self.peek(0) == 'E'))) {
			is_float = true;
			let _ = self.adv();
			if self.peek(0) == '+' || self.peek(0) == '-' {
				let _ = self.adv();
			}
			let mut exp_digits = false;
			if !self.consume_digits(10, start, start_pos, &exp_digits) {
				return false;
			}
			if !exp_digits {
				start.length = char.span_len(self.pos, start_pos);
				self.report_diag(
					front.log.Level.Error,
					start,
					"malformed exponent in floating-point literal",
					front.log.DiagCode.LexInvalidNumber
				);
				return false;
			}
		}

		let mut has_lossy_suffix = false;
		if is_float && self.peek(0) == '~' {
			has_lossy_suffix = true;
			let _ = self.adv();
		}
		if allows_float && (self.peek(0) == 'f' || self.peek(0) == 'F') {
			is_float = true;
			let _ = self.adv();
		}
		if is_float && !has_lossy_suffix && self.peek(0) == '~' {
			has_lossy_suffix = true;
			let _ = self.adv();
		}
		if is_float && self.peek(0) == '~' {
			start.length = (self.pos - start_pos + 1) cast i32;
			self.report_diag(
				front.log.Level.Error,
				start,
				"duplicate `~` suffix on floating-point literal",
				front.log.DiagCode.LexInvalidNumber
			);
			return false;
		}
		if self.peek(0) == '_' || (self.peek(0) == '.' && self.peek(1) == '_') {
			start.length = char.span_len(self.pos, start_pos);
			self.report_diag(
				front.log.Level.Error,
				start,
				"numeric separator '_' must appear between valid digits",
				front.log.DiagCode.LexInvalidNumber
			);
			return false;
		}

		let raw []u8 = self.src[start_pos..self.pos];
		start.length = raw.len cast i32;
		let kind front.token.TokenKind = if is_float {
			front.token.TokenKind.FloatLit
		} else {
			front.token.TokenKind.IntLit
		};
		let mut tok = front.token.Token.new(kind, start);
		tok.text = raw;
		if is_float {
			tok.flt_val = literal.parse.float(raw);
		} else {
			let pi = literal.parse.int(raw);
			tok.int_val = if pi.ok { pi.value } else { 0 };
			if pi.overflow {
				self.report_diag(
					front.log.Level.Error,
					start,
					"integer literal exceeds the maximum supported value",
					front.log.DiagCode.LexInvalidNumber
				);
			}
		}
		self.push_tok(tok);
		true
	}

	/// Executes `lex_string` (lex string).
	pub fn lex_string(self *mut Lexer, is_cstring bool) bool {
		let start_pos = self.pos;
		let mut start = self.cur_loc();
		if is_cstring {
			let _ = self.adv();
		}
		let _ = self.adv();

		let mut cap usize = 32;
		let mut len usize = 0;
		let mut buf ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(self.arena, cap) cast ?[*]mut u8;
		if buf == null {
			return false;
		}

		for self.pos < self.src.len && self.peek(0) != '"' {
			let c = self.adv();
			let mut out_byte = c;
			if c == '\\' {
				if self.pos >= self.src.len {
					break;
				}
				let e = self.adv();
				if e == 'x' {
					let mut v u32 = 0;
					let mut count i32 = 0;
					for count < 2 && self.pos < self.src.len && char.digit.hex(self.peek(0)) {
						v = (v << 4) | (char.hex_val(self.adv()) cast u32);
						count += 1;
					}
					if count != 2 {
						self.report_diag(
							front.log.Level.Error,
							start,
							"hex escape requires exactly two digits",
							front.log.DiagCode.LexInvalidCharacter
						);
					}
					out_byte = (v & 255) cast u8;
				} else {
					let mut v u32 = 0;
					if !lex_escape(e, &v) {
						self.report_diag(
							front.log.Level.Warning,
							start,
							"unknown escape",
							front.log.DiagCode.WarningGeneral
						);
						v = e cast u32;
					}
					out_byte = (v & 255) cast u8;
				}
			}
			if len == cap {
				let new_cap = cap * 2;
				let nb ?[*]mut u8 =
					front.aosoa.arena_mem.try_alloc(self.arena, new_cap) cast ?[*]mut u8;
				if nb == null {
					return false;
				}
				std.mem.copy(nb, buf, len);
				buf = nb;
				cap = new_cap;
			}
			buf[len] = out_byte;
			len += 1;
		}

		if self.peek(0) == '"' {
			let _ = self.adv();
		} else {
			start.length = 1;
			self.report_diag(
				front.log.Level.Error,
				start,
				"unterminated string literal",
				front.log.DiagCode.LexUnterminatedString
			);
		}

		start.length = (self.pos - start_pos) cast i32;
		let mut tok front.token.Token = front.token.Token.new(
			front.token.TokenKind.StringLit,
			start
		);
		tok.is_cstring = is_cstring;
		tok.owns_text = true;
		tok.text = buf[0..len];
		if self.line != start.line {
			tok.end_line = self.line;
			tok.end_column = self.col;
		}
		self.push_tok(tok);
		true
	}

	/// Executes `lex_char` (lex char).
	pub fn lex_char(self *mut Lexer) bool {
		let start_pos = self.pos;
		let mut start = self.cur_loc();
		let _ = self.adv();
		let mut v u32 = 0;
		let mut has_value = false;
		if self.peek(0) == '\\' {
			let _ = self.adv();
			let e = self.adv();
			has_value = true;
			if e == 'x' {
				let mut count i32 = 0;
				for count < 2 && self.pos < self.src.len && char.digit.hex(self.peek(0)) {
					v = (v << 4) | (char.hex_val(self.adv()) cast u32);
					count += 1;
				}
				if count != 2 {
					self.report_diag(
						front.log.Level.Error,
						start,
						"hex escape requires exactly two digits",
						front.log.DiagCode.LexInvalidCharacter
					);
				}
			} else if !lex_escape(e, &v) {
				self.report_diag(
					front.log.Level.Warning,
					start,
					"unknown escape",
					front.log.DiagCode.WarningGeneral
				);
				v = e cast u32;
			}
		} else if self.peek(0) != 0 && self.peek(0) != '\'' {
			v = self.adv() cast u32;
			has_value = true;
		}
		if !has_value {
			self.report_diag(
				front.log.Level.Error,
				start,
				"empty char literal",
				front.log.DiagCode.LexUnterminatedChar
			);
		}
		if self.peek(0) == '\'' {
			let _ = self.adv();
		} else {
			start.length = 1;
			self.report_diag(
				front.log.Level.Error,
				start,
				"unterminated char literal",
				front.log.DiagCode.LexUnterminatedChar
			);
		}
		start.length = (self.pos - start_pos) cast i32;
		let mut tok front.token.Token = front.token.Token.new(
			front.token.TokenKind.CharLit,
			start
		);
		tok.char_val = v & 255;
		tok.text = self.src[start_pos..self.pos];
		if self.line != start.line {
			tok.end_line = self.line;
			tok.end_column = self.col;
		}
		self.push_tok(tok);
		true
	}

	/// Executes `lex_arith_op` (lex arith op).
	pub fn lex_arith_op(
		self *mut Lexer,
		op front.token.Op,
		start_pos usize,
		start_loc front.log.SourceLoc
	) {
		let mut tok front.token.Token = front.token.Token.new(
			front.token.TokenKind.Operator,
			start_loc
		);
		tok.op = op;
		if self.peek(0) == '%' {
			let _ = self.adv();
			tok.variant = front.token.OpVariant.Wrap;
		} else if self.peek(0) == '|' {
			let _ = self.adv();
			tok.variant = front.token.OpVariant.Sat;
		}
		if self.peek(0) == '=' {
			let _ = self.adv();
			tok.compound_assignment = true;
		}
		tok.text = self.src[start_pos..self.pos];
		tok.loc.length = tok.text.len cast i32;
		self.push_tok(tok);
	}

	/// Executes `lex_simple_compound_op` (lex simple compound op).
	pub fn lex_simple_compound_op(
		self *mut Lexer,
		op front.token.Op,
		start_pos usize,
		start_loc front.log.SourceLoc
	) {
		let mut tok front.token.Token = front.token.Token.new(
			front.token.TokenKind.Operator,
			start_loc
		);
		tok.op = op;
		if self.peek(0) == '=' {
			let _ = self.adv();
			tok.compound_assignment = true;
		}
		tok.text = self.src[start_pos..self.pos];
		tok.loc.length = tok.text.len cast i32;
		self.push_tok(tok);
	}

	/// Executes `tokenize` (tokenize).
	pub fn tokenize(self *mut Lexer) bool {
		for self.pos < self.src.len {
			if !self.skip_ws_comments() {
				return false;
			}
			if self.pos >= self.src.len {
				break;
			}
			let c = self.peek(0);
			if c == 'c' && self.peek(1) == '"' {
				if !self.lex_string(true) {
					return false;
				}
				continue;
			}
			if char.ident.start(c) {
				if !self.lex_ident_or_kw() {
					return false;
				}
				continue;
			}
			if c == '@' {
				if !self.lex_builtin_module() {
					return false;
				}
				continue;
			}
			if c == '#' && char.ident.start(self.peek(1)) {
				if !self.lex_flag_ref() {
					return false;
				}
				continue;
			}
			if char.digit.dec(c) {
				if !self.lex_number() {
					return false;
				}
				continue;
			}
			if c == '"' {
				if !self.lex_string(false) {
					return false;
				}
				continue;
			}
			if c == '\'' {
				if !self.lex_char() {
					return false;
				}
				continue;
			}

			let start_pos = self.pos;
			let start_loc = self.cur_loc();
			let _ = self.adv();

			if c == '(' {
				let mut t front.token.Token = front.token.Token.new(
					front.token.TokenKind.LParen,
					start_loc
				);
				t.text = "(";
				t.loc.length = 1;
				self.push_tok(t);
			} else if c == ')' {
				let mut t front.token.Token = front.token.Token.new(
					front.token.TokenKind.RParen,
					start_loc
				);
				t.text = ")";
				t.loc.length = 1;
				self.push_tok(t);
			} else if c == '{' {
				let mut t front.token.Token = front.token.Token.new(
					front.token.TokenKind.LBrace,
					start_loc
				);
				t.text = "{";
				t.loc.length = 1;
				self.push_tok(t);
			} else if c == '}' {
				let mut t front.token.Token = front.token.Token.new(
					front.token.TokenKind.RBrace,
					start_loc
				);
				t.text = "}";
				t.loc.length = 1;
				self.push_tok(t);
			} else if c == '[' {
				let mut t front.token.Token = front.token.Token.new(
					front.token.TokenKind.LBracket,
					start_loc
				);
				t.text = "[";
				t.loc.length = 1;
				self.push_tok(t);
			} else if c == ']' {
				let mut t front.token.Token = front.token.Token.new(
					front.token.TokenKind.RBracket,
					start_loc
				);
				t.text = "]";
				t.loc.length = 1;
				self.push_tok(t);
			} else if c == ',' {
				let mut t front.token.Token = front.token.Token.new(
					front.token.TokenKind.Comma,
					start_loc
				);
				t.text = ",";
				t.loc.length = 1;
				self.push_tok(t);
			} else if c == '$' {
				let mut t front.token.Token = front.token.Token.new(
					front.token.TokenKind.Dollar,
					start_loc
				);
				t.text = "$";
				t.loc.length = 1;
				self.push_tok(t);
			} else if c == '?' {
				let mut t front.token.Token = front.token.Token.new(
					front.token.TokenKind.Question,
					start_loc
				);
				t.text = "?";
				t.loc.length = 1;
				self.push_tok(t);
			} else if c == ';' {
				let mut t front.token.Token = front.token.Token.new(
					front.token.TokenKind.Semicolon,
					start_loc
				);
				t.text = ";";
				t.loc.length = 1;
				self.push_tok(t);
			} else if c == ':' {
				let mut t front.token.Token = front.token.Token.new(
					front.token.TokenKind.Colon,
					start_loc
				);
				t.text = ":";
				t.loc.length = 1;
				self.push_tok(t);
			} else if c == '~' {
				let mut t front.token.Token = front.token.Token.new(
					front.token.TokenKind.Tilde,
					start_loc
				);
				t.text = "~";
				t.loc.length = 1;
				self.push_tok(t);
			} else if c == '+' {
				self.lex_arith_op(front.token.Op.Add, start_pos, start_loc);
			} else if c == '-' {
				if self.peek(0) == '>' {
					let _ = self.adv();
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.Arrow,
						start_loc
					);
					t.text = "->";
					t.loc.length = 2;
					self.push_tok(t);
				} else {
					self.lex_arith_op(front.token.Op.Sub, start_pos, start_loc);
				}
			} else if c == '*' {
				self.lex_arith_op(front.token.Op.Mul, start_pos, start_loc);
			} else if c == '/' {
				self.lex_simple_compound_op(front.token.Op.Div, start_pos, start_loc);
			} else if c == '%' {
				self.lex_simple_compound_op(front.token.Op.Mod, start_pos, start_loc);
			} else if c == '^' {
				self.lex_simple_compound_op(front.token.Op.BitXor, start_pos, start_loc);
			} else if c == '&' {
				if self.peek(0) == '&' {
					let _ = self.adv();
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.Operator,
						start_loc
					);
					t.op = front.token.Op.LogicalAnd;
					t.text = "&&";
					t.loc.length = 2;
					self.push_tok(t);
				} else {
					self.lex_simple_compound_op(front.token.Op.BitAnd, start_pos, start_loc);
				}
			} else if c == '|' {
				if self.peek(0) == '|' {
					let _ = self.adv();
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.Operator,
						start_loc
					);
					t.op = front.token.Op.LogicalOr;
					t.text = "||";
					t.loc.length = 2;
					self.push_tok(t);
				} else {
					self.lex_simple_compound_op(front.token.Op.BitOr, start_pos, start_loc);
				}
			} else if c == '!' {
				if self.peek(0) == '=' {
					let _ = self.adv();
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.Operator,
						start_loc
					);
					t.op = front.token.Op.Ne;
					t.text = "!=";
					t.loc.length = 2;
					self.push_tok(t);
				} else {
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.Bang,
						start_loc
					);
					t.text = "!";
					t.loc.length = 1;
					self.push_tok(t);
				}
			} else if c == '=' {
				if self.peek(0) == '=' {
					let _ = self.adv();
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.Operator,
						start_loc
					);
					t.op = front.token.Op.Eq;
					t.text = "==";
					t.loc.length = 2;
					self.push_tok(t);
				} else if self.peek(0) == '>' {
					let _ = self.adv();
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.FatArrow,
						start_loc
					);
					t.text = "=>";
					t.loc.length = 2;
					self.push_tok(t);
				} else {
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.Assign,
						start_loc
					);
					t.text = "=";
					t.loc.length = 1;
					self.push_tok(t);
				}
			} else if c == '<' {
				if self.peek(0) == '<' {
					let _ = self.adv();
					self.lex_simple_compound_op(front.token.Op.Shl, start_pos, start_loc);
				} else if self.peek(0) == '=' {
					let _ = self.adv();
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.Operator,
						start_loc
					);
					t.op = front.token.Op.Le;
					t.text = "<=";
					t.loc.length = 2;
					self.push_tok(t);
				} else {
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.Operator,
						start_loc
					);
					t.op = front.token.Op.Lt;
					t.text = "<";
					t.loc.length = 1;
					self.push_tok(t);
				}
			} else if c == '>' {
				if self.peek(0) == '>' {
					let _ = self.adv();
					self.lex_simple_compound_op(front.token.Op.Shr, start_pos, start_loc);
				} else if self.peek(0) == '=' {
					let _ = self.adv();
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.Operator,
						start_loc
					);
					t.op = front.token.Op.Ge;
					t.text = ">=";
					t.loc.length = 2;
					self.push_tok(t);
				} else {
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.Operator,
						start_loc
					);
					t.op = front.token.Op.Gt;
					t.text = ">";
					t.loc.length = 1;
					self.push_tok(t);
				}
			} else if c == '.' {
				if self.peek(0) == '.' && self.peek(1) == '.' {
					let _ = self.adv();
					let _ = self.adv();
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.DotDotDot,
						start_loc
					);
					t.text = "...";
					t.loc.length = 3;
					self.push_tok(t);
				} else if self.peek(0) == '.' {
					let _ = self.adv();
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.DotDot,
						start_loc
					);
					t.text = "..";
					t.loc.length = 2;
					self.push_tok(t);
				} else {
					let mut t front.token.Token = front.token.Token.new(
						front.token.TokenKind.Dot,
						start_loc
					);
					t.text = ".";
					t.loc.length = 1;
					self.push_tok(t);
				}
			} else {
				let mut err_loc = start_loc;
				err_loc.length = 1;
				self.report_diag(
					front.log.Level.Error,
					err_loc,
					"unexpected character",
					front.log.DiagCode.LexInvalidCharacter
				);
				return false;
			}
		}

		let eof_tok front.token.Token = front.token.Token.new(
			front.token.TokenKind.Eof,
			self.cur_loc()
		);
		self.push_tok(eof_tok);
		!front.log.has_error(self.diag)
	}
}
