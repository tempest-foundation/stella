mod front.parser;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "std/mem.sl";
import "std/str.sl";

impl Parser {
	/// Parses a built-in module call such as `@of.size(...)` or `@va.arg(...)`.
	pub fn parse_builtin_call(
		self *mut Parser,
		module []u8,
		member []u8,
		loc front.log.SourceLoc
	) front.aosoa.ExprId {
		let mut kind = front.aosoa.ExprKind.Sizeof;
		if std.str.eq(module, "@of") && std.str.eq(member, "size") {
			kind = front.aosoa.ExprKind.Sizeof;
		} else if std.str.eq(module, "@of") && std.str.eq(member, "align") {
			kind = front.aosoa.ExprKind.Alignof;
		} else if std.str.eq(module, "@of") && std.str.eq(member, "bits") {
			kind = front.aosoa.ExprKind.Bitsof;
		} else if std.str.eq(module, "@of") && std.str.eq(member, "offset") {
			kind = front.aosoa.ExprKind.Offsetof;
		} else if std.str.eq(module, "@of") && std.str.eq(member, "len") {
			kind = front.aosoa.ExprKind.LenOf;
		} else if std.str.eq(module, "@of") && std.str.eq(member, "type") {
			kind = front.aosoa.ExprKind.TypeValue;
		} else if std.str.eq(module, "@of.name") && std.str.eq(member, "type") {
			kind = front.aosoa.ExprKind.NameOfType;
		} else if std.str.eq(module, "@of.name") && std.str.eq(member, "tag") {
			kind = front.aosoa.ExprKind.NameOfTag;
		} else if std.str.eq(module, "@of.mod") && std.str.eq(member, "entry") {
			kind = front.aosoa.ExprKind.ModEntry;
		} else if std.str.eq(module, "@of.mod") && std.str.eq(member, "decl") {
			kind = front.aosoa.ExprKind.ModDecl;
		} else if std.str.eq(module, "@of.fn") && std.str.eq(member, "params") {
			kind = front.aosoa.ExprKind.FnParams;
		} else if std.str.eq(module, "@of.fn") && std.str.eq(member, "ret") {
			kind = front.aosoa.ExprKind.FnRet;
		} else if std.str.eq(module, "@va") && std.str.eq(member, "start") {
			kind = front.aosoa.ExprKind.VaStart;
		} else if std.str.eq(module, "@va") && std.str.eq(member, "copy") {
			kind = front.aosoa.ExprKind.VaCopy;
		} else if std.str.eq(module, "@va") && std.str.eq(member, "end") {
			kind = front.aosoa.ExprKind.VaEnd;
		} else if std.str.eq(module, "@va") && std.str.eq(member, "arg") {
			kind = front.aosoa.ExprKind.VaArg;
		} else if std.str.eq(module, "@src") && std.str.eq(member, "file") {
			kind = front.aosoa.ExprKind.SrcFile;
		} else if std.str.eq(module, "@src") && std.str.eq(member, "line") {
			kind = front.aosoa.ExprKind.SrcLine;
		} else if std.str.eq(module, "@src")
			&& (std.str.eq(member, "fn") || std.str.eq(member, "func")) {
			kind = front.aosoa.ExprKind.SrcFn;
		} else if std.str.eq(module, "@src") && std.str.eq(member, "column") {
			kind = front.aosoa.ExprKind.SrcColumn;
		} else if std.str.eq(module, "@src") && std.str.eq(member, "embed") {
			kind = front.aosoa.ExprKind.SrcEmbed;
		} else if std.str.eq(module, "@syn") && std.str.eq(member, "stringify") {
			kind = front.aosoa.ExprKind.Stringify;
		} else if std.str.eq(module, "@diag") && std.str.eq(member, "warn") {
			kind = front.aosoa.ExprKind.DiagWarn;
		} else if std.str.eq(module, "@diag") && std.str.eq(member, "err") {
			kind = front.aosoa.ExprKind.DiagErr;
		} else if std.str.eq(module, "@rt") && std.str.eq(member, "trap") {
			kind = front.aosoa.ExprKind.RtTrap;
		} else if std.str.eq(module, "@atomic") && std.str.eq(member, "load") {
			kind = front.aosoa.ExprKind.AtomicLoad;
		} else if std.str.eq(module, "@atomic") && std.str.eq(member, "store") {
			kind = front.aosoa.ExprKind.AtomicStore;
		} else if std.str.eq(module, "@atomic") && std.str.eq(member, "swap") {
			kind = front.aosoa.ExprKind.AtomicSwap;
		} else if std.str.eq(module, "@atomic") && std.str.eq(member, "cas") {
			kind = front.aosoa.ExprKind.AtomicCas;
		} else if std.str.eq(module, "@atomic") && std.str.eq(member, "cas_weak") {
			kind = front.aosoa.ExprKind.AtomicCasWeak;
		} else if std.str.eq(module, "@atomic") && std.str.eq(member, "fetch_add") {
			kind = front.aosoa.ExprKind.AtomicFetchAdd;
		} else if std.str.eq(module, "@atomic") && std.str.eq(member, "fetch_sub") {
			kind = front.aosoa.ExprKind.AtomicFetchSub;
		} else if std.str.eq(module, "@atomic") && std.str.eq(member, "fetch_and") {
			kind = front.aosoa.ExprKind.AtomicFetchAnd;
		} else if std.str.eq(module, "@atomic") && std.str.eq(member, "fetch_or") {
			kind = front.aosoa.ExprKind.AtomicFetchOr;
		} else if std.str.eq(module, "@atomic") && std.str.eq(member, "fetch_xor") {
			kind = front.aosoa.ExprKind.AtomicFetchXor;
		} else if std.str.eq(module, "@atomic") && std.str.eq(member, "fence") {
			kind = front.aosoa.ExprKind.AtomicFence;
		} else {
			front.log.report(
					self.diag,
				front.log.Level.Error,
				loc,
				"unknown built-in module member",
				front.log.DiagCode.ParseExpectedToken
			);
			return self.aosoa.alloc_expr(front.aosoa.ExprKind.Sizeof, loc);
		}

		let e = self.aosoa.alloc_expr(kind, loc);
		self.consume();

		if kind == front.aosoa.ExprKind.SrcFile || kind == front.aosoa.ExprKind.SrcLine
			|| kind == front.aosoa.ExprKind.SrcFn || kind == front.aosoa.ExprKind.SrcColumn
			|| kind == front.aosoa.ExprKind.RtTrap || kind == front.aosoa.ExprKind.ModEntry {
			self.expect(front.token.TokenKind.RParen, "')' after built-in");
			return e;
		}
		if kind == front.aosoa.ExprKind.TypeValue {
			self.aosoa.set_expr_layout_type(e, self.parse_type());
			self.expect(front.token.TokenKind.RParen, "')' after '@of.type'");
			return e;
		}
		if kind == front.aosoa.ExprKind.ModDecl {
			self.aosoa.set_expr_lhs(e, self.parse_expr());
			self.expect(front.token.TokenKind.Comma, "',' after module argument");
			self.aosoa.set_expr_rhs(e, self.parse_expr());
			self.expect(front.token.TokenKind.RParen, "')'");
			return e;
		}
		if kind == front.aosoa.ExprKind.AtomicLoad || kind == front.aosoa.ExprKind.AtomicStore
			|| kind == front.aosoa.ExprKind.AtomicSwap || kind == front.aosoa.ExprKind.AtomicCas
			|| kind == front.aosoa.ExprKind.AtomicCasWeak
			|| kind == front.aosoa.ExprKind.AtomicFetchAdd
			|| kind == front.aosoa.ExprKind.AtomicFetchSub
			|| kind == front.aosoa.ExprKind.AtomicFetchAnd
			|| kind == front.aosoa.ExprKind.AtomicFetchOr
			|| kind == front.aosoa.ExprKind.AtomicFetchXor
			|| kind == front.aosoa.ExprKind.AtomicFence {
			self.parse_atomic_call(e, kind);
			return e;
		}
		if kind == front.aosoa.ExprKind.Stringify || kind == front.aosoa.ExprKind.SrcEmbed {
			let mut abuf front.aosoa.ValList<u32>;
			abuf.init();
			if !self.at(front.token.TokenKind.RParen) {
				let _ = abuf.push(&self.aosoa.arena, self.parse_expr().raw);
			}
			self.expect(front.token.TokenKind.RParen, "')'");
			if abuf.len > 0 {
				self.aosoa.set_expr_args(e, self.aosoa.push_u32_span(abuf.data[0..abuf.len]));
			}
			return e;
		}
		if kind == front.aosoa.ExprKind.DiagWarn || kind == front.aosoa.ExprKind.DiagErr {
			let mut abuf front.aosoa.ValList<u32>;
			abuf.init();
			if !self.at(front.token.TokenKind.RParen) {
				let _ = abuf.push(&self.aosoa.arena, self.parse_expr().raw);
				if self.accept(front.token.TokenKind.Comma)
					&& !self.at(front.token.TokenKind.RParen) {
					let _ = abuf.push(&self.aosoa.arena, self.parse_expr().raw);
				}
			}
			self.expect(front.token.TokenKind.RParen, "')'");
			if abuf.len > 0 {
				self.aosoa.set_expr_args(e, self.aosoa.push_u32_span(abuf.data[0..abuf.len]));
			}
			return e;
		}
		if kind == front.aosoa.ExprKind.Sizeof || kind == front.aosoa.ExprKind.Alignof || kind
			== front.aosoa.ExprKind.Bitsof || kind == front.aosoa.ExprKind.NameOfType
			|| kind == front.aosoa.ExprKind.LenOf || kind == front.aosoa.ExprKind.FnParams
			|| kind == front.aosoa.ExprKind.FnRet {
			if (self.at(front.token.TokenKind.LBracket) && self.starts_type_at(self.idx))
				|| self.at(front.token.TokenKind.KwOpaque)
				|| self.at(front.token.TokenKind.KwFn)
				|| (self.at(front.token.TokenKind.Bang)
					&& self.peek(1).kind == front.token.TokenKind.RParen)
				|| (self.at(front.token.TokenKind.LParen)
					&& self.peek(1).kind == front.token.TokenKind.RParen)
				|| self.starts_generic_type_before_rparen() {
				let op_expr front.aosoa.ExprId = self.aosoa.alloc_expr(
					front.aosoa.ExprKind.TypeValue,
					self.peek(0).loc
				);
				self.aosoa.set_expr_layout_type(op_expr, self.parse_type());
				self.aosoa.set_expr_lhs(e, op_expr);
			} else {
				self.aosoa.set_expr_lhs(e, self.parse_expr());
			}
			self.expect(front.token.TokenKind.RParen, "')'");
			return e;
		}
		if kind == front.aosoa.ExprKind.NameOfTag {
			self.aosoa.set_expr_lhs(e, self.parse_expr());
			self.expect(front.token.TokenKind.RParen, "')'");
			return e;
		}
		if kind == front.aosoa.ExprKind.Offsetof {
			if self.at(front.token.TokenKind.LBracket) && self.starts_type_at(self.idx) {
				let op_expr front.aosoa.ExprId = self.aosoa.alloc_expr(
					front.aosoa.ExprKind.TypeValue,
					self.peek(0).loc
				);
				self.aosoa.set_expr_layout_type(op_expr, self.parse_type());
				self.aosoa.set_expr_lhs(e, op_expr);
			} else {
				self.aosoa.set_expr_lhs(e, self.parse_expr());
			}
			if self.accept(front.token.TokenKind.Comma) && self.accept(front.token.TokenKind.Dot)
				&& self.at(front.token.TokenKind.Ident) {
				self.aosoa.set_expr_offsetof_member(e, self.consume().text);
			}
			self.expect(front.token.TokenKind.RParen, "')'");
			return e;
		}
		if kind == front.aosoa.ExprKind.VaArg {
			let mut abuf [1]u32;
			abuf[0] = self.parse_expr().raw;
			self.aosoa.set_expr_args(e, self.aosoa.push_u32_span(abuf[0..1]));
			self.expect(front.token.TokenKind.Comma, "','");
			self.aosoa.set_expr_va_arg_ty(e, self.parse_type());
			self.expect(front.token.TokenKind.RParen, "')'");
			return e;
		}
		if kind == front.aosoa.ExprKind.VaCopy {
			let mut abuf [2]u32;
			abuf[0] = self.parse_expr().raw;
			self.expect(front.token.TokenKind.Comma, "','");
			abuf[1] = self.parse_expr().raw;
			self.aosoa.set_expr_args(e, self.aosoa.push_u32_span(abuf[0..2]));
			self.expect(front.token.TokenKind.RParen, "')'");
			return e;
		}
		let mut abuf [1]u32;
		abuf[0] = self.parse_expr().raw;
		self.aosoa.set_expr_args(e, self.aosoa.push_u32_span(abuf[0..1]));
		self.expect(front.token.TokenKind.RParen, "')'");
		e
	}

	fn parse_atomic_ordering(self *mut Parser) front.aosoa.AtomicOrdering {
		let tok = self.peek(0);
		if tok.kind != front.token.TokenKind.Ident {
			front.log.report(
				self.diag,
				front.log.Level.Error,
				tok.loc,
				"expected memory ordering (`relaxed`, `acquire`, `release`, `acq_rel`, or `seq_cst`)",
				front.log.DiagCode.ParseExpectedToken
			);
			if !self.at(front.token.TokenKind.RParen) && !self.at(front.token.TokenKind.Comma)
				&& !self.at(front.token.TokenKind.Eof) {
				self.consume();
			}
			return front.aosoa.AtomicOrdering.Invalid;
		}
		self.consume();
		if std.str.eq(tok.text, "relaxed") {
			return front.aosoa.AtomicOrdering.Relaxed;
		} else if std.str.eq(tok.text, "acquire") {
			return front.aosoa.AtomicOrdering.Acquire;
		} else if std.str.eq(tok.text, "release") {
			return front.aosoa.AtomicOrdering.Release;
		} else if std.str.eq(tok.text, "acq_rel") {
			return front.aosoa.AtomicOrdering.AcqRel;
		} else if std.str.eq(tok.text, "seq_cst") {
			return front.aosoa.AtomicOrdering.SeqCst;
		}
		front.log.report(
			self.diag,
			front.log.Level.Error,
			tok.loc,
			"unknown memory ordering; expected `relaxed`, `acquire`, `release`, `acq_rel`, or `seq_cst`",
			front.log.DiagCode.ParseExpectedToken
		);
		front.aosoa.AtomicOrdering.Invalid
	}

	fn parse_atomic_call(
		self *mut Parser,
		e front.aosoa.ExprId,
		kind front.aosoa.ExprKind
	) {
		let mut req_exprs usize = 2;
		let is_cas bool = kind == front.aosoa.ExprKind.AtomicCas
			|| kind == front.aosoa.ExprKind.AtomicCasWeak;
		if kind == front.aosoa.ExprKind.AtomicFence {
			req_exprs = 0;
		} else if kind == front.aosoa.ExprKind.AtomicLoad {
			req_exprs = 1;
		} else if is_cas {
			req_exprs = 3;
		}

		let mut abuf front.aosoa.ValList<u32>;
		abuf.init();
		for let mut i usize = 0; i < req_exprs; i += 1 {
			if i > 0 {
				self.expect(front.token.TokenKind.Comma, "',' between atomic arguments");
			}
			if self.at(front.token.TokenKind.RParen) || self.at(front.token.TokenKind.Eof) {
				front.log.report(
					self.diag,
					front.log.Level.Error,
					self.peek(0).loc,
					"missing argument to `@atomic` built-in",
					front.log.DiagCode.ParseExpectedToken
				);
				break;
			}
			let _ = abuf.push(&self.aosoa.arena, self.parse_expr().raw);
		}
		if abuf.len > 0 {
			self.aosoa.set_expr_args(e, self.aosoa.push_u32_span(abuf.data[0..abuf.len]));
		}

		let mut ord = front.aosoa.AtomicOrdering.SeqCst;
		let mut fail_ord = front.aosoa.AtomicOrdering.Unspecified;
		let has_ord bool = if req_exprs == 0 {
			!self.at(front.token.TokenKind.RParen) && !self.at(front.token.TokenKind.Eof)
		} else {
			self.accept(front.token.TokenKind.Comma)
		};
		if has_ord {
			ord = self.parse_atomic_ordering();
			if is_cas && self.accept(front.token.TokenKind.Comma) {
				fail_ord = self.parse_atomic_ordering();
			}
		}
		self.aosoa.set_expr_atomic_ord(e, ord);
		self.aosoa.set_expr_atomic_fail_ord(e, fail_ord);
		self.expect(front.token.TokenKind.RParen, "')' after `@atomic` built-in");
	}

	/// Executes `parse_postfix` (parse postfix).
	pub fn parse_postfix(self *mut Parser) front.aosoa.ExprId {
		let mut base = self.parse_primary();
		let mut pending_bang = false;
		for {
			let bk = self.aosoa.expr_kind(base);
			if !pending_bang && !self.in_match_pattern
				&& (bk == front.aosoa.ExprKind.Ident || bk == front.aosoa.ExprKind.Member)
				&& self.at(front.token.TokenKind.Bang) {
				if self.peek(1).kind == front.token.TokenKind.LParen
					|| self.generic_call_suffix_at(1) {
					self.consume();
					pending_bang = true;
					continue;
				}
				self.report_expected("'(' or generic arguments after '!' in macro invocation");
				self.consume();
				break;
			}
			if (bk == front.aosoa.ExprKind.Ident || bk == front.aosoa.ExprKind.Member)
				&& self.generic_call_suffix() {
				self.aosoa.set_expr_generic_args(base, self.parse_generic_args());
				if pending_bang && !self.at(front.token.TokenKind.LParen) {
					self.report_expected("'(' after macro generic arguments");
					pending_bang = false;
				}
			} else if !self.in_match_pattern && self.at(front.token.TokenKind.LParen) {
				let mut bmod []u8 = "";
				let mut bmem []u8 = "";
				if is_tok.builtin_member(self.aosoa, base, &bmod, &bmem) {
					if pending_bang {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							self.aosoa.expr_loc(base),
							"builtin cannot be invoked with '!'",
							front.log.DiagCode.InvalidCall
						);
						pending_bang = false;
					}
					base = self.parse_builtin_call(bmod, bmem, self.aosoa.expr_loc(base));
					continue;
				}
				let e front.aosoa.ExprId = self.aosoa.alloc_expr(
					front.aosoa.ExprKind.Call,
					self.peek(0).loc
				);
				self.aosoa.set_expr_lhs(e, base);
				if pending_bang {
					self.aosoa.set_expr_flag(e, front.aosoa.expr_flag.is_call.MACRO, true);
					pending_bang = false;
				}
				if self.parsing_generic_arg {
					self.generic_arg_nesting += 1;
				}
				self.consume();
				let mut abuf front.aosoa.ValList<u32>;
				abuf.init();
				for !self.at(front.token.TokenKind.RParen) && !self.at(front.token.TokenKind.Eof) {
					let _ = abuf.push(&self.aosoa.arena, self.parse_expr().raw);
					if !self.at(front.token.TokenKind.RParen) {
						self.expect(front.token.TokenKind.Comma, "comma or ')'");
					}
				}
				self.expect(front.token.TokenKind.RParen, "')'");
				if abuf.len > 0 {
					self.aosoa.set_expr_args(e, self.aosoa.push_u32_span(abuf.data[0..abuf.len]));
				}
				if self.parsing_generic_arg && self.generic_arg_nesting > 0 {
					self.generic_arg_nesting -= 1;
				}
				base = e;
			} else if self.allow_struct_init && self.at(front.token.TokenKind.LBrace)
				&& (bk == front.aosoa.ExprKind.EnumMember
					|| bk == front.aosoa.ExprKind.Member
					|| bk == front.aosoa.ExprKind.Ident) {
				let mut e front.aosoa.ExprId = front.aosoa.null_id.EXPR;
				if bk == front.aosoa.ExprKind.Ident {
					e = self.aosoa.alloc_expr(
						front.aosoa.ExprKind.StructLit,
						self.peek(0).loc
					);
					self.aosoa.set_expr_lhs(e, base);
				} else {
					e = self.aosoa.alloc_expr(
						front.aosoa.ExprKind.VariantInit,
						self.peek(0).loc
					);
					self.aosoa.set_expr_flag(e, front.aosoa.expr_flag.is_kind.STRUCT_VARIANT, true);
					if bk == front.aosoa.ExprKind.Member {
						self.aosoa.set_expr_lhs(e, self.aosoa.expr_lhs(base));
						self.aosoa.set_expr_member(e, self.aosoa.expr_member(base));
					} else {
						self.aosoa.set_expr_member(e, self.aosoa.expr_member(base));
					}
				}
				self.consume();
				let mut fnbuf front.aosoa.ValList<u32>;
				let mut abuf front.aosoa.ValList<u32>;
				fnbuf.init();
				abuf.init();
				for !self.at(front.token.TokenKind.RBrace) && !self.at(front.token.TokenKind.Eof) {
					if !self.at(front.token.TokenKind.Ident) {
						self.report_expected("field name");
						break;
					}
					let fname []u8 = self.consume().text;
					self.expect(front.token.TokenKind.Assign, "'='");
					let val = self.parse_expr();
					let _ = fnbuf.push(&self.aosoa.arena, self.aosoa.intern_str(fname).raw);
					let _ = abuf.push(&self.aosoa.arena, val.raw);
					if !self.accept(front.token.TokenKind.Comma) {
						break;
					}
				}
				self.expect(front.token.TokenKind.RBrace, "'}'");
				if fnbuf.len > 0 {
					self.aosoa.set_expr_field_names(
						e,
						self.aosoa.push_u32_span(fnbuf.data[0..fnbuf.len])
					);
					self.aosoa.set_expr_args(
						e,
						self.aosoa.push_u32_span(abuf.data[0..abuf.len])
					);
				}
				base = e;
			} else if self.at(front.token.TokenKind.Dot) {
				self.consume();
				if self.at(front.token.TokenKind.IntLit) {
					let idx_tok = self.consume();
					let e front.aosoa.ExprId = self.aosoa.alloc_expr(
						front.aosoa.ExprKind.TupleIndex,
						idx_tok.loc
					);
					self.aosoa.set_expr_lhs(e, base);
					self.aosoa.set_expr_int_val(e, idx_tok.int_val);
					base = e;
					continue;
				}
				let mut src_fn_member = false;
				if self.at(front.token.TokenKind.KwFn) && base.is_valid()
					&& bk == front.aosoa.ExprKind.Ident {
					let p = self.aosoa.expr_path(base);
					if p.len == 1
						&& std.str.eq(
							self.aosoa.str(.{ raw = self.aosoa.span_get(p, 0) }),
							"@src"
						) {
						src_fn_member = true;
					}
				}
				let kw_member bool = self.at(front.token.TokenKind.KwType)
					|| self.at(front.token.TokenKind.KwFn)
					|| self.at(front.token.TokenKind.KwMod);
				if !self.at(front.token.TokenKind.Ident) && !kw_member {
					self.report_expected("member name after '.'");
					break;
				}
				let e front.aosoa.ExprId = self.aosoa.alloc_expr(
					front.aosoa.ExprKind.Member,
					self.peek(0).loc
				);
				self.aosoa.set_expr_lhs(e, base);
				if src_fn_member {
					self.consume();
					self.aosoa.set_expr_member(e, "fn");
				} else {
					self.aosoa.set_expr_member(e, self.consume().text);
				}
				let mut bmod []u8 = "";
				let mut bmem []u8 = "";
				if is_tok.builtin_member(self.aosoa, e, &bmod, &bmem) && std.str.eq(bmod, "@src")
					&& self.at(front.token.TokenKind.LParen) {
					base = self.parse_builtin_call(bmod, bmem, self.aosoa.expr_loc(e));
				} else {
					base = e;
				}
			} else if self.at(front.token.TokenKind.LBracket) {
				let lloc = self.peek(0).loc;
				self.consume();
				if self.accept(front.token.TokenKind.DotDot) {
					let mut end_e front.aosoa.ExprId = front.aosoa.null_id.EXPR;
					if !self.at(front.token.TokenKind.RBracket) {
						end_e = self.parse_expr();
					}
					self.expect(front.token.TokenKind.RBracket, "']'");
					let e front.aosoa.ExprId = self.aosoa.alloc_expr(
						front.aosoa.ExprKind.Slice,
						lloc
					);
					self.aosoa.set_expr_lhs(e, base);
					self.aosoa.set_expr_index_low(e, end_e);
					base = e;
				} else {
					let idx_e = self.parse_expr();
					if self.accept(front.token.TokenKind.DotDot) {
						let mut end_e front.aosoa.ExprId = front.aosoa.null_id.EXPR;
						if !self.at(front.token.TokenKind.RBracket) {
							end_e = self.parse_expr();
						}
						self.expect(front.token.TokenKind.RBracket, "']'");
						let eloc front.log.SourceLoc = if idx_e.is_valid() {
							self.aosoa.expr_loc(idx_e)
						} else {
							lloc
						};
						let e front.aosoa.ExprId = self.aosoa.alloc_expr(
							front.aosoa.ExprKind.Slice,
							eloc
						);
						self.aosoa.set_expr_lhs(e, base);
						self.aosoa.set_expr_rhs(e, idx_e);
						self.aosoa.set_expr_index_low(e, end_e);
						base = e;
					} else {
						let mut low_e front.aosoa.ExprId = front.aosoa.null_id.EXPR;
						if self.accept(front.token.TokenKind.Colon) {
							low_e = self.parse_expr();
						}
						self.expect(front.token.TokenKind.RBracket, "']'");
						let eloc front.log.SourceLoc = if idx_e.is_valid() {
							self.aosoa.expr_loc(idx_e)
						} else {
							lloc
						};
						let e front.aosoa.ExprId = self.aosoa.alloc_expr(
							front.aosoa.ExprKind.Index,
							eloc
						);
						self.aosoa.set_expr_lhs(e, base);
						self.aosoa.set_expr_rhs(e, idx_e);
						self.aosoa.set_expr_flag(
							e,
							front.aosoa.expr_flag.is_kind.BIT_RANGE,
							low_e.is_valid()
						);
						self.aosoa.set_expr_index_low(e, low_e);
						base = e;
					}
				}
			} else if self.at(front.token.TokenKind.KwCast)
				|| self.at(front.token.TokenKind.KwBitcast) {
				let op_loc = self.peek(0).loc;
				let is_bit = self.at(front.token.TokenKind.KwBitcast);
				self.consume();
				let mut ty front.aosoa.TypeRefId = front.aosoa.null_id.TYPEREF;
				if self.at(front.token.TokenKind.Ident) && std.str.eq(self.peek(0).text, "_") {
					self.consume();
				} else {
					ty = self.parse_type();
					if ty.is_null() {
						break;
					}
				}
				let e front.aosoa.ExprId = self.aosoa.alloc_expr(
					front.aosoa.ExprKind.Cast,
					op_loc
				);
				self.aosoa.set_expr_flag(e, front.aosoa.expr_flag.is_kind.BITCAST, is_bit);
				self.aosoa.set_expr_lhs(e, base);
				self.aosoa.set_expr_cast_type(e, ty);
				base = e;
			} else if self.at(front.token.TokenKind.KwMutcast) {
				let op_loc = self.peek(0).loc;
				self.consume();
				let e front.aosoa.ExprId = self.aosoa.alloc_expr(
					front.aosoa.ExprKind.Mutcast,
					op_loc
				);
				self.aosoa.set_expr_lhs(e, base);
				base = e;
			} else {
				break;
			}
		}
		base
	}

	/// Executes `parse_primary` (parse primary).
	pub fn parse_primary(self *mut Parser) front.aosoa.ExprId {
		let t = self.peek(0);
		if t.kind == front.token.TokenKind.IntLit {
			self.consume();
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.IntLit, t.loc);
			self.aosoa.set_expr_int_val(e, t.int_val);
			return e;
		}
		if t.kind == front.token.TokenKind.FloatLit {
			self.consume();
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.FloatLit, t.loc);
			self.aosoa.set_expr_flt_val(e, t.flt_val);
			self.aosoa.set_expr_str_val(e, t.text);
			if t.text.len > 0 && t.text[t.text.len - 1] == ('~' cast u8) {
				self.aosoa.set_expr_flag(e, front.aosoa.expr_flag.FLT_LOSSY_OK, true);
			}
			if self.accept(front.token.TokenKind.Tilde) {
				if self.aosoa.expr_flag(e, front.aosoa.expr_flag.FLT_LOSSY_OK) {
					front.log.report(
					self.diag,
						front.log.Level.Error,
						t.loc,
						"duplicate `~` suffix on floating-point literal",
						front.log.DiagCode.LexInvalidNumber
					);
				}
				self.aosoa.set_expr_flag(e, front.aosoa.expr_flag.FLT_LOSSY_OK, true);
				if self.at(front.token.TokenKind.Tilde) {
					let t2 = self.consume();
					front.log.report(
					self.diag,
						front.log.Level.Error,
						t2.loc,
						"duplicate `~` suffix on floating-point literal",
						front.log.DiagCode.LexInvalidNumber
					);
				}
			}
			return e;
		}
		if t.kind == front.token.TokenKind.StringLit {
			self.consume();
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.StringLit, t.loc);
			self.aosoa.set_expr_str_val(e, t.text);
			self.aosoa.set_expr_flag(e, front.aosoa.expr_flag.is_kind.CSTRING, t.is_cstring);
			return e;
		}
		if t.kind == front.token.TokenKind.CharLit {
			self.consume();
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.CharLit, t.loc);
			self.aosoa.set_expr_char_val(e, t.char_val);
			return e;
		}
		if t.kind == front.token.TokenKind.KwTrue || t.kind == front.token.TokenKind.KwFalse {
			self.consume();
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.BoolLit, t.loc);
			self.aosoa.set_expr_bool_val(e, t.kind == front.token.TokenKind.KwTrue);
			return e;
		}
		if t.kind == front.token.TokenKind.KwNull {
			self.consume();
			return self.aosoa.alloc_expr(front.aosoa.ExprKind.NullLit, t.loc);
		}
		if t.kind == front.token.TokenKind.FlagRef {
			self.consume();
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.FlagRef, t.loc);
			self.aosoa.set_expr_member(e, t.text);
			for let mut i usize = 0; i < self.aosoa.flags.len; i += 1 {
				if std.str.eq(self.aosoa.flags.data[i], t.text) {
					self.aosoa.set_expr_flag(e, front.aosoa.expr_flag.DEFINED, true);
					break;
				}
			}
			return e;
		}
		if t.kind == front.token.TokenKind.BuiltinModuleRef {
			self.consume();
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.Ident, t.loc);
			let mut seg []u8 = "";
			if std.str.eq(t.text, "of") {
				seg = "@of";
			} else if std.str.eq(t.text, "va") {
				seg = "@va";
			} else if std.str.eq(t.text, "src") {
				seg = "@src";
			} else if std.str.eq(t.text, "syn") {
				seg = "@syn";
			} else if std.str.eq(t.text, "diag") {
				seg = "@diag";
			} else if std.str.eq(t.text, "rt") {
				seg = "@rt";
			} else if std.str.eq(t.text, "atomic") {
				seg = "@atomic";
			}
			if seg.len > 0 {
				let mut pbuf [1]u32;
				pbuf[0] = self.aosoa.intern_str(seg).raw;
				self.aosoa.set_expr_path(e, self.aosoa.push_u32_span(pbuf[0..1]));
			}
			return e;
		}
		if t.kind == front.token.TokenKind.DotDotDot {
			self.consume();
			return self.aosoa.alloc_expr(front.aosoa.ExprKind.VariadicSplice, t.loc);
		}
		if t.kind == front.token.TokenKind.Ident || t.kind == front.token.TokenKind.KwSelf {
			self.consume();
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.Ident, t.loc);
			let mut pbuf [1]u32;
			pbuf[0] = self.aosoa.intern_str(t.text).raw;
			self.aosoa.set_expr_path(e, self.aosoa.push_u32_span(pbuf[0..1]));
			return e;
		}
		if t.kind == front.token.TokenKind.Dot {
			self.consume();
			if self.at(front.token.TokenKind.LBrace) {
				self.consume();
				let e front.aosoa.ExprId = self.aosoa.alloc_expr(
					front.aosoa.ExprKind.StructLit,
					t.loc
				);
				let mut fnbuf front.aosoa.ValList<u32>;
				let mut abuf front.aosoa.ValList<u32>;
				fnbuf.init();
				abuf.init();
				for !self.at(front.token.TokenKind.RBrace) && !self.at(front.token.TokenKind.Eof) {
					if !self.at(front.token.TokenKind.Ident) {
						self.report_expected("field name");
						break;
					}
					let fname []u8 = self.consume().text;
					self.expect(front.token.TokenKind.Assign, "'='");
					let val = self.parse_expr();
					let _ = fnbuf.push(&self.aosoa.arena, self.aosoa.intern_str(fname).raw);
					let _ = abuf.push(&self.aosoa.arena, val.raw);
					if !self.accept(front.token.TokenKind.Comma) {
						break;
					}
				}
				self.expect(front.token.TokenKind.RBrace, "'}'");
				if fnbuf.len > 0 {
					self.aosoa.set_expr_field_names(
						e,
						self.aosoa.push_u32_span(fnbuf.data[0..fnbuf.len])
					);
					self.aosoa.set_expr_args(
						e,
						self.aosoa.push_u32_span(abuf.data[0..abuf.len])
					);
				}
				return e;
			}
			if !self.at(front.token.TokenKind.Ident) {
				self.report_expected("enum member name after '.'");
				return self.aosoa.alloc_expr(front.aosoa.ExprKind.EnumMember, t.loc);
			}
			let mem_tok = self.consume();
			let e front.aosoa.ExprId = self.aosoa.alloc_expr(
				front.aosoa.ExprKind.EnumMember,
				mem_tok.loc
			);
			self.aosoa.set_expr_member(e, mem_tok.text);
			return e;
		}
		if t.kind == front.token.TokenKind.LParen {
			self.consume();
			if self.accept(front.token.TokenKind.RParen) {
				return self.aosoa.alloc_expr(front.aosoa.ExprKind.TupleLit, t.loc);
			}
			let first = self.parse_expr();
			if !self.accept(front.token.TokenKind.Comma) {
				self.expect(front.token.TokenKind.RParen, "')'");
				if first.is_valid() {
					self.aosoa.set_expr_flag(first, front.aosoa.expr_flag.PARENTHESIZED, true);
				}
				return first;
			}
			let e front.aosoa.ExprId = self.aosoa.alloc_expr(
				front.aosoa.ExprKind.TupleLit,
				t.loc
			);
			let mut abuf front.aosoa.ValList<u32>;
			abuf.init();
			let _ = abuf.push(&self.aosoa.arena, first.raw);
			for !self.at(front.token.TokenKind.RParen) && !self.at(front.token.TokenKind.Eof) {
				let _ = abuf.push(&self.aosoa.arena, self.parse_expr().raw);
				if !self.at(front.token.TokenKind.RParen) {
					self.expect(front.token.TokenKind.Comma, "',' or ')' in tuple literal");
				}
			}
			self.expect(front.token.TokenKind.RParen, "')'");
			self.aosoa.set_expr_args(e, self.aosoa.push_u32_span(abuf.data[0..abuf.len]));
			return e;
		}
		if t.kind == front.token.TokenKind.LBracket {
			self.consume();
			let e front.aosoa.ExprId = self.aosoa.alloc_expr(
				front.aosoa.ExprKind.ArrayLit,
				t.loc
			);
			let mut abuf front.aosoa.ValList<u32>;
			abuf.init();
			for !self.at(front.token.TokenKind.RBracket) && !self.at(front.token.TokenKind.Eof) {
				let _ = abuf.push(&self.aosoa.arena, self.parse_expr().raw);
				if !self.at(front.token.TokenKind.RBracket) {
					self.expect(front.token.TokenKind.Comma, "',' or ']' in array literal");
				}
			}
			self.expect(front.token.TokenKind.RBracket, "']'");
			if abuf.len > 0 {
				self.aosoa.set_expr_args(e, self.aosoa.push_u32_span(abuf.data[0..abuf.len]));
			}
			return e;
		}
		if t.kind == .KwConst && (self.peek(1).kind == .KwIf || self.peek(1).kind == .LBrace) {
			let kind front.aosoa.ExprKind = if self.peek(1).kind == .KwIf { .If } else { .Block };
			let block = self.parse_stmt_fn(self);
			let e = self.aosoa.alloc_expr(kind, t.loc);
			self.aosoa.set_expr_block(e, block);
			return e;
		}
		if t.kind == front.token.TokenKind.LBrace {
			let blk = self.parse_block_fn(self);
			let e = self.aosoa.alloc_expr(front.aosoa.ExprKind.Block, t.loc);
			self.aosoa.set_expr_block(e, blk);
			return e;
		}

		if t.kind == front.token.TokenKind.KwIf || t.kind == front.token.TokenKind.KwFor || t.kind
			== front.token.TokenKind.KwMatch {
			let s = self.parse_stmt_fn(self);
			let mut ekind = front.aosoa.ExprKind.Block;
			if t.kind == front.token.TokenKind.KwIf {
				ekind = front.aosoa.ExprKind.If;
			} else if t.kind == front.token.TokenKind.KwMatch {
				ekind = front.aosoa.ExprKind.Match;
			}
			let e = self.aosoa.alloc_expr(ekind, t.loc);
			self.aosoa.set_expr_block(e, s);
			return e;
		}
		front.log.report(
					self.diag,
			front.log.Level.Error,
			t.loc,
			"expected expression",
			front.log.DiagCode.ParseExpectedToken
		);
		if t.kind != front.token.TokenKind.Eof {
			self.consume();
		}
		self.aosoa.alloc_expr(front.aosoa.ExprKind.IntLit, t.loc)
	}
}
