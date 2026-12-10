mod front.lexer;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "std/mem.sl";
import "std/str.sl";

/// Represents the `Lexer` data structure.

impl Lexer {
	/// Executes `report_diag` (report diag).
	pub fn report_diag(
		self *Lexer,
		level front.log.Level,
		loc front.log.SourceLoc,
		msg []u8,
		code front.log.DiagCode
	) {
		if self.emit_diagnostics {
			front.log.report(self.diag, level, loc, msg, code);
		}
	}

	/// Executes `peek` (peek).
	pub fn peek(self *Lexer, off usize) u8 {
		if self.pos + off < self.src.len {
			return self.src[self.pos + off];
		}
		0
	}

	/// Executes `adv` (adv).
	pub fn adv(self *mut Lexer) u8 {
		if self.pos >= self.src.len {
			return 0;
		}
		let c = self.src[self.pos];
		self.pos += 1;
		if c == '\n' {
			self.line += 1;
			self.col = 1;
		} else {
			self.col += 1;
		}
		c
	}

	/// Executes `cur_loc` (cur loc).
	pub fn cur_loc(self *Lexer) front.log.SourceLoc {
		front.log.SourceLoc.make(self.fname, self.line, self.col, 0)
	}

	/// Executes `push_tok` (push tok).
	pub fn push_tok(self *mut Lexer, tok front.token.Token) {
		self.prev_is_dot = tok.kind == front.token.TokenKind.Dot;
		let _ = self.out.push(tok);
	}

	/// Executes `skip_ws_comments` (skip ws comments).
	pub fn skip_ws_comments(self *mut Lexer) bool {
		for self.pos < self.src.len {
			let c = self.peek(0);
			if c == ' ' || c == '\t' || c == '\r' || c == '\n' {
				let _ = self.adv();
				continue;
			}
			if c == '/' && self.peek(1) == '/' {
				for self.pos < self.src.len && self.peek(0) != '\n' {
					let _ = self.adv();
				}
				continue;
			}
			if c == '/' && self.peek(1) == '*' {
				let mut start = self.cur_loc();
				start.length = 2;
				let _ = self.adv();
				let _ = self.adv();
				let mut closed = false;
				for self.pos < self.src.len {
					if self.peek(0) == '*' && self.peek(1) == '/' {
						let _ = self.adv();
						let _ = self.adv();
						closed = true;
						break;
					}
					let _ = self.adv();
				}
				if !closed {
					self.report_diag(
						front.log.Level.Error,
						start,
						"unterminated block comment",
						front.log.DiagCode.LexInvalidCharacter
					);
					return false;
				}
				continue;
			}
			break;
		}
		true
	}

	/// Executes `lex_ident_or_kw` (lex ident or kw).
	pub fn lex_ident_or_kw(self *mut Lexer) bool {
		let start_line = self.line;
		let start_col = self.col;
		let start_pos = self.pos;
		for self.pos < self.src.len && char.ident.cont(self.src[self.pos]) {
			self.pos += 1;
		}
		let len = self.pos - start_pos;
		self.col += len cast i32;
		let sv []u8 = self.src[start_pos..self.pos];
		let kind = kw_lookup(sv);
		let mut tok front.token.Token = front.token.Token.new(
			kind,
			front.log.SourceLoc.make(self.fname, start_line, start_col, len cast i32)
		);
		tok.text = sv;
		self.push_tok(tok);
		true
	}

	/// Executes `lex_builtin_module` (lex builtin module).
	pub fn lex_builtin_module(self *mut Lexer) bool {
		let mut start = self.cur_loc();
		let _ = self.adv();
		if !char.ident.start(self.peek(0)) {
			start.length = 1;
			self.report_diag(
				front.log.Level.Error,
				start,
				"bare '@' must be followed by an identifier",
				front.log.DiagCode.LexInvalidCharacter
			);
			return false;
		}
		let name_start = self.pos;
		for self.pos < self.src.len && char.ident.cont(self.peek(0)) {
			let _ = self.adv();
		}
		let name []u8 = self.src[name_start..self.pos];
		if !std.str.eq(name, "of") && !std.str.eq(name, "va") && !std.str.eq(name, "src")
			&& !std.str.eq(name, "syn") && !std.str.eq(name, "diag") && !std.str.eq(name, "rt")
			&& !std.str.eq(name, "atomic") {
			start.length = (name.len + 1) cast i32;
			if self.emit_diagnostics {
				let prefix []u8 = "unknown compiler builtin '@";
				let size = prefix.len + name.len + 1;
				let raw *mut u8 = front.aosoa.arena_mem.alloc(self.arena, size);
				let message [*]mut u8 = raw cast [*]mut u8;
				std.mem.copy(message, prefix.ptr, prefix.len);
				std.mem.copy((&message[prefix.len]) cast [*]mut u8, name.ptr, name.len);
				message[size - 1] = '\'' cast u8;
				self.report_diag(.Error, start, message[0..size], .LexUnknownBuiltin);
			}
			return false;
		}
		start.length = (name.len + 1) cast i32;
		let mut tok front.token.Token = front.token.Token.new(
			front.token.TokenKind.BuiltinModuleRef,
			start
		);
		tok.text = name;
		self.push_tok(tok);
		true
	}

	/// Executes `lex_flag_ref` (lex flag ref).
	pub fn lex_flag_ref(self *mut Lexer) bool {
		let mut start = self.cur_loc();
		let _ = self.adv();
		if !char.ident.start(self.peek(0)) {
			start.length = 1;
			self.report_diag(
				front.log.Level.Error,
				start,
				"bare '#' must be followed by an identifier",
				front.log.DiagCode.LexInvalidCharacter
			);
			return false;
		}
		let name_start = self.pos;
		for self.pos < self.src.len {
			for self.pos < self.src.len && char.ident.cont(self.peek(0)) {
				let _ = self.adv();
			}
			if self.peek(0) == '.' && char.ident.cont(self.peek(1)) {
				let _ = self.adv();
			} else {
				break;
			}
		}
		let name []u8 = self.src[name_start..self.pos];
		start.length = (name.len + 1) cast i32;
		let mut tok front.token.Token = front.token.Token.new(
			front.token.TokenKind.FlagRef,
			start
		);
		tok.text = name;
		self.push_tok(tok);
		true
	}

	/// Executes `consume_digits` (consume digits).
	pub fn consume_digits(
		self *mut Lexer,
		base u8,
		start front.log.SourceLoc,
		start_pos usize,
		has_digits_out *mut bool
	) bool {
		*has_digits_out = false;
		for self.pos < self.src.len {
			let c = self.peek(0);
			if char.digit.for_base(c, base) {
				let _ = self.adv();
				*has_digits_out = true;
				continue;
			}
			if c == '_' {
				let next_c = self.peek(1);
				if !(*has_digits_out) || !char.digit.for_base(next_c, base) {
					let len = char.span_len(self.pos, start_pos);
					let err_loc front.log.SourceLoc = front.log.SourceLoc.make(
						start.file,
						start.line,
						start.column,
						len
					);
					self.report_diag(
						front.log.Level.Error,
						err_loc,
						"numeric separator '_' must appear between valid digits",
						front.log.DiagCode.LexInvalidNumber
					);
					return false;
				}
				let _ = self.adv();
				continue;
			}
			break;
		}
		true
	}

	/// Executes `lex_number` (lex number).
}
