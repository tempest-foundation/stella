mod front.parser;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "std/mem.sl";
import "std/str.sl";

fn opening_delimiter(p *Parser, closing front.token.TokenKind) front.log.SourceLoc {
	let opening front.token.TokenKind = match closing {
		.RParen => .LParen,
		.RBracket => .LBracket,
		.RBrace => .LBrace,
		_ => return front.log.SourceLoc.empty()
	};
	let toks []front.token.Token = p.toks.as_slice();
	let mut depth usize = 0;
	for let mut i usize = p.idx; i > 0; {
		i -= 1;
		let token = toks[i];
		if token.kind == closing {
			depth += 1;
		} else if token.kind == opening {
			if depth == 0 {
				return token.loc;
			}
			depth -= 1;
		}
	}
	front.log.SourceLoc.empty()
}

impl Parser {
	/// Executes `peek` (peek).
	pub fn peek(self *Parser, off usize) front.token.Token {
		let toks []front.token.Token = self.toks.as_slice();
		if toks.len == 0 {
			return front.token.Token.new(front.token.TokenKind.Eof, front.log.SourceLoc.empty());
		}
		let i = self.idx + off;
		if i >= toks.len {
			return toks[toks.len - 1];
		}
		toks[i]
	}

	/// Advances the parser and returns the consumed token.
	$diag.discard
	pub fn consume(self *mut Parser) front.token.Token {
		let t = self.peek(0);
		let n = self.toks.len();
		if n > 0 && self.idx < n - 1 {
			self.idx += 1;
		}
		t
	}

	/// Executes `at` (at).
	pub fn at(self *Parser, k front.token.TokenKind) bool {
		self.peek(0).kind == k
	}

	/// Executes `at_binop` (at binop).
	pub fn at_binop(self *Parser, o front.token.Op) bool {
		let t = self.peek(0);
		t.kind == front.token.TokenKind.Operator && t.op == o && !t.compound_assignment
	}

	/// Executes `accept` (accept).
	pub fn accept(self *mut Parser, k front.token.TokenKind) bool {
		if self.at(k) {
			self.consume();
			return true;
		}
		false
	}

	/// Describes the expected syntax and the current token without consuming it.
	pub fn report_expected(self *mut Parser, what []u8) {
		let t = self.peek(0);
		front.log.report.error_span(
			self.diag,
			t.span(),
			self.expected_message(t, what),
			.ParseExpectedToken,
			"",
			front.log.SourceLoc.empty()
		);
	}

	fn expected_message(self *mut Parser, t front.token.Token, what []u8) []u8 {
		let mut inner []u8 = what;
		let mut suffix []u8 = "";
		if what.len >= 2 && what[0] == '\'' {
			for let mut qi usize = 1; qi < what.len; qi += 1 {
				if what[qi] == '\'' {
					inner = what[1..qi];
					if qi + 1 < what.len {
						suffix = what[qi + 1..what.len];
					}
					break;
				}
			}
		}
		let literal = t.kind == .StringLit || t.kind == .CharLit;
		let quoted = !literal && t.kind != .Eof && t.text.len > 0;
		let found []u8 = match t.kind {
			.Eof => "end of file",
			.StringLit => "a string literal",
			.CharLit => "a character literal",
			_ => if quoted { t.text } else { front.token.kind.name(t.kind) }
		};
		let tick []u8 = if quoted { "`" } else { "" };
		let expected_tick []u8 = if what.len > 0 && what[0] == '\'' { "`" } else { "" };
		let parts [9][]u8 = [
			"expected ",
			expected_tick,
			inner,
			expected_tick,
			suffix,
			" but got ",
			tick,
			found,
			tick
		];
		self.diagnostic_text(parts[0..parts.len])
	}

	fn diagnostic_text(self *mut Parser, parts [][]u8) []u8 {
		let mut size usize = 0;
		for let mut i usize = 0; i < parts.len; i += 1 {
			size += parts[i].len;
		}
		let raw *mut u8 = front.aosoa.arena_mem.alloc(&self.aosoa.arena, size);
		let buf [*]mut u8 = raw cast [*]mut u8;
		let mut pos usize = 0;
		for let mut i usize = 0; i < parts.len; i += 1 {
			let part []u8 = parts[i];
			if part.len > 0 {
				std.mem.copy((&buf[pos]) cast [*]mut u8, part.ptr, part.len);
				pos += part.len;
			}
		}
		buf[0..size]
	}

	/// Consumes the expected token or reports a parser error.
	$diag.discard
	pub fn expect(self *mut Parser, k front.token.TokenKind, what []u8) bool {
		if self.accept(k) {
			return true;
		}
		let t = self.peek(0);
		let msg []u8 = self.expected_message(t, what);
		let opener = opening_delimiter(self, k);
		let separator = k == .Semicolon || k == .Colon;
		let can_insert = separator || (t.kind == .Eof && opener.line > 0);
		let replacement []u8 = if can_insert { front.token.kind.name(k) } else { "" };
		let hint_parts [3][]u8 = ["insert `", replacement, "`"];
		let edits [1]front.log.SourceEdit = [.{
			span = front.log.SourceSpan.at(t.loc),
			replacement = replacement
		}];
		let suggestions [1]front.log.Suggestion = [.{
			message = if can_insert { self.diagnostic_text(hint_parts[0..3]) } else { "" },
			applicability = .MachineApplicable,
			edits = edits[0..1]
		}];
		let notes [1]front.log.RelatedNote = [
			front.log.RelatedNote.at("opening delimiter is here", opener)
		];
		let mut diag front.log.Diagnostic = front.log.Diagnostic.make(
			.Error,
			.ParseExpectedToken,
			msg,
			t.span()
		);
		if can_insert {
			diag.suggestions = suggestions[0..1];
		}
		if opener.line > 0 {
			diag.related = notes[0..1];
		}
		front.log.emit(self.diag, diag);
		if t.kind != .Eof && !separator {
			self.consume();
		}
		false
	}

	/// Parses a `[!]name[(args...)]` attribute into an `AttrId`, or `null_id.ATTR` on error.
	fn parse_one_attribute(self *mut Parser, in_list bool) front.aosoa.AttrId {
		let aloc = self.peek(0).loc;
		let mut negated = false;
		let mut aname []u8 = "";
		if self.accept(front.token.TokenKind.Bang) {
			negated = true;
		}
		let mut aname_buf [256]u8;
		if is_tok.attr_name(self.peek(0).kind) {
			let first []u8 = self.consume().text;
			if !self.at(front.token.TokenKind.Dot) {
				aname = first;
			} else {
				let mut aname_len usize = 0;
				let mut too_long = false;
				if first.len <= aname_buf.len {
					for let mut i usize = 0; i < first.len; i += 1 {
						aname_buf[i] = first[i];
					}
					aname_len = first.len;
				} else {
					too_long = true;
				}
				for self.accept(front.token.TokenKind.Dot) {
					if !is_tok.attr_name(self.peek(0).kind) {
						self.report_expected("attribute name after '.'");
						break;
					}
					let seg []u8 = self.consume().text;
					if !too_long && aname_len + 1 + seg.len <= aname_buf.len {
						aname_buf[aname_len] = '.';
						aname_len += 1;
						for let mut i usize = 0; i < seg.len; i += 1 {
							aname_buf[aname_len + i] = seg[i];
						}
						aname_len += seg.len;
					} else {
						too_long = true;
					}
				}
				if too_long {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						aloc,
						"attribute name exceeds maximum length",
						front.log.DiagCode.InvalidAttribute
					);
				} else {
					let dst ?*mut u8 = self.aosoa.arena.alloc(aname_len, 1);
					if dst != null {
						let dst_ptr [*]mut u8 = dst cast [*]mut u8;
						for let mut i usize = 0; i < aname_len; i += 1 {
							dst_ptr[i] = aname_buf[i];
						}
						aname = dst_ptr[0..aname_len];
					}
				}
			}
		} else {
			self.report_expected("attribute name");
			if in_list && !self.at(front.token.TokenKind.RBracket)
				&& !self.at(front.token.TokenKind.Eof) {
				self.consume();
			}
			return front.aosoa.null_id.ATTR;
		}
		let mut args_buf front.aosoa.ValList<u32>;
		let mut is_str_buf front.aosoa.ValList<u32>;
		args_buf.init();
		is_str_buf.init();
		if self.accept(front.token.TokenKind.LParen) {
			for !self.at(front.token.TokenKind.RParen)
				&& !self.at(front.token.TokenKind.Eof) {
				let arg_tok = self.peek(0);
				if arg_tok.kind == front.token.TokenKind.StringLit {
					self.consume();
					let _ = args_buf.push(
						&self.aosoa.arena,
						self.aosoa.intern_str(arg_tok.text).raw
					);
					let _ = is_str_buf.push(&self.aosoa.arena, 1);
				} else if arg_tok.kind == front.token.TokenKind.IntLit || arg_tok.kind
					== front.token.TokenKind.Ident {
					self.consume();
					let _ = args_buf.push(
						&self.aosoa.arena,
						self.aosoa.intern_str(arg_tok.text).raw
					);
					let _ = is_str_buf.push(&self.aosoa.arena, 0);
				} else {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						arg_tok.loc,
						"expected attribute argument",
						front.log.DiagCode.ParseExpectedToken
					);
					self.consume();
				}
				if !self.at(front.token.TokenKind.RParen) {
					self.expect(front.token.TokenKind.Comma, "',' or ')' in attribute");
				}
			}
			self.expect(front.token.TokenKind.RParen, "')' after attribute arguments");
		}
		let args_sp front.aosoa.SpanU32 = self.aosoa.push_u32_span(
			args_buf.data[0..args_buf.len]
		);
		let str_sp front.aosoa.SpanU32 = self.aosoa.push_u32_span(
			is_str_buf.data[0..is_str_buf.len]
		);
		return self.aosoa.alloc_attr(
			aname,
			negated,
			args_sp,
			str_sp,
			aloc
		);
	}

	/// Parses `$attr` and `$[...]` attributes into `(attrs, loc)`.
	pub fn parse_attributes(
		self *mut Parser
	) (front.aosoa.SpanU32, front.log.SourceLoc) {
		let mut attr_ids front.aosoa.ValList<u32>;
		attr_ids.init();
		let mut first_loc = front.log.SourceLoc.empty();
		for self.at(front.token.TokenKind.Dollar) {
			let list_loc = self.peek(0).loc;
			if first_loc.line == 0 {
				first_loc = list_loc;
			}
			self.consume();
			if self.accept(front.token.TokenKind.LBracket) {
				for !self.at(front.token.TokenKind.RBracket)
					&& !self.at(front.token.TokenKind.Eof) {
					let aid = self.parse_one_attribute(true);
					if !aid.is_null() {
						let _ = attr_ids.push(&self.aosoa.arena, aid.raw);
					}
					if !self.accept(front.token.TokenKind.Comma) {
						break;
					}
				}
				self.expect(front.token.TokenKind.RBracket, "']' after attributes");
			} else {
				let aid = self.parse_one_attribute(false);
				if !aid.is_null() {
					let _ = attr_ids.push(&self.aosoa.arena, aid.raw);
				}
			}
		}
		(self.aosoa.push_u32_span(attr_ids.data[0..attr_ids.len]), first_loc)
	}

	/// Executes `starts_type_at` (starts type at).
	pub fn starts_type_at(self *Parser, mut pos usize) bool {
		let toks []front.token.Token = self.toks.as_slice();
		if toks.len == 0 || pos >= toks.len {
			return false;
		}
		let orig_pos = pos;
		for pos < toks.len {
			let mut next_pos = pos;
			if toks[next_pos].kind == front.token.TokenKind.Question {
				next_pos += 1;
				if next_pos >= toks.len {
					return false;
				}
			}
			if toks[next_pos].kind == front.token.TokenKind.Operator
				&& toks[next_pos].op == front.token.Op.Mul
				&& !toks[next_pos].compound_assignment {
				pos = next_pos + 1;
				for pos < toks.len && (toks[pos].kind == front.token.TokenKind.KwMut
					|| toks[pos].kind == front.token.TokenKind.KwVolatile) {
					pos += 1;
				}
				continue;
			}
			if toks[next_pos].kind == front.token.TokenKind.LBracket
				&& next_pos + 2 < toks.len
				&& toks[next_pos + 1].kind == front.token.TokenKind.Operator
				&& toks[next_pos + 1].op == front.token.Op.Mul
				&& !toks[next_pos + 1].compound_assignment
				&& toks[next_pos + 2].kind == front.token.TokenKind.RBracket {
				pos = next_pos + 3;
				for pos < toks.len && (toks[pos].kind == front.token.TokenKind.KwMut
					|| toks[pos].kind == front.token.TokenKind.KwVolatile) {
					pos += 1;
				}
				continue;
			}
			if next_pos != pos {
				return false;
			}
			break;
		}
		if pos >= toks.len {
			return false;
		}
		let k = toks[pos].kind;
		if k == front.token.TokenKind.Ident || k == front.token.TokenKind.KwFn
			|| k == front.token.TokenKind.KwType || k == front.token.TokenKind.KwOpaque
			|| k == front.token.TokenKind.KwSelf || k == front.token.TokenKind.LParen {
			return true;
		}
		if k == front.token.TokenKind.Bang {
			if pos > orig_pos {
				return true;
			}
			let next = pos + 1;
			if next >= toks.len {
				return true;
			}
			let nk = toks[next].kind;
			return nk == front.token.TokenKind.Comma || nk == front.token.TokenKind.RParen
				|| nk == front.token.TokenKind.Semicolon || nk == front.token.TokenKind.LBrace
				|| nk == front.token.TokenKind.RBrace || nk == front.token.TokenKind.Assign
				|| (nk == front.token.TokenKind.Operator && !toks[next].compound_assignment
					&& (toks[next].op == front.token.Op.Gt || toks[next].op == front.token.Op.Shr
						|| toks[next].op == front.token.Op.BitOr));
		}
		if k == front.token.TokenKind.LBracket {
			let mut depth i32 = 0;
			for pos < toks.len {
				if toks[pos].kind == front.token.TokenKind.LBracket {
					depth += 1;
				} else if toks[pos].kind == front.token.TokenKind.RBracket {
					depth -= 1;
					if depth == 0 {
						pos += 1;
						for pos < toks.len
							&& (toks[pos].kind == front.token.TokenKind.KwMut
							|| toks[pos].kind == front.token.TokenKind.KwVolatile) {
							pos += 1;
						}
						return self.starts_type_at(pos);
					}
				}
				pos += 1;
			}
		}
		false
	}

	/// Returns true if a generic type name (`Foo<...>`) ends immediately before `)`.
	pub fn starts_generic_type_before_rparen(self *Parser) bool {
		let toks []front.token.Token = self.toks.as_slice();
		let mut pos = self.idx;
		if pos >= toks.len || toks[pos].kind != front.token.TokenKind.Ident {
			return false;
		}
		pos += 1;
		for pos + 1 < toks.len && toks[pos].kind == front.token.TokenKind.Dot
			&& toks[pos + 1].kind == front.token.TokenKind.Ident {
			pos += 2;
		}
		if pos >= toks.len || toks[pos].kind != front.token.TokenKind.Operator
			|| toks[pos].compound_assignment || toks[pos].op != front.token.Op.Lt {
			return false;
		}
		let mut depth i32 = 0;
		for pos < toks.len {
			let t = toks[pos];
			if t.kind == front.token.TokenKind.Operator && !t.compound_assignment && t.op
				== front.token.Op.Lt {
				depth += 1;
			} else if t.kind == front.token.TokenKind.Operator && !t.compound_assignment && t.op
				== front.token.Op.Gt {
				depth -= 1;
				if depth == 0 {
					return pos + 1 < toks.len && toks[pos + 1].kind == front.token.TokenKind.RParen;
				}
			} else if t.kind == front.token.TokenKind.Semicolon || t.kind
				== front.token.TokenKind.LBrace
				|| t.kind == front.token.TokenKind.RBrace || t.kind == front.token.TokenKind.Eof {
				return false;
			}
			pos += 1;
		}
		false
	}

	/// Executes `generic_call_suffix_at` starting at token offset `offset`.
	pub fn generic_call_suffix_at(self *Parser, offset usize) bool {
		let toks []front.token.Token = self.toks.as_slice();
		let mut pos = self.idx + offset;
		if pos >= toks.len {
			return false;
		}
		let first = toks[pos];
		if first.kind != front.token.TokenKind.Operator || first.compound_assignment
			|| first.op != front.token.Op.Lt {
			return false;
		}
		let mut depth i32 = 0;
		for pos < toks.len {
			let t = toks[pos];
			if t.kind == front.token.TokenKind.Operator && !t.compound_assignment && t.op
				== front.token.Op.Lt {
				depth += 1;
			} else if t.kind == front.token.TokenKind.Operator && !t.compound_assignment && t.op
				== front.token.Op.Gt {
				depth -= 1;
				if depth == 0 {
					let next_pos = pos + 1;
					if next_pos < toks.len {
						let nk = toks[next_pos].kind;
						return nk == front.token.TokenKind.LParen || nk == front.token.TokenKind.Dot
							|| nk == front.token.TokenKind.LBrace;
					}
					return false;
				}
			} else if t.kind == front.token.TokenKind.Semicolon || t.kind
				== front.token.TokenKind.LBrace
				|| t.kind == front.token.TokenKind.RBrace || t.kind == front.token.TokenKind.Eof {
				return false;
			}
			pos += 1;
		}
		false
	}

	/// Executes `generic_call_suffix` (generic call suffix).
	pub fn generic_call_suffix(self *Parser) bool {
		self.generic_call_suffix_at(0)
	}

	/// Returns true when the current token can close a generic `<...>` list (`>` or `>>`).
	pub fn at_gt_close(self *Parser) bool {
		self.pending_gt || self.at_binop(front.token.Op.Gt) || self.at_binop(front.token.Op.Shr)
	}

	/// Consumes one `>` closing a generic `<...>` list, splitting `>>` via `pending_gt`.
	pub fn consume_gt_close(self *mut Parser) bool {
		if self.pending_gt {
			self.pending_gt = false;
			return true;
		}
		if self.at_binop(front.token.Op.Gt) {
			self.consume();
			return true;
		}
		if self.at_binop(front.token.Op.Shr) {
			self.consume();
			self.pending_gt = true;
			return true;
		}
		false
	}

	/// Parses `<...>` generic arguments into a `SpanU32` of `GenericArgId`s.
	pub fn parse_generic_args(self *mut Parser) front.aosoa.SpanU32 {
		if !self.at_binop(front.token.Op.Lt) {
			return front.aosoa.EMPTY_SPAN;
		}
		self.consume();
		let prev_parsing = self.parsing_generic_arg;
		let prev_nesting = self.generic_arg_nesting;
		self.parsing_generic_arg = true;
		self.generic_arg_nesting = 0;

		let mut gbuf front.aosoa.ValList<u32>;
		gbuf.init();
		for !self.at_gt_close() && !self.at(front.token.TokenKind.Eof) {
			let loc = self.peek(0).loc;
			let mut kind = front.aosoa.GenericArgKind.Type;
			let mut ty front.aosoa.TypeRefId = front.aosoa.null_id.TYPEREF;
			let mut val front.aosoa.ExprId = front.aosoa.null_id.EXPR;
			if self.starts_type_at(self.idx) {
				kind = front.aosoa.GenericArgKind.Type;
				ty = self.parse_type();
			} else {
				kind = front.aosoa.GenericArgKind.Value;
				val = self.parse_expr();
			}
			let gid = self.aosoa.alloc_generic_arg(kind, ty, val, loc);
			let _ = gbuf.push(&self.aosoa.arena, gid.raw);
			if !self.at_gt_close() {
				self.expect(front.token.TokenKind.Comma, "',' or '>' in generic arguments");
			}
		}
		if !self.consume_gt_close() {
			self.report_expected("'>' closing generic arguments");
		}
		self.parsing_generic_arg = prev_parsing;
		self.generic_arg_nesting = prev_nesting;
		self.aosoa.push_u32_span(gbuf.data[0..gbuf.len])
	}

	/// Executes `parse_type` (parse type).
	pub fn parse_type(self *mut Parser) front.aosoa.TypeRefId {
		let mut ptr_locs front.aosoa.ValList<front.log.SourceLoc> =
			front.aosoa.ValList<front.log.SourceLoc>.empty();
		let mut ptr_muts = front.aosoa.ValList<bool>.empty();
		let mut ptr_vols = front.aosoa.ValList<bool>.empty();
		let mut ptr_manys = front.aosoa.ValList<bool>.empty();
		let mut ptr_nullables = front.aosoa.ValList<bool>.empty();
		for self.at_binop(front.token.Op.Mul)
			|| (self.at(front.token.TokenKind.LBracket)
				&& self.peek(1).kind == front.token.TokenKind.Operator
				&& self.peek(1).op == front.token.Op.Mul
				&& !self.peek(1).compound_assignment
				&& self.peek(2).kind == front.token.TokenKind.RBracket)
			|| (self.at(front.token.TokenKind.Question)
				&& ((self.peek(1).kind == front.token.TokenKind.Operator
					&& self.peek(1).op == front.token.Op.Mul
					&& !self.peek(1).compound_assignment)
					|| (self.peek(1).kind == front.token.TokenKind.LBracket
						&& self.peek(2).kind == front.token.TokenKind.Operator
						&& self.peek(2).op == front.token.Op.Mul
						&& !self.peek(2).compound_assignment
						&& self.peek(3).kind == front.token.TokenKind.RBracket))) {
			let ploc = self.peek(0).loc;
			let is_nullable = self.accept(front.token.TokenKind.Question);
			let mut is_many = false;
			if self.at(front.token.TokenKind.LBracket) {
				is_many = true;
				self.consume();
				self.consume();
				self.consume();
			} else {
				self.consume();
			}
			let mut is_mut = false;
			let mut is_vol = false;
			for self.at(front.token.TokenKind.KwMut) || self.at(front.token.TokenKind.KwVolatile) {
				if self.accept(front.token.TokenKind.KwMut) {
					is_mut = true;
				} else {
					self.consume();
					is_vol = true;
				}
			}
			let _ = ptr_locs.push(&self.aosoa.arena, ploc);
			let _ = ptr_muts.push(&self.aosoa.arena, is_mut);
			let _ = ptr_vols.push(&self.aosoa.arena, is_vol);
			let _ = ptr_manys.push(&self.aosoa.arena, is_many);
			let _ = ptr_nullables.push(&self.aosoa.arena, is_nullable);
		}

		let mut attr_loc = front.log.SourceLoc.empty();
		let mut type_attrs = front.aosoa.EMPTY_SPAN;
		if self.at(front.token.TokenKind.Dollar) {
			let (pa, pl) = self.parse_attributes();
			type_attrs = pa;
			attr_loc = pl;
			if !self.at(front.token.TokenKind.KwFn) {
				front.log.report(
					self.diag,
					front.log.Level.Error,
					attr_loc,
					"attributes on type references are only allowed on function types 'fn(...)'",
					front.log.DiagCode.InvalidAttribute
				);
			}
		}

		let mut base front.aosoa.TypeRefId = front.aosoa.null_id.TYPEREF;
		if self.at(front.token.TokenKind.KwFn) {
			let loc = self.peek(0).loc;
			self.consume();
			self.expect(front.token.TokenKind.LParen, "'('");
			let r front.aosoa.TypeRefId = self.aosoa.alloc_typeref(
				front.aosoa.TypeRefKind.Function,
				loc
			);
			self.aosoa.set_typeref_fn_attrs(r, type_attrs);
			let mut pbuf front.aosoa.ValList<u32>;
			pbuf.init();
			for !self.at(front.token.TokenKind.RParen) && !self.at(front.token.TokenKind.Eof) {
				if self.accept(front.token.TokenKind.DotDotDot) {
					self.aosoa.set_typeref_flag(r, front.aosoa.typeref_flag.FN_VARIADIC, true);
					break;
				}
				let p = self.parse_type();
				if p.is_valid() {
					let _ = pbuf.push(&self.aosoa.arena, p.raw);
				}
				if !self.at(front.token.TokenKind.RParen) {
					self.expect(front.token.TokenKind.Comma, "comma or ')'");
				}
			}
			self.expect(front.token.TokenKind.RParen, "')'");
			self.aosoa.set_typeref_fn_params(r, self.aosoa.push_u32_span(pbuf.data[0..pbuf.len]));
			if self.starts_type_at(self.idx) || self.at(front.token.TokenKind.Dollar)
				|| self.at(front.token.TokenKind.Bang) {
				self.aosoa.set_typeref_fn_ret(r, self.parse_type());
			}
			self.aosoa.set_typeref_name(r, "fn");
			base = r;
		} else if self.at(front.token.TokenKind.LBracket) {
			let lloc = self.peek(0).loc;
			self.consume();
			if self.accept(front.token.TokenKind.RBracket) {
				let mut is_mut = false;
				let mut is_vol = false;
				for self.at(front.token.TokenKind.KwMut)
					|| self.at(front.token.TokenKind.KwVolatile) {
					if self.accept(front.token.TokenKind.KwMut) {
						is_mut = true;
					} else {
						self.consume();
						is_vol = true;
					}
				}
				let elem = self.parse_type();
				let r front.aosoa.TypeRefId = self.aosoa.alloc_typeref(
					front.aosoa.TypeRefKind.Slice,
					lloc
				);
				self.aosoa.set_typeref_flag(r, front.aosoa.typeref_flag.MUTABLE, is_mut);
				self.aosoa.set_typeref_flag(r, front.aosoa.typeref_flag.VOLATILE, is_vol);
				self.aosoa.set_typeref_base(r, elem);
				base = r;
			} else {
				let mut len_expr front.aosoa.ExprId = front.aosoa.null_id.EXPR;
				let mut len usize = 0;
				let mut inferred = false;
				if self.at(front.token.TokenKind.Ident) && std.str.eq(self.peek(0).text, "_") {
					self.consume();
					inferred = true;
				} else {
					len_expr = self.parse_expr();
					if len_expr.is_valid()
						&& self.aosoa.expr_kind(len_expr) == front.aosoa.ExprKind.IntLit {
						len = self.aosoa.expr_int_val(len_expr) cast usize;
					}
				}
				self.expect(front.token.TokenKind.RBracket, "']'");
				let elem = self.parse_type();
				let r front.aosoa.TypeRefId = self.aosoa.alloc_typeref(
					front.aosoa.TypeRefKind.Array,
					lloc
				);
				self.aosoa.set_typeref_array_len(r, len);
				self.aosoa.set_typeref_array_len_expr(r, len_expr);
				self.aosoa.set_typeref_flag(
					r,
					front.aosoa.typeref_flag.ARRAY_LEN_INFERRED,
					inferred
				);
				self.aosoa.set_typeref_base(r, elem);
				base = r;
			}
		} else if self.at(front.token.TokenKind.BuiltinModuleRef)
			&& std.str.eq(self.peek(0).text, "va") {
			let loc = self.peek(0).loc;
			self.consume();
			self.expect(front.token.TokenKind.Dot, "'.' after '@va'");
			if !self.at(front.token.TokenKind.Ident) || !std.str.eq(self.peek(0).text, "list") {
				self.report_expected("member '@va.list' in a type reference");
				return front.aosoa.null_id.TYPEREF;
			}
			self.consume();
			let r front.aosoa.TypeRefId = self.aosoa.alloc_typeref(
				front.aosoa.TypeRefKind.Named,
				loc
			);
			self.aosoa.set_typeref_name(r, "@va.list");
			self.aosoa.set_typeref_single(r, "@va.list");
			let mut pbuf [1]u32;
			pbuf[0] = self.aosoa.intern_str("@va.list").raw;
			self.aosoa.set_typeref_path(r, self.aosoa.push_u32_span(pbuf[0..1]));
			base = r;
		} else if self.at(front.token.TokenKind.BuiltinModuleRef)
			&& std.str.eq(self.peek(0).text, "of") {
			let loc = self.peek(0).loc;
			self.consume();
			self.expect(front.token.TokenKind.Dot, "'.' after '@of'");
			if !(self.at(front.token.TokenKind.Ident) || self.at(front.token.TokenKind.KwType))
				|| !std.str.eq(self.peek(0).text, "type") {
				self.report_expected("member '@of.type' in a type reference");
				return front.aosoa.null_id.TYPEREF;
			}
			self.consume();
			self.expect(front.token.TokenKind.LParen, "'(' after '@of.type'");
			let r front.aosoa.TypeRefId = self.aosoa.alloc_typeref(
				front.aosoa.TypeRefKind.TypeOf,
				loc
			);
			self.aosoa.set_typeref_typeof_expr(r, self.parse_expr());
			self.expect(front.token.TokenKind.RParen, "')' after '@of.type'");
			base = r;
		} else if self.at(front.token.TokenKind.KwType) {
			let loc = self.peek(0).loc;
			self.consume();
			let r front.aosoa.TypeRefId = self.aosoa.alloc_typeref(
				front.aosoa.TypeRefKind.Named,
				loc
			);
			self.aosoa.set_typeref_name(r, "type");
			self.aosoa.set_typeref_single(r, "type");
			base = r;
		} else if self.at(front.token.TokenKind.KwOpaque) {
			let loc = self.peek(0).loc;
			self.consume();
			let r front.aosoa.TypeRefId = self.aosoa.alloc_typeref(
				front.aosoa.TypeRefKind.Opaque,
				loc
			);
			self.aosoa.set_typeref_name(r, "opaque");
			base = r;
		} else if self.at(front.token.TokenKind.Bang) {
			let loc = self.peek(0).loc;
			self.consume();
			let r front.aosoa.TypeRefId = self.aosoa.alloc_typeref(
				front.aosoa.TypeRefKind.Never,
				loc
			);
			self.aosoa.set_typeref_name(r, "!");
			base = r;
		} else if self.at(front.token.TokenKind.LParen) {
			let loc = self.peek(0).loc;
			self.consume();
			if self.accept(front.token.TokenKind.RParen) {
				let r front.aosoa.TypeRefId = self.aosoa.alloc_typeref(
					front.aosoa.TypeRefKind.Tuple,
					loc
				);
				base = r;
			} else {
				let mut ebuf front.aosoa.ValList<u32>;
				ebuf.init();
				let mut has_comma = false;
				for !self.at(front.token.TokenKind.RParen) && !self.at(front.token.TokenKind.Eof) {
					let elem = self.parse_type();
					if elem.is_valid() {
						let _ = ebuf.push(&self.aosoa.arena, elem.raw);
					}
					if self.accept(front.token.TokenKind.Comma) {
						has_comma = true;
					} else {
						break;
					}
				}
				self.expect(front.token.TokenKind.RParen, "')'");
				if ebuf.len == 1 && !has_comma {
					base = .{ raw = ebuf.data[0] };
				} else {
					let r front.aosoa.TypeRefId = self.aosoa.alloc_typeref(
						front.aosoa.TypeRefKind.Tuple,
						loc
					);
					self.aosoa.set_typeref_tuple_elems(
						r,
						self.aosoa.push_u32_span(ebuf.data[0..ebuf.len])
					);
					base = r;
				}
			}
		} else if self.at(front.token.TokenKind.KwSelf) {
			let loc = self.peek(0).loc;
			self.consume();
			let r front.aosoa.TypeRefId = self.aosoa.alloc_typeref(
				front.aosoa.TypeRefKind.SelfType,
				loc
			);
			self.aosoa.set_typeref_name(r, "Self");
			self.aosoa.set_typeref_single(r, "Self");
			base = r;
		} else if self.at(front.token.TokenKind.Ident) && std.str.eq(self.peek(0).text, "_") {
			let loc = self.peek(0).loc;
			self.consume();
			base = self.aosoa.alloc_typeref(front.aosoa.TypeRefKind.Inferred, loc);
		} else if self.at(front.token.TokenKind.Ident) {
			let loc = self.peek(0).loc;
			let first []u8 = self.consume().text;
			let is_sized_prim bool = self.at_binop(front.token.Op.Lt)
				&& (std.str.eq(first, "u") || std.str.eq(first, "i") || std.str.eq(first, "f"));
			if is_sized_prim {
				self.consume();
				let prev_parsing = self.parsing_generic_arg;
				let prev_nesting = self.generic_arg_nesting;
				self.parsing_generic_arg = true;
				self.generic_arg_nesting = 0;
				let width_expr = self.parse_expr();
				if self.at_binop(front.token.Op.Gt) {
					self.consume();
				} else {
					self.report_expected("'>' closing bit width");
				}
				self.parsing_generic_arg = prev_parsing;
				self.generic_arg_nesting = prev_nesting;
				let prim_kind u32 = if std.str.eq(first, "u") {
					0
				} else if std.str.eq(first, "i") {
					1
				} else {
					2
				};
				let r front.aosoa.TypeRefId = self.aosoa.alloc_typeref(
					front.aosoa.TypeRefKind.SizedPrim,
					loc
				);
				self.aosoa.set_typeref_base(r, .{ raw = prim_kind });
				self.aosoa.set_typeref_typeof_expr(r, width_expr);
				base = r;
			} else {
				let r front.aosoa.TypeRefId = self.aosoa.alloc_typeref(
					front.aosoa.TypeRefKind.Named,
					loc
				);
				let mut pbuf front.aosoa.ValList<u32>;
				pbuf.init();
				let _ = pbuf.push(&self.aosoa.arena, self.aosoa.intern_str(first).raw);
				self.aosoa.set_typeref_single(r, first);
				self.aosoa.set_typeref_name(r, first);
				for self.at(front.token.TokenKind.Dot) {
					self.consume();
					if self.at(front.token.TokenKind.Ident) {
						let seg []u8 = self.consume().text;
						let _ = pbuf.push(&self.aosoa.arena, self.aosoa.intern_str(seg).raw);
						self.aosoa.set_typeref_name(r, seg);
						self.aosoa.set_typeref_single(r, "");
					} else {
						self.report_expected("identifier after '.' in type");
						break;
					}
				}
				self.aosoa.set_typeref_path(r, self.aosoa.push_u32_span(pbuf.data[0..pbuf.len]));
				if self.at_binop(front.token.Op.Lt) {
					self.aosoa.set_typeref_generic_args(r, self.parse_generic_args());
				}
				base = r;
			}
		} else {
			let ut = self.peek(0);
			let mut mb [128]u8;
			let mut mp usize = 0;
			let pfx []u8 = "expected type, got `";
			for let mut ci usize = 0; ci < pfx.len && mp < 120; ci += 1 {
				mb[mp] = pfx[ci];
				mp += 1;
			}
			for let mut ci usize = 0; ci < ut.text.len && mp < 120; ci += 1 {
				mb[mp] = ut.text[ci];
				mp += 1;
			}
			mb[mp] = '`' cast u8;
			mp += 1;
			front.log.report(
					self.diag,
				front.log.Level.Error,
				ut.loc,
				mb[0..mp],
				front.log.DiagCode.ParseExpectedToken
			);
			return front.aosoa.null_id.TYPEREF;
		}

		let mut i = ptr_locs.len;
		for i > 0 {
			i -= 1;
			let p front.aosoa.TypeRefId = self.aosoa.alloc_typeref(
				front.aosoa.TypeRefKind.Pointer,
				ptr_locs.data[i]
			);
			self.aosoa.set_typeref_flag(p, front.aosoa.typeref_flag.MUTABLE, ptr_muts.data[i]);
			self.aosoa.set_typeref_flag(p, front.aosoa.typeref_flag.MANY, ptr_manys.data[i]);
			self.aosoa.set_typeref_flag(p, front.aosoa.typeref_flag.VOLATILE, ptr_vols.data[i]);
			self.aosoa.set_typeref_flag(
				p,
				front.aosoa.typeref_flag.NULLABLE,
				ptr_nullables.data[i]
			);
			self.aosoa.set_typeref_base(p, base);
			base = p;
		}
		base
	}
}
