mod front.parser;
import "./expressions.sl";
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "std/str.sl";

/// Statement and block parsers.
pub mod parse_stmt {
	/// Executes `block_cb` (parse block cb).
	pub fn block_cb(p *mut Parser) front.aosoa.StmtId {
		block(p)
	}

	/// Executes `block` (parse block).
	pub fn block(p *mut Parser) front.aosoa.StmtId {
		let loc = p.peek(0).loc;
		let s = p.aosoa.alloc_stmt(front.aosoa.StmtKind.Block, loc);
		p.aosoa.set_stmt_flag(s, front.aosoa.stmt_flag.EXPAND, p.expand_body);
		p.expect(front.token.TokenKind.LBrace, "'{'");
		let prev_struct_init = p.allow_struct_init;
		p.allow_struct_init = true;
		let mut body_buf front.aosoa.ValList<u32>;
		body_buf.init();
		for !p.at(front.token.TokenKind.RBrace) && !p.at(front.token.TokenKind.Eof) {
			let st = stmt(p, true);
			if st.is_valid() {
				if p.aosoa.stmt_kind(st) == front.aosoa.StmtKind.ExprStmt
					&& p.aosoa.stmt_tail_expr(st).is_valid() {
					p.aosoa.set_stmt_tail_expr(s, p.aosoa.stmt_tail_expr(st));
					break;
				}
				let _ = body_buf.push(&p.aosoa.arena, st.raw);
			} else if !p.at(front.token.TokenKind.RBrace) && !p.at(front.token.TokenKind.Eof) {
				p.consume();
			}
		}
		p.allow_struct_init = prev_struct_init;
		p.expect(front.token.TokenKind.RBrace, "'}'");
		if body_buf.len > 0 {
			p.aosoa.set_stmt_body(s, p.aosoa.push_u32_span(body_buf.data[0..body_buf.len]));
		}
		s
	}

	/// Executes `stmt` (parse stmt).
	pub fn stmt(p *mut Parser, expect_semicolon bool) front.aosoa.StmtId {
		let (attrs, attr_loc) = p.parse_attributes();
		let k = p.peek(0).kind;
		let next = p.peek(1).kind;
		if attrs.len > 0 && k != .KwLet && (k != .KwConst || next != .KwLet) {
			let a0 front.aosoa.AttrId = .{ raw = p.aosoa.span_get(attrs, 0) };
			front.log.report(
					p.diag,
				front.log.Level.Error,
				p.aosoa.attr_loc(a0),
				"attribute is not valid on this statement",
				front.log.DiagCode.InvalidAttribute
			);
		}
		if k == .KwConst {
			if next == .KwIf || next == .KwFor || next == .LBrace {
				if expect_semicolon && next != .KwFor {
					return kind.const_value_or(p);
				}
				p.consume();
				let previous = p.expand_body;
				p.expand_body = true;
				let s front.aosoa.StmtId = if next == .KwIf {
					kind.conditional(p)
				} else if next == .KwFor {
					kind.loop_for(p)
				} else {
					block(p)
				};
				p.expand_body = previous;
				return s;
			}
		}
		if k == front.token.TokenKind.LBrace {
			return block(p);
		}
		if k == front.token.TokenKind.KwIf {
			return kind.conditional(p);
		}
		if k == front.token.TokenKind.KwFor {
			return kind.loop_for(p);
		}
		if k == front.token.TokenKind.KwMatch {
			return kind.match_arm(p);
		}
		if k == front.token.TokenKind.KwLet {
			return var_or_const(p, false, attrs, attr_loc, expect_semicolon);
		}
		if k == front.token.TokenKind.KwConst {
			return var_or_const(p, true, attrs, attr_loc, expect_semicolon);
		}
		if k == front.token.TokenKind.KwReturn {
			return return_or_yield(p, front.aosoa.StmtKind.Return, expect_semicolon);
		}
		if k == front.token.TokenKind.KwYield {
			return return_or_yield(p, front.aosoa.StmtKind.Yield, expect_semicolon);
		}
		if k == front.token.TokenKind.KwDefer {
			return kind.defer_cleanup(p, expect_semicolon);
		}
		if k == front.token.TokenKind.KwAsm {
			return kind.inline_asm(p, expect_semicolon);
		}
		if k == front.token.TokenKind.KwUnreachable {
			let loc = p.peek(0).loc;
			p.consume();
			if expect_semicolon {
				p.expect(front.token.TokenKind.Semicolon, "';'");
			}
			return p.aosoa.alloc_stmt(front.aosoa.StmtKind.Unreachable, loc);
		}
		if k == front.token.TokenKind.KwBreak {
			let loc = p.peek(0).loc;
			p.consume();
			if expect_semicolon {
				p.expect(front.token.TokenKind.Semicolon, "';'");
			}
			return p.aosoa.alloc_stmt(front.aosoa.StmtKind.Break, loc);
		}
		if k == front.token.TokenKind.KwContinue {
			let loc = p.peek(0).loc;
			p.consume();
			if expect_semicolon {
				p.expect(front.token.TokenKind.Semicolon, "';'");
			}
			return p.aosoa.alloc_stmt(front.aosoa.StmtKind.Continue, loc);
		}
		if k == front.token.TokenKind.Ident {
			let t0 = p.peek(0);
			let k1 = p.peek(1).kind;
			let is_decl_like bool = k1 == front.token.TokenKind.Ident || k1
				== front.token.TokenKind.KwMut;
			let is_ret_like bool = k1 == front.token.TokenKind.IntLit || k1
				== front.token.TokenKind.FloatLit
				|| k1 == front.token.TokenKind.StringLit || k1 == front.token.TokenKind.KwTrue || k1
				== front.token.TokenKind.KwFalse
				|| k1 == front.token.TokenKind.LParen || k1 == front.token.TokenKind.Semicolon;
			if is_decl_like && front.log.levenshtein(t0.text, "let") <= 2 {
				let mut mb [128]u8;
				let mut mp usize = 0;
				let pfx []u8 = "unknown keyword `";
				for let mut i usize = 0; i < pfx.len && mp < 120; i += 1 {
					mb[mp] = pfx[i];
					mp += 1;
				}
				for let mut i usize = 0; i < t0.text.len && mp < 120; i += 1 {
					mb[mp] = t0.text[i];
					mp += 1;
				}
				mb[mp] = '`' cast u8;
				mp += 1;
				front.log.report.help(
					p.diag,
					front.log.Level.Error,
					front.log.SourceSpan.from_loc(t0.loc),
					mb[0..mp],
					front.log.DiagCode.ParseExpectedToken,
					"did you mean `let`?",
					"replace with `let`",
					"let",
					front.log.SourceSpan.from_loc(t0.loc)
				);
				return var_or_const(p, false, attrs, attr_loc, expect_semicolon);
			}
			if (is_ret_like || is_decl_like) && front.log.levenshtein(t0.text, "return") <= 2 {
				let mut mb [128]u8;
				let mut mp usize = 0;
				let pfx []u8 = "unknown keyword `";
				for let mut i usize = 0; i < pfx.len && mp < 120; i += 1 {
					mb[mp] = pfx[i];
					mp += 1;
				}
				for let mut i usize = 0; i < t0.text.len && mp < 120; i += 1 {
					mb[mp] = t0.text[i];
					mp += 1;
				}
				mb[mp] = '`' cast u8;
				mp += 1;
				front.log.report.help(
					p.diag,
					front.log.Level.Error,
					front.log.SourceSpan.from_loc(t0.loc),
					mb[0..mp],
					front.log.DiagCode.ParseExpectedToken,
					"did you mean `return`?",
					"replace with `return`",
					"return",
					front.log.SourceSpan.from_loc(t0.loc)
				);
				return return_or_yield(p, front.aosoa.StmtKind.Return, expect_semicolon);
			}
		}
		expr_stmt_or_decl(p, expect_semicolon)
	}

	/// Helper `var_or_const`.
	pub fn var_or_const(
		p *mut Parser,
		is_const bool,
		attrs front.aosoa.SpanU32,
		attr_loc front.log.SourceLoc,
		expect_semicolon bool
	) front.aosoa.StmtId {
		let loc = p.peek(0).loc;
		p.consume();
		if is_const {
			p.expect(.KwLet, "'let' after `const`");
		}
		let s front.aosoa.StmtId = p.aosoa.alloc_stmt(
			if is_const { front.aosoa.StmtKind.ConstDecl } else { front.aosoa.StmtKind.VarDecl },
			loc
		);

		let mut is_static = false;
		let mut is_thread_local = false;
		let mut lead_mut = false;
		if !is_const {
			for p.at(front.token.TokenKind.KwStatic) || p.at(front.token.TokenKind.KwThreadLocal)
				|| p.at(front.token.TokenKind.KwMut) {
				if p.accept(front.token.TokenKind.KwStatic) {
					is_static = true;
				} else if p.accept(front.token.TokenKind.KwMut) {
					lead_mut = true;
				} else {
					p.consume();
					is_thread_local = true;
				}
			}
		}

		let mut vbuf front.aosoa.ValList<u32>;
		vbuf.init();
		if p.at(front.token.TokenKind.LParen) {
			let vloc = p.peek(0).loc;
			let pat = pattern.tuple(p, is_const, lead_mut);
			let mut ty front.aosoa.TypeRefId = front.aosoa.null_id.TYPEREF;
			if !p.at(front.token.TokenKind.Assign) && !p.at(front.token.TokenKind.Semicolon) {
				ty = p.parse_type();
			}
			p.expect(front.token.TokenKind.Assign, "'=' after tuple destructuring pattern");
			let init = p.parse_expr();
			let vid = p.aosoa.alloc_var_decl("", vloc);
			p.aosoa.set_var_ty(vid, ty);
			p.aosoa.set_var_init(vid, init);
			p.aosoa.set_var_pattern(vid, pat);
			p.aosoa.set_var_flag(vid, front.aosoa.attr_flag.var.CONST, is_const);
			p.aosoa.set_var_flag(vid, front.aosoa.attr_flag.var.MUTABLE, lead_mut);
			p.aosoa.set_var_flag(vid, front.aosoa.attr_flag.var.STATIC, is_static);
			p.aosoa.set_var_flag(vid, front.aosoa.attr_flag.var.THREAD_LOCAL, is_thread_local);
			p.aosoa.set_var_attrs(vid, attrs, attr_loc);
			let _ = vbuf.push(&p.aosoa.arena, vid.raw);
		} else {
			for {
			let vloc = p.peek(0).loc;
			let mut is_mut = lead_mut;
			if !is_const && p.accept(front.token.TokenKind.KwMut) {
				is_mut = true;
			}
			let mut vname []u8 = "";
			if p.at(front.token.TokenKind.Ident) {
				vname = p.consume().text;
			} else {
				p.report_expected("variable name");
				break;
			}
			let mut ty front.aosoa.TypeRefId = front.aosoa.null_id.TYPEREF;
			if !p.at(front.token.TokenKind.Assign) && !p.at(front.token.TokenKind.Semicolon) {
				ty = p.parse_type();
			}
			let mut init front.aosoa.ExprId = front.aosoa.null_id.EXPR;
			if is_const {
				p.expect(front.token.TokenKind.Assign, "'='");
				init = p.parse_expr();
			} else if p.accept(front.token.TokenKind.Assign) {
				init = p.parse_expr();
			}
			let vid = p.aosoa.alloc_var_decl(vname, vloc);
			p.aosoa.set_var_ty(vid, ty);
			p.aosoa.set_var_init(vid, init);
			p.aosoa.set_var_flag(vid, front.aosoa.attr_flag.var.CONST, is_const);
			p.aosoa.set_var_flag(vid, front.aosoa.attr_flag.var.MUTABLE, is_mut);
			p.aosoa.set_var_flag(vid, front.aosoa.attr_flag.var.STATIC, is_static);
			p.aosoa.set_var_flag(vid, front.aosoa.attr_flag.var.THREAD_LOCAL, is_thread_local);
			p.aosoa.set_var_attrs(vid, attrs, attr_loc);
			let _ = vbuf.push(&p.aosoa.arena, vid.raw);
			if !p.accept(front.token.TokenKind.Comma) {
				break;
			}
		}
		}
		if vbuf.len > 0 {
			p.aosoa.set_stmt_vars(s, p.aosoa.push_u32_span(vbuf.data[0..vbuf.len]));
		}
		if expect_semicolon {
			p.expect(front.token.TokenKind.Semicolon, "';'");
		}
		s
	}

	/// Helper `return_or_yield`.
	pub fn return_or_yield(
		p *mut Parser,
		kind front.aosoa.StmtKind,
		expect_semicolon bool
	) front.aosoa.StmtId {
		let loc = p.peek(0).loc;
		p.consume();
		let s = p.aosoa.alloc_stmt(kind, loc);
		if !p.at(front.token.TokenKind.Semicolon) && !p.at(front.token.TokenKind.RBrace)
			&& !p.at(front.token.TokenKind.Comma) {
			p.aosoa.set_stmt_ret_val(s, p.parse_expr());
		}
		if expect_semicolon {
			p.expect(front.token.TokenKind.Semicolon, "';'");
		}
		s
	}

	/// Statement kind parsers.
	pub mod kind {
		/// Parses a `const` expression statement (`const if ...` or `const { ... }`) without
		/// consuming a trailing semicolon (delegates to `expr_stmt_or_decl`).
		pub fn const_value_or(p *mut Parser) front.aosoa.StmtId {
			let loc = p.peek(0).loc;
			p.consume();
			let next = p.peek(0).kind;
			let previous = p.expand_body;
			p.expand_body = true;
			let s = if next == front.token.TokenKind.KwIf {
				conditional(p)
			} else {
				parse_stmt.block(p)
			};
			p.expand_body = previous;
			if p.at(front.token.TokenKind.RBrace) {
				let is_tail = if p.aosoa.stmt_kind(s) == front.aosoa.StmtKind.Block {
					p.aosoa.stmt_tail_expr(s).is_valid()
				} else if p.aosoa.stmt_kind(s) == front.aosoa.StmtKind.If {
					let tb = p.aosoa.stmt_then_block(s);
					tb.is_valid() && p.aosoa.stmt_tail_expr(tb).is_valid()
				} else {
					false
				};
				if is_tail {
					let ek = if p.aosoa.stmt_kind(s) == front.aosoa.StmtKind.If {
						front.aosoa.ExprKind.If
					} else {
						front.aosoa.ExprKind.Block
					};
					let e = p.aosoa.alloc_expr(ek, loc);
					p.aosoa.set_expr_block(e, s);
					let es = p.aosoa.alloc_stmt(front.aosoa.StmtKind.ExprStmt, loc);
					p.aosoa.set_stmt_tail_expr(es, e);
					return es;
				}
			}
			s
		}

		/// Parses an `if` / `else if` / `else` statement.
		pub fn conditional(p *mut Parser) front.aosoa.StmtId {
			let loc = p.peek(0).loc;
			let expands = p.expand_body;
			p.expand_body = false;
			p.consume();
			let prev_si = p.allow_struct_init;
			p.allow_struct_init = false;
			let cond = p.parse_expr();
			p.allow_struct_init = prev_si;
			let then_b = parse_stmt.block(p);
			let mut else_b = front.aosoa.null_id.STMT;
			if p.accept(front.token.TokenKind.KwElse) {
				if p.at(front.token.TokenKind.KwIf) {
					p.expand_body = expands;
					else_b = conditional(p);
				} else {
					else_b = parse_stmt.block(p);
				}
			}
			let s = p.aosoa.alloc_stmt(front.aosoa.StmtKind.If, loc);
			p.aosoa.set_stmt_flag(s, front.aosoa.stmt_flag.EXPAND, expands);
			p.aosoa.set_stmt_cond(s, cond);
			p.aosoa.set_stmt_then_block(s, then_b);
			p.aosoa.set_stmt_else_block(s, else_b);
			s
		}

		/// Parses a `for` loop statement.
		pub fn loop_for(p *mut Parser) front.aosoa.StmtId {
			let loc = p.peek(0).loc;
			let expands = p.expand_body;
			p.expand_body = false;
			p.consume();
			let mut inits = front.aosoa.ValList<u32>.empty();
			let mut steps = front.aosoa.ValList<u32>.empty();
			let mut cond = front.aosoa.null_id.EXPR;

			let (init_attrs, init_attr_loc) = p.parse_attributes();
			if p.at(front.token.TokenKind.KwLet) || p.at(front.token.TokenKind.KwConst) {
				for {
					let is_c = p.at(front.token.TokenKind.KwConst);
					let st = parse_stmt.var_or_const(p, is_c, init_attrs, init_attr_loc, false);
					let _ = inits.push(&p.aosoa.arena, st.raw);
					if !p.accept(front.token.TokenKind.Semicolon) {
						break;
					}
					if !p.at(front.token.TokenKind.KwLet) && !p.at(front.token.TokenKind.KwConst) {
						let prev_si = p.allow_struct_init;
						p.allow_struct_init = false;
						if !p.at(front.token.TokenKind.Semicolon) && !p.at(front.token.TokenKind.LBrace) {
							cond = p.parse_expr();
						}
						p.allow_struct_init = prev_si;
						if p.accept(front.token.TokenKind.Semicolon) {
							let prev_si2 = p.allow_struct_init;
							p.allow_struct_init = false;
							for !p.at(front.token.TokenKind.LBrace) && !p.at(front.token.TokenKind.Eof) {
								let st_expr = p.parse_expr();
								let _ = steps.push(&p.aosoa.arena, st_expr.raw);
								if !p.accept(front.token.TokenKind.Semicolon) {
									break;
								}
							}
							p.allow_struct_init = prev_si2;
						}
						break;
					}
				}
			} else {
				if init_attrs.len > 0 {
					let a0 front.aosoa.AttrId = .{ raw = p.aosoa.span_get(init_attrs, 0) };
					front.log.report(
						p.diag,
						front.log.Level.Error,
						p.aosoa.attr_loc(a0),
						"attributes are only valid on a for-loop binding",
						front.log.DiagCode.InvalidAttribute
					);
				}
				let had_cond = !p.at(front.token.TokenKind.LBrace)
					&& !p.at(front.token.TokenKind.Semicolon);
				if had_cond {
					let prev_si = p.allow_struct_init;
					p.allow_struct_init = false;
					cond = p.parse_expr();
					p.allow_struct_init = prev_si;
				}
				if !p.at(front.token.TokenKind.LBrace) {
					p.expect(front.token.TokenKind.Semicolon, "';'");
					let mut parse_steps = true;
					if !had_cond {
						if !p.at(front.token.TokenKind.LBrace)
							&& !p.at(front.token.TokenKind.Semicolon) {
							let prev_si = p.allow_struct_init;
							p.allow_struct_init = false;
							cond = p.parse_expr();
							p.allow_struct_init = prev_si;
							if !p.at(front.token.TokenKind.LBrace) {
								p.expect(front.token.TokenKind.Semicolon, "';'");
							} else {
								parse_steps = false;
							}
						} else if p.at(front.token.TokenKind.Semicolon) {
							p.consume();
						} else {
							parse_steps = false;
						}
					}
					if parse_steps {
						let prev_si2 = p.allow_struct_init;
						p.allow_struct_init = false;
						for !p.at(front.token.TokenKind.LBrace)
							&& !p.at(front.token.TokenKind.Eof) {
							let st_expr = p.parse_expr();
							let _ = steps.push(&p.aosoa.arena, st_expr.raw);
							if !p.accept(front.token.TokenKind.Semicolon) {
								break;
							}
						}
						p.allow_struct_init = prev_si2;
					}
				}
			}
			let body = parse_stmt.block(p);
			let s = p.aosoa.alloc_stmt(front.aosoa.StmtKind.For, loc);
			p.aosoa.set_stmt_flag(s, front.aosoa.stmt_flag.EXPAND, expands);
			p.aosoa.set_stmt_for_inits(s, p.aosoa.push_u32_span(inits.data[0..inits.len]));
			p.aosoa.set_stmt_for_cond(s, cond);
			p.aosoa.set_stmt_for_steps(s, p.aosoa.push_u32_span(steps.data[0..steps.len]));
			p.aosoa.set_stmt_loop_body(s, body);
			inits.free_array();
			steps.free_array();
			s
		}

		/// Parses a `match` statement.
		pub fn match_arm(p *mut Parser) front.aosoa.StmtId {
			let loc = p.peek(0).loc;
			p.consume();
			let prev_si = p.allow_struct_init;
			p.allow_struct_init = false;
			let scrutinee = p.parse_expr();
			p.allow_struct_init = prev_si;
			p.expect(front.token.TokenKind.LBrace, "'{' after match expression");
			let mut arms = front.aosoa.ValList<u32>.empty();
			for !p.at(front.token.TokenKind.RBrace) && !p.at(front.token.TokenKind.Eof) {
				let aloc = p.peek(0).loc;
				let mut pats = front.aosoa.ValList<u32>.empty();
				let _ = pats.push(&p.aosoa.arena, pattern.arm(p).raw);
				for p.at_binop(front.token.Op.BitOr) {
					p.consume();
					let _ = pats.push(&p.aosoa.arena, pattern.arm(p).raw);
				}
				p.expect(front.token.TokenKind.FatArrow, "'=>' after match pattern");
				let body = if p.at(front.token.TokenKind.LBrace) {
					let b = parse_stmt.block(p);
					let _ = p.accept(front.token.TokenKind.Comma);
					b
				} else {
					let bloc = p.peek(0).loc;
					let b = p.aosoa.alloc_stmt(front.aosoa.StmtKind.Block, bloc);
					let st = parse_stmt.stmt(p, false);
					if st.is_valid() {
						if p.aosoa.stmt_kind(st) == front.aosoa.StmtKind.ExprStmt {
							let te = if p.aosoa.stmt_tail_expr(st).is_valid() {
								p.aosoa.stmt_tail_expr(st)
							} else {
								p.aosoa.stmt_expr(st)
							};
							if te.is_valid() {
								p.aosoa.set_stmt_tail_expr(b, te);
							}
						} else {
							let arr [1]u32 = [st.raw];
							p.aosoa.set_stmt_body(b, p.aosoa.push_u32_span(arr[..]));
						}
					}
					if !p.at(front.token.TokenKind.RBrace) {
						p.expect(front.token.TokenKind.Comma, "','");
					} else {
						let _ = p.accept(front.token.TokenKind.Comma);
					}
					b
				};
				let arm = p.aosoa.alloc_match_arm(
					p.aosoa.push_u32_span(pats.data[0..pats.len]),
					body,
					aloc
				);
				pats.free_array();
				let _ = arms.push(&p.aosoa.arena, arm.raw);
			}
			p.expect(front.token.TokenKind.RBrace, "'}'");
			let s = p.aosoa.alloc_stmt(front.aosoa.StmtKind.Match, loc);
			p.aosoa.set_stmt_scrutinee(s, scrutinee);
			p.aosoa.set_stmt_arms(s, p.aosoa.push_u32_span(arms.data[0..arms.len]));
			arms.free_array();
			s
		}

		/// Parses a `defer` statement.
		pub fn defer_cleanup(p *mut Parser, expect_semicolon bool) front.aosoa.StmtId {
			let loc = p.peek(0).loc;
			p.consume();
			let s = p.aosoa.alloc_stmt(front.aosoa.StmtKind.Defer, loc);
			if p.at(front.token.TokenKind.Semicolon)
				|| p.at(front.token.TokenKind.RBrace)
				|| p.at(front.token.TokenKind.Eof) {
				front.log.report(
					p.diag,
					front.log.Level.Error,
					p.peek(0).loc,
					"defer requires a statement",
					front.log.DiagCode.ParseExpectedToken
				);
				if p.at(front.token.TokenKind.Semicolon) {
					p.consume();
				}
				return s;
			}
			p.aosoa.set_stmt_defer_body(s, parse_stmt.stmt(p, expect_semicolon));
			s
		}

		fn asm_operand_list(p *mut Parser, allow_clobber bool) front.aosoa.SpanU32 {
			let mut ops = front.aosoa.ValList<u32>.empty();
			for {
				if !p.at(front.token.TokenKind.StringLit) {
					front.log.report(
						p.diag,
						front.log.Level.Error,
						p.peek(0).loc,
						"expected constraint string in asm operand list",
						front.log.DiagCode.ParseExpectedToken
					);
					break;
				}
				let oloc = p.peek(0).loc;
				let c []u8 = p.consume().text;
				if p.accept(front.token.TokenKind.LParen) {
					let expr = p.parse_expr();
					p.expect(front.token.TokenKind.RParen, "')'");
					let op = p.aosoa.alloc_asm_operand(c, expr, false);
					let _ = ops.push(&p.aosoa.arena, op.raw);
				} else if allow_clobber {
					let op = p.aosoa.alloc_asm_operand(
						c,
						front.aosoa.null_id.EXPR,
						true
					);
					let _ = ops.push(&p.aosoa.arena, op.raw);
				} else {
					front.log.report(
						p.diag,
						front.log.Level.Error,
						oloc,
						"bare clobber string not allowed in output/input list",
						front.log.DiagCode.ParseExpectedToken
					);
				}
				if !p.accept(front.token.TokenKind.Comma) {
					break;
				}
			}
			let sp = p.aosoa.push_u32_span(ops.data[0..ops.len]);
			ops.free_array();
			sp
		}

		/// Parses an `asm` block statement.
		pub fn inline_asm(p *mut Parser, expect_semicolon bool) front.aosoa.StmtId {
			let loc = p.peek(0).loc;
			p.consume();
			let s = p.aosoa.alloc_stmt(front.aosoa.StmtKind.Asm, loc);
			if p.accept(front.token.TokenKind.KwVolatile) {
				p.aosoa.set_stmt_flag(s, front.aosoa.stmt_flag.ASM_VOLATILE, true);
			}
			if p.accept(front.token.TokenKind.LParen) {
				if !p.at(front.token.TokenKind.StringLit) {
					front.log.report(
						p.diag,
						front.log.Level.Error,
						p.peek(0).loc,
						"expected asm code string",
						front.log.DiagCode.ParseExpectedToken
					);
					return s;
				}
				p.aosoa.set_stmt_asm_code(s, p.consume().text);
				p.expect(front.token.TokenKind.RParen, "')'");
				if expect_semicolon {
					p.expect(front.token.TokenKind.Semicolon, "';'");
				}
				return s;
			}
			p.expect(front.token.TokenKind.LBrace, "'{'");
			if !p.at(front.token.TokenKind.StringLit) {
				front.log.report(
					p.diag,
					front.log.Level.Error,
					p.peek(0).loc,
					"expected asm code string",
					front.log.DiagCode.ParseExpectedToken
				);
				return s;
			}
			p.aosoa.set_stmt_asm_code(s, p.consume().text);
			if p.accept(front.token.TokenKind.Colon) {
				if p.at(front.token.TokenKind.StringLit) {
					p.aosoa.set_stmt_asm_outputs(s, asm_operand_list(p, false));
				}
				if p.accept(front.token.TokenKind.Colon) {
					if p.at(front.token.TokenKind.StringLit) {
						p.aosoa.set_stmt_asm_inputs(s, asm_operand_list(p, false));
					}
					if p.accept(front.token.TokenKind.Colon) {
						let mut clobs = front.aosoa.ValList<u32>.empty();
						for p.at(front.token.TokenKind.StringLit) {
							let sid = p.aosoa.intern_str(p.consume().text);
							let _ = clobs.push(&p.aosoa.arena, sid.raw);
							if !p.accept(front.token.TokenKind.Comma) {
								break;
							}
						}
						p.aosoa.set_stmt_asm_clobbers(
							s,
							p.aosoa.push_u32_span(clobs.data[0..clobs.len])
						);
						clobs.free_array();
					}
				}
			}
			p.expect(front.token.TokenKind.RBrace, "'}'");
			if expect_semicolon {
				p.expect(front.token.TokenKind.Semicolon, "';'");
			}
			s
		}
	}

	/// Pattern parsers.
	pub mod pattern {
		/// Parses a `match` arm pattern.
		pub fn arm(p *mut Parser) front.aosoa.MatchPatternId {
			let loc = p.peek(0).loc;
			if p.at(front.token.TokenKind.Ident) && std.str.eq(p.peek(0).text, "_") {
				p.consume();
				return p.aosoa.alloc_match_pattern(
					front.aosoa.MatchPatternKind.Wildcard,
					loc
				);
			}
			let mut is_variant = false;
			if p.at(front.token.TokenKind.Dot)
				&& p.peek(1).kind == front.token.TokenKind.Ident {
				let k2 = p.peek(2).kind;
				if k2 == front.token.TokenKind.LParen || k2 == front.token.TokenKind.LBrace {
					is_variant = true;
				}
			} else if p.at(front.token.TokenKind.Ident) {
				let mut look usize = 1;
				for {
					if p.peek(look).kind == front.token.TokenKind.Dot
						&& p.peek(look + 1).kind == front.token.TokenKind.Ident {
						look += 2;
					} else if p.peek(look).kind == front.token.TokenKind.Operator
						&& p.peek(look).op == front.token.Op.Lt {
						let mut depth i32 = 1;
						let mut q = look + 1;
						for depth > 0 && p.peek(q).kind != front.token.TokenKind.Eof {
							if p.peek(q).kind == front.token.TokenKind.Operator
								&& p.peek(q).op == front.token.Op.Lt {
								depth += 1;
							} else if p.peek(q).kind == front.token.TokenKind.Operator
								&& p.peek(q).op == front.token.Op.Gt {
								depth -= 1;
							}
							q += 1;
						}
						if depth != 0 {
							break;
						}
						look = q;
					} else {
						break;
					}
				}
				let nk = p.peek(look).kind;
				if nk == front.token.TokenKind.LParen || nk == front.token.TokenKind.LBrace {
					is_variant = true;
				}
			}
			if is_variant {
				let prev_si = p.allow_struct_init;
				p.allow_struct_init = false;
				let mut expr = p.parse_primary();
				for p.at(front.token.TokenKind.Dot) {
					p.consume();
					let mloc = p.peek(0).loc;
					let mname = if p.at(front.token.TokenKind.Ident) {
						p.consume().text
					} else {
						""
					};
					let m = p.aosoa.alloc_expr(front.aosoa.ExprKind.Member, mloc);
					p.aosoa.set_expr_lhs(m, expr);
					p.aosoa.set_expr_member(m, mname);
					expr = m;
				}
				p.allow_struct_init = prev_si;
				let pat = p.aosoa.alloc_match_pattern(
					front.aosoa.MatchPatternKind.Variant,
					loc
				);
				p.aosoa.set_match_pat_expr(pat, expr);
				let mut bindings = front.aosoa.ValList<u32>.empty();
				if p.accept(front.token.TokenKind.LParen) {
					p.aosoa.set_match_pat_is_struct(pat, false);
					for !p.at(front.token.TokenKind.RParen) && !p.at(front.token.TokenKind.Eof) {
						let bloc = p.peek(0).loc;
						let is_m = p.accept(front.token.TokenKind.KwMut);
						let bname = if p.at(front.token.TokenKind.Ident) {
							p.consume().text
						} else {
							p.report_expected("binding name or '_'");
							break;
						};
						let mb = p.aosoa.alloc_match_binding(bname, "", is_m, bloc);
						let _ = bindings.push(&p.aosoa.arena, mb.raw);
						if !p.accept(front.token.TokenKind.Comma) {
							break;
						}
					}
					p.expect(front.token.TokenKind.RParen, "')'");
				} else if p.accept(front.token.TokenKind.LBrace) {
					p.aosoa.set_match_pat_is_struct(pat, true);
					for !p.at(front.token.TokenKind.RBrace) && !p.at(front.token.TokenKind.Eof) {
						let lead_m = p.accept(front.token.TokenKind.KwMut);
						let bloc = p.peek(0).loc;
						let fname = if p.at(front.token.TokenKind.Ident) {
							p.consume().text
						} else {
							p.report_expected("field name");
							break;
						};
						let mut is_m = lead_m;
						let mut bname = fname;
						if p.accept(front.token.TokenKind.Assign)
							|| p.accept(front.token.TokenKind.Colon) {
							is_m = p.accept(front.token.TokenKind.KwMut);
							if p.at(front.token.TokenKind.Ident) {
								bname = p.consume().text;
							} else {
								p.report_expected("binding name or '_'");
								break;
							}
						}
						let mb = p.aosoa.alloc_match_binding(bname, fname, is_m, bloc);
						let _ = bindings.push(&p.aosoa.arena, mb.raw);
						if !p.accept(front.token.TokenKind.Comma) {
							break;
						}
					}
					p.expect(front.token.TokenKind.RBrace, "'}'");
				}
				p.aosoa.set_match_pat_bindings(
					pat,
					p.aosoa.push_u32_span(bindings.data[0..bindings.len])
				);
				bindings.free_array();
				return pat;
			}
			let prev_si = p.allow_struct_init;
			p.allow_struct_init = false;
			let e = p.parse_shift();
			p.allow_struct_init = prev_si;
			let pat = p.aosoa.alloc_match_pattern(
				front.aosoa.MatchPatternKind.Value,
				loc
			);
			p.aosoa.set_match_pat_expr(pat, e);
			pat
		}

		/// Parses a tuple destructuring pattern.
		pub fn tuple(
			p *mut Parser,
			is_const bool,
			lead_mut bool
		) front.aosoa.TuplePatternId {
			let loc = p.peek(0).loc;
			p.expect(front.token.TokenKind.LParen, "'('");
			let mut children = front.aosoa.ValList<u32>.empty();
			for !p.at(front.token.TokenKind.RParen) && !p.at(front.token.TokenKind.Eof) {
				let child = if p.at(front.token.TokenKind.LParen) {
					tuple(p, is_const, lead_mut)
				} else {
					let cloc = p.peek(0).loc;
					let is_m = if !is_const && p.accept(front.token.TokenKind.KwMut) {
						true
					} else {
						lead_mut
					};
					let cname = if p.at(front.token.TokenKind.Ident) {
						p.consume().text
					} else {
						p.report_expected("binding name or '_'");
						"_"
					};
					let k = if std.str.eq(cname, "_") {
						front.aosoa.TuplePatternKind.Wildcard
					} else {
						front.aosoa.TuplePatternKind.Binding
					};
					front.aosoa.tuple_pattern.alloc(p.aosoa, k, cname, is_m, cloc)
				};
				let _ = children.push(&p.aosoa.arena, child.raw);
				if !p.accept(front.token.TokenKind.Comma) {
					break;
				}
			}
			p.expect(front.token.TokenKind.RParen, "')'");
			let pat = front.aosoa.tuple_pattern.alloc(
				p.aosoa,
				front.aosoa.TuplePatternKind.Tuple,
				"",
				lead_mut,
				loc
			);
			front.aosoa.tuple_pattern.set_children(
				p.aosoa,
				pat,
				p.aosoa.push_u32_span(children.data[0..children.len])
			);
			children.free_array();
			pat
		}
	}

	/// Helper `expr_stmt_or_decl`.
	pub fn expr_stmt_or_decl(p *mut Parser, expect_semicolon bool) front.aosoa.StmtId {
		let loc = p.peek(0).loc;
		let e = p.parse_expr();
		let s = p.aosoa.alloc_stmt(front.aosoa.StmtKind.ExprStmt, loc);
		if expect_semicolon {
			if p.accept(front.token.TokenKind.Semicolon) {
				p.aosoa.set_stmt_expr(s, e);
			} else if p.at(front.token.TokenKind.RBrace) {
				p.aosoa.set_stmt_tail_expr(s, e);
			} else {
				p.expect(front.token.TokenKind.Semicolon, "';'");
				p.aosoa.set_stmt_expr(s, e);
			}
		} else {
			p.aosoa.set_stmt_expr(s, e);
		}
		s
	}
}
