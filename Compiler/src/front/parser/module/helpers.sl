mod front.parser;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "std/mem.sl";
import "std/str.sl";
pub import "front/parser/expressions.sl";
pub import "front/parser/statements.sl";

/// Executes `is_top_sync_token`.
$fn.pure
pub fn is_top_sync_token(k front.token.TokenKind) bool {
	match k {
		.KwMod | .KwImport | .KwPub | .KwExport | .KwExtern | .KwFn | .KwMacro
		| .KwLet | .KwConst | .KwStruct | .KwUnion | .KwEnum
		| .KwTrait | .KwImpl | .RBrace | .Eof => return true,
		_ => return false
	}
}

/// Executes `starts_with_namespace_header`.
pub fn starts_with_namespace_header(p *Parser) bool {
	let toks []front.token.Token = p.toks.as_slice();
	let mut scan = p.idx;
	for scan < toks.len && toks[scan].kind == front.token.TokenKind.Dollar {
		scan += 1;
		if scan >= toks.len {
			return false;
		}
		if toks[scan].kind == front.token.TokenKind.LBracket {
			let mut depth i32 = 0;
			for scan < toks.len {
				if toks[scan].kind == front.token.TokenKind.LBracket {
					depth += 1;
				} else if toks[scan].kind == front.token.TokenKind.RBracket {
					depth -= 1;
					if depth == 0 {
						scan += 1;
						break;
					}
				}
				scan += 1;
			}
			if depth != 0 {
				return false;
			}
		} else {
			if toks[scan].kind == front.token.TokenKind.Bang {
				scan += 1;
			}
			if scan >= toks.len || !is_tok.attr_name(toks[scan].kind) {
				return false;
			}
			scan += 1;
			for scan + 1 < toks.len
				&& toks[scan].kind == front.token.TokenKind.Dot
				&& is_tok.attr_name(toks[scan + 1].kind) {
				scan += 2;
			}
			if scan < toks.len && toks[scan].kind == front.token.TokenKind.LParen {
				let mut depth i32 = 0;
				for scan < toks.len {
					if toks[scan].kind == front.token.TokenKind.LParen {
						depth += 1;
					} else if toks[scan].kind == front.token.TokenKind.RParen {
						depth -= 1;
						if depth == 0 {
							scan += 1;
							break;
						}
					}
					scan += 1;
				}
				if depth != 0 {
					return false;
				}
			}
		}
	}
	if scan >= toks.len || toks[scan].kind != front.token.TokenKind.KwMod {
		return false;
	}
	scan += 1;
	if scan >= toks.len || toks[scan].kind != front.token.TokenKind.Ident {
		return false;
	}
	scan += 1;
	for scan + 1 < toks.len
		&& toks[scan].kind == front.token.TokenKind.Dot
		&& toks[scan + 1].kind == front.token.TokenKind.Ident {
		scan += 2;
	}
	scan < toks.len && toks[scan].kind == front.token.TokenKind.Semicolon
}

/// Module-level syntax parsing helpers.
pub mod parse_helper {
	/// Parsed dotted declaration path (`prefix...name`).
	pub struct DeclPath {
		pub prefix front.aosoa.ValList<[]u8>,
		pub prefix_locs front.aosoa.ValList<front.log.SourceLoc>,
		pub name []u8,
		pub name_loc front.log.SourceLoc
	}

	/// Parses a single identifier or dotted namespace-qualified declaration name.
	pub fn decl_path(
		p *mut Parser,
		expected []u8,
		allow_kw_type_leaf bool,
		out *mut DeclPath
	) bool {
		out.prefix = front.aosoa.ValList<[]u8>.empty();
		out.prefix_locs = front.aosoa.ValList<front.log.SourceLoc>.empty();
		out.name = "";
		out.name_loc = front.log.SourceLoc.empty();
		let first_ok = p.at(front.token.TokenKind.Ident)
			|| (p.at(front.token.TokenKind.KwType)
				&& (allow_kw_type_leaf || p.peek(1).kind == front.token.TokenKind.Dot));
		if !first_ok {
			p.report_expected(expected);
			return false;
		}
		let first = p.consume();
		let mut cur_name []u8 = first.text;
		let mut cur_loc = first.loc;
		for p.accept(front.token.TokenKind.Dot) {
			let _ = out.prefix.push(&p.aosoa.arena, cur_name);
			let _ = out.prefix_locs.push(&p.aosoa.arena, cur_loc);
			let next_ok = p.at(front.token.TokenKind.Ident)
				|| (p.at(front.token.TokenKind.KwType)
					&& (allow_kw_type_leaf || p.peek(1).kind == front.token.TokenKind.Dot));
			if !next_ok {
				p.report_expected(expected);
				return false;
			}
			let seg = p.consume();
			cur_name = seg.text;
			cur_loc = seg.loc;
		}
		out.name = cur_name;
		out.name_loc = cur_loc;
		true
	}

	/// Wraps `decl` in nested `ModDecl` nodes for each prefix segment and pushes it into `body`.
	pub fn push_wrapped_decl(
		p *mut Parser,
		body *mut front.aosoa.ValList<u32>,
		path *DeclPath,
		decl front.aosoa.TopDeclId,
		is_pub bool
	) {
		let mut cur = decl;
		let mut i = path.prefix.len;
		for i > 0 {
			i -= 1;
			let md = p.aosoa.alloc_mod_decl(path.prefix.data[i], path.prefix_locs.data[i]);
			p.aosoa.set_mod_is_pub(md, is_pub);
			let one [1]u32 = [cur.raw];
			p.aosoa.set_mod_body(md, p.aosoa.push_u32_span(one[..]));
			cur = p.aosoa.alloc_top_decl(front.aosoa.TopKind.Mod, md.raw);
		}
		let _ = body.push(&p.aosoa.arena, cur.raw);
	}

	/// Executes `dotted_path`.
	pub fn dotted_path(p *mut Parser, out *mut front.aosoa.SpanU32) bool {
		if !p.at(front.token.TokenKind.Ident) {
			p.report_expected("identifier");
			return false;
		}
		let mut buf front.aosoa.ValList<u32>;
		buf.init();
		let _ = buf.push(&p.aosoa.arena, p.aosoa.intern_str(p.consume().text).raw);
		for p.accept(front.token.TokenKind.Dot) {
			if !p.at(front.token.TokenKind.Ident) {
				p.report_expected("identifier after '.'");
				*out = p.aosoa.push_u32_span(buf.data[0..buf.len]);
				return false;
			}
			let _ = buf.push(&p.aosoa.arena, p.aosoa.intern_str(p.consume().text).raw);
		}
		*out = p.aosoa.push_u32_span(buf.data[0..buf.len]);
		true
	}

	fn format_sized_prim_name(
		a *mut front.aosoa.AoSoAContext,
		tr front.aosoa.TypeRefId
	) []u8 {
		let we = a.typeref_typeof_expr(tr);
		if !we.is_valid() || a.expr_kind(we) != front.aosoa.ExprKind.IntLit {
			return "";
		}
		let pk = a.typeref_base(tr).raw;
		let prefix u8 = if pk == 0 {
			'u' cast u8
		} else if pk == 1 {
			'i' cast u8
		} else {
			'f' cast u8
		};
		let mut v u64 = a.expr_int_val(we);
		let mut digits [24]u8;
		let mut dlen usize = 0;
		for dlen == 0 || v > 0 {
			dlen += 1;
			digits[24 - dlen] = ('0' cast u8) + ((v % 10) cast u8);
			v /= 10;
		}
		let out [*]mut u8 = front.aosoa.arena_mem.alloc(&a.arena, 1 + dlen) cast [*]mut u8;
		out[0] = prefix;
		for let mut i usize = 0; i < dlen; i += 1 {
			out[1 + i] = digits[24 - dlen + i];
		}
		out[0..(1 + dlen)]
	}

	/// Executes `generic_params`.
	pub fn generic_params(p *mut Parser) front.aosoa.SpanU32 {
		if !p.at_binop(front.token.Op.Lt) {
			return front.aosoa.EMPTY_SPAN;
		}
		p.consume();
		let mut gp_buf front.aosoa.ValList<u32>;
		gp_buf.init();
		for !p.at_gt_close() && !p.at(front.token.TokenKind.Eof) {
			let loc = p.peek(0).loc;
			let mut kind = front.aosoa.GenericParamKind.Type;
			let mut name []u8 = "";
			let mut const_type front.aosoa.TypeRefId = front.aosoa.null_id.TYPEREF;
			let mut ts_buf front.aosoa.ValList<u32>;
			let mut tb_buf front.aosoa.ValList<u32>;
			ts_buf.init();
			tb_buf.init();
			if p.accept(front.token.TokenKind.KwConst) {
				kind = front.aosoa.GenericParamKind.Const;
				if p.at(front.token.TokenKind.Ident) {
					name = p.consume().text;
				} else {
					p.report_expected("const generic parameter name");
				}
				const_type = p.parse_type();
			} else {
				if p.at(front.token.TokenKind.Ident) {
					name = p.consume().text;
				} else {
					p.report_expected("generic parameter name");
					break;
				}
				if !p.at(front.token.TokenKind.Comma) && !p.at_gt_close() {
					let mut in_trait_bounds = false;
					let mut prev_was_pipe = false;
					for {
						let mloc = p.peek(0).loc;
						let next_tok = p.peek(1);
						let next_lt bool = next_tok.kind == front.token.TokenKind.Operator
							&& next_tok.op == front.token.Op.Lt && !next_tok.compound_assignment;
						if !in_trait_bounds && !next_lt && p.at(front.token.TokenKind.Ident)
							&& std.str.eq(p.peek(0).text, "i") {
							p.consume();
							let _ = ts_buf.push(
								&p.aosoa.arena,
								p.aosoa.alloc_type_set_member(
									front.aosoa.TypeSetMemberKind.Sint,
									"i",
									mloc
								).raw
							);
						} else if !in_trait_bounds && !next_lt
							&& p.at(front.token.TokenKind.Ident)
							&& std.str.eq(p.peek(0).text, "u") {
							p.consume();
							let _ = ts_buf.push(
								&p.aosoa.arena,
								p.aosoa.alloc_type_set_member(
									front.aosoa.TypeSetMemberKind.Uint,
									"u",
									mloc
								).raw
							);
						} else if !in_trait_bounds && !next_lt
							&& p.at(front.token.TokenKind.Ident)
							&& std.str.eq(p.peek(0).text, "f") {
							p.consume();
							let _ = ts_buf.push(
								&p.aosoa.arena,
								p.aosoa.alloc_type_set_member(
									front.aosoa.TypeSetMemberKind.Float,
									"f",
									mloc
								).raw
							);
						} else {
							let bound = p.parse_type();
							if bound.is_valid() {
								let is_sized_prim = p.aosoa.typeref_kind(bound)
									== front.aosoa.TypeRefKind.SizedPrim;
								let bname []u8 = if is_sized_prim {
									format_sized_prim_name(p.aosoa, bound)
								} else {
									let bp = p.aosoa.typeref_path(bound);
									if bp.len == 1 {
										p.aosoa.str(.{ raw = p.aosoa.span_get(bp, 0) })
									} else {
										p.aosoa.typeref_name(bound)
									}
								};
								let next_is_pipe = p.at_binop(front.token.Op.BitOr);
								let next_is_plus = p.at_binop(front.token.Op.Add);
								let is_int_prim bool = std.str.eq(bname, "usize")
									|| std.str.eq(bname, "isize")
									|| std.str.eq(bname, "u8") || std.str.eq(bname, "u16")
									|| std.str.eq(bname, "u32") || std.str.eq(bname, "u64")
									|| std.str.eq(bname, "i8") || std.str.eq(bname, "i16")
									|| std.str.eq(bname, "i32") || std.str.eq(bname, "i64")
									|| std.str.eq(bname, "bool");
								let is_float_prim bool = std.str.eq(bname, "f16")
									|| std.str.eq(bname, "f32")
									|| std.str.eq(bname, "f64")
									|| std.str.eq(bname, "f128");
								if !in_trait_bounds
									&& (prev_was_pipe || next_is_pipe || is_float_prim
									|| is_sized_prim || (is_int_prim && next_is_plus)) {
									let _ = ts_buf.push(
										&p.aosoa.arena,
										p.aosoa.alloc_type_set_member(
											front.aosoa.TypeSetMemberKind.Exact,
											bname,
											mloc
										).raw
									);
								} else if is_int_prim && !next_is_plus && ts_buf.len == 0
									&& tb_buf.len == 0 {
									kind = front.aosoa.GenericParamKind.Const;
									const_type = bound;
								} else {
									let _ = tb_buf.push(&p.aosoa.arena, bound.raw);
								}
							}
						}
						if p.at_binop(front.token.Op.BitOr) {
							p.consume();
							prev_was_pipe = true;
						} else if p.at_binop(front.token.Op.Add) {
							p.consume();
							in_trait_bounds = true;
							prev_was_pipe = false;
						} else {
							break;
						}
					}
				}
			}
			let gpid = p.aosoa.alloc_generic_param(kind, name, loc);
			p.aosoa.set_gparam_const_type(gpid, const_type);
			if ts_buf.len > 0 {
				p.aosoa.set_gparam_type_set(
					gpid,
					p.aosoa.push_u32_span(ts_buf.data[0..ts_buf.len])
				);
			}
			if tb_buf.len > 0 {
				p.aosoa.set_gparam_trait_bounds(
					gpid,
					p.aosoa.push_u32_span(tb_buf.data[0..tb_buf.len])
				);
			}
			let _ = gp_buf.push(&p.aosoa.arena, gpid.raw);
			if !p.at_gt_close() {
				p.expect(front.token.TokenKind.Comma, "',' or '>' in generic parameters");
			}
		}
		if !p.consume_gt_close() {
			p.report_expected("'>' closing generic parameters");
		}
		p.aosoa.push_u32_span(gp_buf.data[0..gp_buf.len])
	}
}
