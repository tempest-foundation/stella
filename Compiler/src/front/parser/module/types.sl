mod front.parser;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "std/mem.sl";
import "std/str.sl";
pub import "front/parser/expressions.sl";
pub import "front/parser/statements.sl";

/// Type and signature declaration parsers.
pub mod parse_type {
	/// Executes `fn_signature`.
	pub fn fn_signature(p *mut Parser, fn_decl front.aosoa.FnDeclId) {
		p.aosoa.set_fn_generic_params(fn_decl, parse_helper.generic_params(p));
		p.expect(front.token.TokenKind.LParen, "'('");
		let mut pbuf front.aosoa.ValList<u32>;
		pbuf.init();
		let is_macro = p.aosoa.fn_flag(fn_decl, front.aosoa.decl_flag.fn_decl.MACRO);
		let is_extern = p.aosoa.fn_flag(fn_decl, front.aosoa.decl_flag.fn_decl.EXTERN);
		let mut seen_default = false;
		for !p.at(front.token.TokenKind.RParen) && !p.at(front.token.TokenKind.Eof) {
			if p.accept(front.token.TokenKind.DotDotDot) {
				p.aosoa.set_fn_flag(fn_decl, front.aosoa.decl_flag.fn_decl.VARIADIC, true);
				break;
			}
			let (pattrs, pattr_loc) = p.parse_attributes();
			let is_mut = p.accept(front.token.TokenKind.KwMut);
			let ploc = p.peek(0).loc;
			let mut pname []u8 = "";
			if p.at(front.token.TokenKind.Ident) || p.at(front.token.TokenKind.KwSelf) {
				pname = p.consume().text;
			} else {
				p.report_expected("parameter name");
				break;
			}
			let pty = p.parse_type();
			if is_mut {
				if is_macro {
					front.log.report(
					p.diag,
						front.log.Level.Error,
						ploc,
						"`mut` is not allowed on macro parameters",
						front.log.DiagCode.ParseExpectedToken
					);
				} else if is_extern {
					front.log.report(
					p.diag,
						front.log.Level.Error,
						ploc,
						"`mut` is not allowed on `extern fn` parameters",
						front.log.DiagCode.ParseExpectedToken
					);
				} else if pty.is_valid() && std.str.eq(p.aosoa.typeref_name(pty), "type") {
					front.log.report(
					p.diag,
						front.log.Level.Error,
						ploc,
						"`mut` is not allowed on comptime `type` parameters",
						front.log.DiagCode.ParseExpectedToken
					);
				}
			}
			let pid = p.aosoa.alloc_param(pname, pty, ploc);
			p.aosoa.set_param_flag(pid, front.aosoa.attr_flag.param.MUTABLE, is_mut);
			p.aosoa.set_param_attrs(pid, pattrs, pattr_loc);
			if p.accept(front.token.TokenKind.Assign) {
				let def_expr = p.parse_expr();
				p.aosoa.set_param_default(pid, def_expr);
				seen_default = true;
			} else if seen_default {
				front.log.report(
				p.diag,
					front.log.Level.Error,
					ploc,
					"non-default parameter cannot follow a parameter with a default value",
					front.log.DiagCode.ParseExpectedToken
				);
			}
			let _ = pbuf.push(&p.aosoa.arena, pid.raw);
			if !p.at(front.token.TokenKind.RParen) {
				p.expect(front.token.TokenKind.Comma, "',' or ')'");
			}
		}
		p.expect(front.token.TokenKind.RParen, "')'");
		if pbuf.len > 0 {
			p.aosoa.set_fn_params(fn_decl, p.aosoa.push_u32_span(pbuf.data[0..pbuf.len]));
		}
		if !p.at(front.token.TokenKind.LBrace) && !p.at(front.token.TokenKind.Semicolon)
			&& !p.at(front.token.TokenKind.Eof) {
			p.aosoa.set_fn_ret(fn_decl, p.parse_type());
		}
	}

	/// Declaration-into-body parsers.
	pub mod into {
		/// Executes `fn_into`.
		pub fn func(
			p *mut Parser,
			body *mut front.aosoa.ValList<u32>,
			is_pub bool,
			is_export bool,
			attrs front.aosoa.SpanU32,
			attr_loc front.log.SourceLoc,
			is_extern bool,
			is_const bool
		) bool {
			p.consume();
			let mut path parse_helper.DeclPath;
			if !parse_helper.decl_path(p, "function name", false, &path) {
				return false;
			}
			let loc = path.name_loc;
			let name []u8 = path.name;
			let fn_d = p.aosoa.alloc_fn_decl(name, loc);
			p.aosoa.set_fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.PUB, is_pub);
			p.aosoa.set_fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXPORT, is_export);
			p.aosoa.set_fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXTERN, is_extern);
			p.aosoa.set_fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.CONST, is_const);
			p.aosoa.set_fn_attrs(fn_d, attrs, attr_loc);
			parse_type.fn_signature(p, fn_d);
			if is_extern || p.at(front.token.TokenKind.Semicolon) {
				if is_const {
					front.log.report(
						p.diag,
						front.log.Level.Error,
						loc,
						"`const fn` must have a body",
						front.log.DiagCode.ParseExpectedToken
					);
				}
				p.expect(front.token.TokenKind.Semicolon, "';' after fn declaration");
			} else {
				p.aosoa.set_fn_body(fn_d, parse_stmt.block(p));
			}
			parse_helper.push_wrapped_decl(
				p,
				body,
				&path,
				p.aosoa.alloc_top_decl(front.aosoa.TopKind.Fn, fn_d.raw),
				is_pub
			);
			true
		}

		/// Executes `macro_into`.
		pub fn macro_def(
			p *mut Parser,
			body *mut front.aosoa.ValList<u32>,
			is_pub bool,
			attrs front.aosoa.SpanU32,
			attr_loc front.log.SourceLoc
		) bool {
			p.consume();
			let mut path parse_helper.DeclPath;
			if !parse_helper.decl_path(p, "macro name", false, &path) {
				return false;
			}
			let loc = path.name_loc;
			let name []u8 = path.name;
			let fn_d = p.aosoa.alloc_fn_decl(name, loc);
			p.aosoa.set_fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.MACRO, true);
			p.aosoa.set_fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.PUB, is_pub);
			p.aosoa.set_fn_attrs(fn_d, attrs, attr_loc);
			parse_type.fn_signature(p, fn_d);
			p.aosoa.set_fn_body(fn_d, parse_stmt.block(p));
			parse_helper.push_wrapped_decl(
				p,
				body,
				&path,
				p.aosoa.alloc_top_decl(front.aosoa.TopKind.Fn, fn_d.raw),
				is_pub
			);
			true
		}

		/// Executes `struct_into`.
		pub fn struct_type(
			p *mut Parser,
			body *mut front.aosoa.ValList<u32>,
			is_pub bool,
			attrs front.aosoa.SpanU32,
			attr_loc front.log.SourceLoc
		) bool {
			p.consume();
			let mut path parse_helper.DeclPath;
			if !parse_helper.decl_path(p, "struct name", false, &path) {
				return false;
			}
			let loc = path.name_loc;
			let name []u8 = path.name;
			let st = p.aosoa.alloc_struct_decl(name, loc);
			p.aosoa.set_struct_flag(st, front.aosoa.decl_flag.agg.PUB, is_pub);
			p.aosoa.set_struct_attrs(st, attrs, attr_loc);
			p.aosoa.set_struct_generic_params(st, parse_helper.generic_params(p));
			if p.accept(front.token.TokenKind.Semicolon) {
				p.aosoa.set_struct_flag(st, front.aosoa.decl_flag.agg.OPAQUE, true);
			} else {
				p.expect(front.token.TokenKind.LBrace, "'{'");
				let mut fnbuf front.aosoa.ValList<u32>;
				let mut ftbuf front.aosoa.ValList<u32>;
				let mut fpbuf front.aosoa.ValList<u32>;
				fnbuf.init();
				ftbuf.init();
				fpbuf.init();
				for !p.at(front.token.TokenKind.RBrace) && !p.at(front.token.TokenKind.Eof) {
					let fpub = p.accept(front.token.TokenKind.KwPub);
					if !p.at(front.token.TokenKind.Ident) {
						let ut = p.peek(0);
						let mut mb [128]u8;
						let mut mp usize = 0;
						let pfx []u8 = "expected struct field name, got `";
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
						p.diag,
							front.log.Level.Error,
							ut.loc,
							mb[0..mp],
							front.log.DiagCode.ParseExpectedToken
						);
						break;
					}
					let fname []u8 = p.consume().text;
					let fty = p.parse_type();
					let _ = fnbuf.push(&p.aosoa.arena, p.aosoa.intern_str(fname).raw);
					let _ = ftbuf.push(&p.aosoa.arena, fty.raw);
					let _ = fpbuf.push(&p.aosoa.arena, if fpub { 1 } else { 0 });
					if !p.accept(front.token.TokenKind.Comma) {
						break;
					}
				}
				p.expect(front.token.TokenKind.RBrace, "'}'");
				if fnbuf.len > 0 {
					p.aosoa.set_struct_fields(
						st,
						p.aosoa.push_u32_span(fnbuf.data[0..fnbuf.len]),
						p.aosoa.push_u32_span(ftbuf.data[0..ftbuf.len]),
						p.aosoa.push_u32_span(fpbuf.data[0..fpbuf.len])
					);
				}
			}
			parse_helper.push_wrapped_decl(
				p,
				body,
				&path,
				p.aosoa.alloc_top_decl(front.aosoa.TopKind.Struct, st.raw),
				is_pub
			);
			true
		}

		/// Executes `union_into`.
		pub fn union_decl(
			p *mut Parser,
			body *mut front.aosoa.ValList<u32>,
			is_pub bool,
			attrs front.aosoa.SpanU32,
			attr_loc front.log.SourceLoc
		) bool {
			p.consume();
			let mut path parse_helper.DeclPath;
			if !parse_helper.decl_path(p, "union name", false, &path) {
				return false;
			}
			let loc = path.name_loc;
			let name []u8 = path.name;
			let un = p.aosoa.alloc_union_decl(name, loc);
			p.aosoa.set_union_flag(un, front.aosoa.decl_flag.agg.PUB, is_pub);
			p.aosoa.set_union_attrs(un, attrs, attr_loc);
			p.aosoa.set_union_generic_params(un, parse_helper.generic_params(p));
			p.expect(front.token.TokenKind.LBrace, "'{' after union name");
			let mut fnbuf front.aosoa.ValList<u32>;
			let mut ftbuf front.aosoa.ValList<u32>;
			let mut fpbuf front.aosoa.ValList<u32>;
			fnbuf.init();
			ftbuf.init();
			fpbuf.init();
			for !p.at(front.token.TokenKind.RBrace) && !p.at(front.token.TokenKind.Eof) {
				let fpub = p.accept(front.token.TokenKind.KwPub);
				if !p.at(front.token.TokenKind.Ident) {
					p.report_expected("field name");
					break;
				}
				let fname []u8 = p.consume().text;
				let fty = p.parse_type();
				let _ = fnbuf.push(&p.aosoa.arena, p.aosoa.intern_str(fname).raw);
				let _ = ftbuf.push(&p.aosoa.arena, fty.raw);
				let _ = fpbuf.push(&p.aosoa.arena, if fpub { 1 } else { 0 });
				if !p.accept(front.token.TokenKind.Comma) {
					break;
				}
			}
			p.expect(front.token.TokenKind.RBrace, "'}'");
			if fnbuf.len > 0 {
				p.aosoa.set_union_fields(
					un,
					p.aosoa.push_u32_span(fnbuf.data[0..fnbuf.len]),
					p.aosoa.push_u32_span(ftbuf.data[0..ftbuf.len]),
					p.aosoa.push_u32_span(fpbuf.data[0..fpbuf.len])
				);
			}
			parse_helper.push_wrapped_decl(
				p,
				body,
				&path,
				p.aosoa.alloc_top_decl(front.aosoa.TopKind.Union, un.raw),
				is_pub
			);
			true
		}

		/// Executes `enum_into`.
		pub fn enum_tag(
			p *mut Parser,
			body *mut front.aosoa.ValList<u32>,
			is_pub bool,
			attrs front.aosoa.SpanU32,
			attr_loc front.log.SourceLoc
		) bool {
			p.consume();
			let mut path parse_helper.DeclPath;
			if !parse_helper.decl_path(p, "enum name", false, &path) {
				return false;
			}
			let loc = path.name_loc;
			let name []u8 = path.name;
			let en = p.aosoa.alloc_enum_decl(name, loc);
			p.aosoa.set_enum_is_pub(en, is_pub);
			p.aosoa.set_enum_attrs(en, attrs, attr_loc);
			p.aosoa.set_enum_generic_params(en, parse_helper.generic_params(p));
			if !p.at(front.token.TokenKind.LBrace) && !p.at(front.token.TokenKind.Eof) {
				p.aosoa.set_enum_backing(en, p.parse_type());
			}
			p.expect(front.token.TokenKind.LBrace, "'{' after enum header");
			let mut mbuf front.aosoa.ValList<u32>;
			mbuf.init();
			for !p.at(front.token.TokenKind.RBrace) && !p.at(front.token.TokenKind.Eof) {
				let mloc = p.peek(0).loc;
				if !p.at(front.token.TokenKind.Ident) {
					p.report_expected("enum member name");
					break;
				}
				let mname []u8 = p.consume().text;
				let mem = p.aosoa.alloc_enum_member(mname, mloc);
				let mut vfbuf front.aosoa.ValList<u32>;
				vfbuf.init();
				if p.accept(front.token.TokenKind.LParen) {
					p.aosoa.set_enum_member_payload_kind(mem, front.aosoa.EnumPayloadKind.Tuple);
					for !p.at(front.token.TokenKind.RParen) && !p.at(front.token.TokenKind.Eof) {
						let floc = p.peek(0).loc;
						let fty = p.parse_type();
						let _ =
							vfbuf.push(&p.aosoa.arena, p.aosoa.alloc_enum_field("", fty, floc).raw);
						if !p.accept(front.token.TokenKind.Comma) {
							break;
						}
					}
					p.expect(front.token.TokenKind.RParen, "')'");
				} else if p.accept(front.token.TokenKind.LBrace) {
					p.aosoa.set_enum_member_payload_kind(mem, front.aosoa.EnumPayloadKind.Struct);
					for !p.at(front.token.TokenKind.RBrace) && !p.at(front.token.TokenKind.Eof) {
						let floc = p.peek(0).loc;
						if !p.at(front.token.TokenKind.Ident) {
							p.report_expected("variant field name");
							break;
						}
						let fname []u8 = p.consume().text;
						let fty = p.parse_type();
						let _ =
							vfbuf.push(
								&p.aosoa.arena,
								p.aosoa.alloc_enum_field(fname, fty, floc).raw
							);
						if !p.accept(front.token.TokenKind.Comma) {
							break;
						}
					}
					p.expect(front.token.TokenKind.RBrace, "'}'");
				}
				if vfbuf.len > 0 {
					p.aosoa.set_enum_member_fields(
						mem,
						p.aosoa.push_u32_span(vfbuf.data[0..vfbuf.len])
					);
				}
				if p.accept(front.token.TokenKind.Assign) {
					p.aosoa.set_enum_member_value(mem, p.parse_expr());
				}
				let _ = mbuf.push(&p.aosoa.arena, mem.raw);
				if !p.accept(front.token.TokenKind.Comma) {
					break;
				}
			}
			p.expect(front.token.TokenKind.RBrace, "'}'");
			if mbuf.len > 0 {
				p.aosoa.set_enum_members(en, p.aosoa.push_u32_span(mbuf.data[0..mbuf.len]));
			}
			parse_helper.push_wrapped_decl(
				p,
				body,
				&path,
				p.aosoa.alloc_top_decl(front.aosoa.TopKind.Enum, en.raw),
				is_pub
			);
			true
		}

		/// Executes `trait_into`.
		pub fn trait_iface(
			p *mut Parser,
			body *mut front.aosoa.ValList<u32>,
			is_pub bool,
			attrs front.aosoa.SpanU32,
			attr_loc front.log.SourceLoc
		) bool {
			p.consume();
			let mut path parse_helper.DeclPath;
			if !parse_helper.decl_path(p, "trait name", false, &path) {
				return false;
			}
			let loc = path.name_loc;
			let name []u8 = path.name;
			let tr = p.aosoa.alloc_trait_decl(name, loc);
			p.aosoa.set_trait_is_pub(tr, is_pub);
			p.aosoa.set_trait_attrs(tr, attrs, attr_loc);
			p.aosoa.set_trait_generic_params(tr, parse_helper.generic_params(p));
			p.expect(front.token.TokenKind.LBrace, "'{' after trait name");
			let mut mbuf front.aosoa.ValList<u32>;
			mbuf.init();
			for !p.at(front.token.TokenKind.RBrace) && !p.at(front.token.TokenKind.Eof) {
				let (mattrs, mattr_loc) = p.parse_attributes();
				let _ = p.accept(front.token.TokenKind.KwPub);
				let is_macro = p.at(front.token.TokenKind.KwMacro);
				if !p.at(front.token.TokenKind.KwFn) && !is_macro {
					p.report_expected("'fn' or 'macro' inside trait");
					p.consume();
					continue;
				}
				let mloc = p.peek(0).loc;
				p.consume();
				if !p.at(front.token.TokenKind.Ident) {
					p.report_expected("method name");
					continue;
				}
				let mname []u8 = p.consume().text;
				let fn_d = p.aosoa.alloc_fn_decl(mname, mloc);
				p.aosoa.set_fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.MACRO, is_macro);
				p.aosoa.set_fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.PUB, true);
				p.aosoa.set_fn_attrs(fn_d, mattrs, mattr_loc);
				parse_type.fn_signature(p, fn_d);
				let prms = p.aosoa.fn_params(fn_d);
				for let mut pi usize = 0; pi < (prms.len cast usize); pi += 1 {
					let pid front.aosoa.ParamId = .{ raw = p.aosoa.span_get(prms, pi) };
					if p.aosoa.param_flag(pid, front.aosoa.attr_flag.param.MUTABLE) {
						front.log.report(
						p.diag,
							front.log.Level.Error,
							p.aosoa.param_loc(pid),
							"`mut` is not allowed in trait method prototypes",
							front.log.DiagCode.ParseExpectedToken
						);
					}
				}
				if is_macro {
					if p.at(front.token.TokenKind.Semicolon) {
						front.log.report(
							p.diag,
							front.log.Level.Error,
							mloc,
							"trait macro must have a body",
							front.log.DiagCode.ParseExpectedToken
						);
						p.consume();
					} else {
						p.aosoa.set_fn_body(fn_d, parse_stmt.block(p));
					}
				} else if p.at(front.token.TokenKind.LBrace) {
					p.aosoa.set_fn_body(fn_d, parse_stmt.block(p));
				} else {
					p.expect(front.token.TokenKind.Semicolon, "';'");
				}
				let _ = mbuf.push(&p.aosoa.arena, fn_d.raw);
			}
			p.expect(front.token.TokenKind.RBrace, "'}'");
			if mbuf.len > 0 {
				p.aosoa.set_trait_methods(tr, p.aosoa.push_u32_span(mbuf.data[0..mbuf.len]));
			}
			parse_helper.push_wrapped_decl(
				p,
				body,
				&path,
				p.aosoa.alloc_top_decl(front.aosoa.TopKind.Trait, tr.raw),
				is_pub
			);
			true
		}
	}
}
