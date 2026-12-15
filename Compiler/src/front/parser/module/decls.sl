mod front.parser;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "std/mem.sl";
import "std/str.sl";
pub import "front/parser/expressions.sl";
pub import "front/parser/statements.sl";

/// Top-level declaration and module parsers.
pub mod parse_mod {
	/// Declaration-into-body parsers.
	pub mod into {
		/// Executes `impl_into`.
		pub fn impl_decl(
			p *mut Parser,
			body *mut front.aosoa.ValList<u32>,
			attrs front.aosoa.SpanU32,
			attr_loc front.log.SourceLoc
		) bool {
			let loc = p.peek(0).loc;
			p.consume();
			let im = p.aosoa.alloc_impl_decl(loc);
			p.aosoa.set_impl_is_inherent(im, true);
			p.aosoa.set_impl_attrs(im, attrs, attr_loc);
			p.aosoa.set_impl_generic_params(im, parse_helper.generic_params(p));
			let first_ty = p.parse_type();
			if p.accept(front.token.TokenKind.KwFor) {
				p.aosoa.set_impl_is_inherent(im, false);
				if first_ty.is_valid() {
					p.aosoa.set_impl_trait_name(im, p.aosoa.typeref_name(first_ty));
					p.aosoa.set_impl_trait_path(im, p.aosoa.typeref_path(first_ty));
					p.aosoa.set_impl_trait_type(im, first_ty);
				}
				p.aosoa.set_impl_target_type(im, p.parse_type());
			} else {
				p.aosoa.set_impl_is_inherent(im, true);
				p.aosoa.set_impl_target_type(im, first_ty);
			}
			p.expect(front.token.TokenKind.LBrace, "'{' after impl header");
			let mut mbuf front.aosoa.ValList<u32>;
			let mut cbuf front.aosoa.ValList<u32>;
			mbuf.init();
			cbuf.init();
			for !p.at(front.token.TokenKind.RBrace) && !p.at(front.token.TokenKind.Eof) {
				let (mattrs, mattr_loc) = p.parse_attributes();
				let mut mpub = false;
				let mut mexport = false;
				for p.at(front.token.TokenKind.KwPub) || p.at(front.token.TokenKind.KwExport) {
					if p.accept(front.token.TokenKind.KwPub) {
						mpub = true;
					} else if p.accept(front.token.TokenKind.KwExport) {
						mexport = true;
					}
				}
				if p.at(front.token.TokenKind.KwFn)
					|| (p.at(front.token.TokenKind.KwConst) && p.peek(1).kind == .KwFn) {
					let mut is_cfn = false;
					if p.at(front.token.TokenKind.KwConst) {
						is_cfn = true;
						if mexport {
							front.log.report(
								p.diag,
								front.log.Level.Error,
								p.peek(0).loc,
								"`export` cannot be combined with `const fn`",
								front.log.DiagCode.ParseExpectedToken
							);
						}
						p.consume();
					}
					let mloc = p.peek(0).loc;
					p.consume();
					if !p.at(front.token.TokenKind.Ident) {
						p.report_expected("method name");
						continue;
					}
					let mname []u8 = p.consume().text;
					let fn_d = p.aosoa.alloc_fn_decl(mname, mloc);
					p.aosoa.set_fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.PUB, mpub);
					p.aosoa.set_fn_flag(
						fn_d,
						front.aosoa.decl_flag.fn_decl.EXPORT,
						mexport && !is_cfn
					);
					p.aosoa.set_fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.CONST, is_cfn);
					p.aosoa.set_fn_attrs(fn_d, mattrs, mattr_loc);
					parse_type.fn_signature(p, fn_d);
					if p.at(front.token.TokenKind.Semicolon) {
						if is_cfn {
							front.log.report(
								p.diag,
								front.log.Level.Error,
								mloc,
								"`const fn` must have a body",
								front.log.DiagCode.ParseExpectedToken
							);
						}
						p.consume();
					} else {
						p.aosoa.set_fn_body(fn_d, parse_stmt.block(p));
					}
					let _ = mbuf.push(&p.aosoa.arena, fn_d.raw);
				} else if p.at(front.token.TokenKind.KwMacro) {
					if mexport {
						front.log.report(
							p.diag,
							front.log.Level.Error,
							p.peek(0).loc,
							"`export` is not supported on macros",
							front.log.DiagCode.ParseExpectedToken
						);
					}
					let mloc = p.peek(0).loc;
					p.consume();
					if !p.at(front.token.TokenKind.Ident) {
						p.report_expected("macro name");
						continue;
					}
					let mname []u8 = p.consume().text;
					let fn_d = p.aosoa.alloc_fn_decl(mname, mloc);
					p.aosoa.set_fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.MACRO, true);
					p.aosoa.set_fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.PUB, mpub);
					p.aosoa.set_fn_attrs(fn_d, mattrs, mattr_loc);
					parse_type.fn_signature(p, fn_d);
					p.aosoa.set_fn_body(fn_d, parse_stmt.block(p));
					let _ = mbuf.push(&p.aosoa.arena, fn_d.raw);
				} else if p.at(front.token.TokenKind.KwConst) {
					if mexport {
						front.log.report(
							p.diag,
							front.log.Level.Error,
							p.peek(0).loc,
							"`export` is not supported on associated constants",
							front.log.DiagCode.ParseExpectedToken
						);
					}
					let cloc = p.peek(0).loc;
					p.consume();
					p.expect(.KwLet, "'let' after `const`");
					if !p.at(front.token.TokenKind.Ident) {
						p.report_expected("const name");
						continue;
					}
					let cname []u8 = p.consume().text;
					let cty = p.parse_type();
					p.expect(front.token.TokenKind.Assign, "'='");
					let cinit = p.parse_expr();
					p.expect(front.token.TokenKind.Semicolon, "';'");
					let gd = p.aosoa.alloc_global_decl(cname, cloc);
					p.aosoa.set_global_ty(gd, cty);
					p.aosoa.set_global_init(gd, cinit);
					p.aosoa.set_global_flag(gd, front.aosoa.decl_flag.global.CONST, true);
					p.aosoa.set_global_flag(gd, front.aosoa.decl_flag.global.PUB, mpub);
					p.aosoa.set_global_attrs(gd, mattrs, mattr_loc);
					let _ = cbuf.push(&p.aosoa.arena, gd.raw);
				} else {
					p.report_expected("'fn' or 'const' in impl block");
					p.consume();
				}
			}
			p.expect(front.token.TokenKind.RBrace, "'}'");
			if mbuf.len > 0 {
				p.aosoa.set_impl_methods(im, p.aosoa.push_u32_span(mbuf.data[0..mbuf.len]));
			}
			if cbuf.len > 0 {
				p.aosoa.set_impl_consts(im, p.aosoa.push_u32_span(cbuf.data[0..cbuf.len]));
			}
			let _ =
				body.push(
					&p.aosoa.arena,
					p.aosoa.alloc_top_decl(front.aosoa.TopKind.Impl, im.raw).raw
				);
			true
		}

		/// Executes `global_into`.
		pub fn global(
			p *mut Parser,
			body *mut front.aosoa.ValList<u32>,
			is_pub bool,
			is_export bool,
			is_const bool,
			attrs front.aosoa.SpanU32,
			attr_loc front.log.SourceLoc,
			is_extern bool
		) bool {
			let loc = p.peek(0).loc;
			p.consume();
			if is_const {
				if is_extern {
					front.log.report(
						p.diag,
						front.log.Level.Error,
						loc,
						"`extern` cannot be combined with `const`",
						front.log.DiagCode.ParseExpectedToken
					);
				}
				p.expect(.KwLet, "'let' after `const`");
			}
			let mut is_static = false;
			let mut is_tl = false;
			let mut is_mut = false;
			if !is_const {
				for p.at(front.token.TokenKind.KwStatic) || p.at(front.token.TokenKind.KwThreadLocal)
					|| p.at(front.token.TokenKind.KwMut) {
					if p.accept(front.token.TokenKind.KwStatic) {
						is_static = true;
					} else if p.accept(front.token.TokenKind.KwMut) {
						is_mut = true;
					} else {
						p.consume();
						is_tl = true;
					}
				}
			}
			if !p.at(front.token.TokenKind.Ident) {
				p.report_expected("global name");
				return false;
			}
			let name_token = p.consume();
			let name []u8 = name_token.text;
			let mut generic_params = front.aosoa.EMPTY_SPAN;
			if is_const {
				generic_params = parse_helper.generic_params(p);
			}
			let mut ty front.aosoa.TypeRefId = front.aosoa.null_id.TYPEREF;
			if !p.at(front.token.TokenKind.Assign) && !p.at(front.token.TokenKind.Semicolon) {
				ty = p.parse_type();
			} else {
				p.report_expected("type annotation");
			}
			let is_type_binding bool = is_const && ty.is_valid()
				&& p.aosoa.typeref_kind(ty) == front.aosoa.TypeRefKind.Named
				&& std.str.eq(p.aosoa.typeref_single(ty), "type");
			if is_type_binding {
				if is_export {
					front.log.report(
						p.diag,
						front.log.Level.Error,
						loc,
						"`export` is not valid on type bindings",
						front.log.DiagCode.ParseExpectedToken
					);
				}
				p.expect(front.token.TokenKind.Assign, "'='");
				let target = p.parse_type();
				p.expect(front.token.TokenKind.Semicolon, "';'");
				let tb = p.aosoa.alloc_tb_decl(name, name_token.loc);
				p.aosoa.set_tb_target(tb, target);
				p.aosoa.set_tb_is_pub(tb, is_pub);
				p.aosoa.set_tb_attrs(tb, attrs, attr_loc);
				p.aosoa.set_tb_generic_params(tb, generic_params);
				let _ = body.push(
					&p.aosoa.arena,
					p.aosoa.alloc_top_decl(front.aosoa.TopKind.TypeBinding, tb.raw).raw
				);
				return true;
			}
			let mut init front.aosoa.ExprId = front.aosoa.null_id.EXPR;
			if is_const && !is_extern {
				p.expect(front.token.TokenKind.Assign, "'='");
				init = p.parse_expr();
			} else if p.accept(front.token.TokenKind.Assign) {
				init = p.parse_expr();
			}
			p.expect(front.token.TokenKind.Semicolon, "';'");
			let gd = p.aosoa.alloc_global_decl(name, name_token.loc);
			p.aosoa.set_global_ty(gd, ty);
			p.aosoa.set_global_init(gd, init);
			p.aosoa.set_global_flag(gd, front.aosoa.decl_flag.global.CONST, is_const);
			p.aosoa.set_global_flag(gd, front.aosoa.decl_flag.global.MUTABLE, is_mut);
			p.aosoa.set_global_flag(gd, front.aosoa.decl_flag.global.STATIC, is_static);
			p.aosoa.set_global_flag(gd, front.aosoa.decl_flag.global.THREAD_LOCAL, is_tl);
			p.aosoa.set_global_flag(gd, front.aosoa.decl_flag.global.PUB, is_pub);
			p.aosoa.set_global_flag(gd, front.aosoa.decl_flag.global.EXPORT, is_export);
			p.aosoa.set_global_flag(gd, front.aosoa.decl_flag.global.EXTERN, is_extern);
			p.aosoa.set_global_attrs(gd, attrs, attr_loc);
			let tk front.aosoa.TopKind = if is_const {
				front.aosoa.TopKind.Const
			} else {
				front.aosoa.TopKind.Var
			};
			let _ = body.push(&p.aosoa.arena, p.aosoa.alloc_top_decl(tk, gd.raw).raw);
			true
		}

		/// Executes `import_into`.
		pub fn import_entry(
			p *mut Parser,
			body *mut front.aosoa.ValList<u32>,
			is_pub bool,
			attrs front.aosoa.SpanU32,
			attr_loc front.log.SourceLoc
		) bool {
			let loc = p.peek(0).loc;
			p.consume();
			let mut wpath []u8 = "";
			let mut path_sp = front.aosoa.EMPTY_SPAN;
			if p.at(front.token.TokenKind.StringLit) {
				wpath = p.consume().text;
			} else {
				let _ = parse_helper.dotted_path(p, &path_sp);
			}
			p.expect(front.token.TokenKind.Semicolon, "';' after import");
			let imp = p.aosoa.alloc_import_decl(wpath, loc);
			p.aosoa.set_import_path(imp, path_sp);
			p.aosoa.set_import_is_pub(imp, is_pub);
			p.aosoa.set_import_attrs(imp, attrs, attr_loc);
			let _ = body.push(
				&p.aosoa.arena,
				p.aosoa.alloc_top_decl(front.aosoa.TopKind.Import, imp.raw).raw
			);
			true
		}

		/// Executes `mod_into`.
		pub fn mod_item(
			p *mut Parser,
			body *mut front.aosoa.ValList<u32>,
			is_pub bool,
			attrs front.aosoa.SpanU32,
			attr_loc front.log.SourceLoc
		) bool {
			let loc = p.peek(0).loc;
			p.consume();
			if !p.at(front.token.TokenKind.Ident) && !p.at(front.token.TokenKind.KwType) {
				p.report_expected("module name");
				return false;
			}
			let name []u8 = p.consume().text;
			if p.at(front.token.TokenKind.Dot) || p.at(front.token.TokenKind.Semicolon) {
				let p1 []u8 = "at most one file-level `mod` declaration is allowed per file, ";
				let p2 []u8 = "and it must appear before all other declarations";
				let mut mb [128]u8;
				std.mem.copy((&mb[0]) cast [*]mut u8, p1.ptr, p1.len);
				std.mem.copy((&mb[p1.len]) cast [*]mut u8, p2.ptr, p2.len);
				front.log.report(
					p.diag,
					front.log.Level.Error,
					loc,
					mb[0..(p1.len + p2.len)],
					.ParseUnexpectedToken
				);
				for !p.at(front.token.TokenKind.Semicolon) && !p.at(front.token.TokenKind.Eof) {
					p.consume();
				}
				let _ = p.accept(front.token.TokenKind.Semicolon);
				return false;
			}
			let md = p.aosoa.alloc_mod_decl(name, loc);
			p.aosoa.set_mod_is_pub(md, is_pub);
			p.aosoa.set_mod_attrs(md, attrs, attr_loc);
			p.expect(front.token.TokenKind.LBrace, "'{' after mod name");
			let mut mbuf front.aosoa.ValList<u32>;
			mbuf.init();
			for !p.at(front.token.TokenKind.RBrace) && !p.at(front.token.TokenKind.Eof) {
				let _ = top(p, &mbuf, true);
			}
			p.expect(front.token.TokenKind.RBrace, "'}'");
			if mbuf.len > 0 {
				p.aosoa.set_mod_body(md, p.aosoa.push_u32_span(mbuf.data[0..mbuf.len]));
			}
			let _ =
				body.push(
					&p.aosoa.arena,
					p.aosoa.alloc_top_decl(front.aosoa.TopKind.Mod, md.raw).raw
				);
			true
		}

		/// Executes `top_into`.
		pub fn top(
			p *mut Parser,
			body *mut front.aosoa.ValList<u32>,
			inside_block bool
		) bool {
			let (attrs, attr_loc) = p.parse_attributes();
			let mut is_pub = false;
			let mut is_export = false;
			let mut export_loc = front.log.SourceLoc.empty();
			for p.at(front.token.TokenKind.KwPub) || p.at(front.token.TokenKind.KwExport) {
				if p.accept(front.token.TokenKind.KwPub) {
					if is_pub {
						front.log.report(
							p.diag,
							front.log.Level.Error,
							p.peek(0).loc,
							"duplicate `pub` modifier",
							front.log.DiagCode.ParseExpectedToken
						);
					}
					is_pub = true;
				} else {
					let eloc = p.peek(0).loc;
					p.consume();
					if is_export {
						front.log.report(
							p.diag,
							front.log.Level.Error,
							eloc,
							"duplicate `export` modifier",
							front.log.DiagCode.ParseExpectedToken
						);
					}
					is_export = true;
					export_loc = eloc;
				}
			}
			let is_extern = p.accept(front.token.TokenKind.KwExtern);
			if is_export && is_extern {
				front.log.report(
					p.diag,
					front.log.Level.Error,
					export_loc,
					"`export` cannot be combined with `extern`",
					front.log.DiagCode.ParseExpectedToken
				);
			}

			let k = p.peek(0).kind;
			if k != front.token.TokenKind.KwFn && k != front.token.TokenKind.KwLet
				&& k != front.token.TokenKind.KwConst && is_export {
				front.log.report(
					p.diag,
					front.log.Level.Error,
					export_loc,
					"`export` is only valid on functions and global variables/constants",
					front.log.DiagCode.ParseExpectedToken
				);
			}
			if k == front.token.TokenKind.KwImport {
				return import_entry(p, body, is_pub, attrs, attr_loc);
			}
			if k == front.token.TokenKind.KwMod {
				return mod_item(p, body, is_pub, attrs, attr_loc);
			}
			if k == front.token.TokenKind.KwFn {
				return parse_type.into.func(
					p,
					body,
					is_pub,
					is_export,
					attrs,
					attr_loc,
					is_extern,
					false
				);
			}
			if k == front.token.TokenKind.KwConst && p.peek(1).kind == .KwFn {
				let cloc = p.peek(0).loc;
				if is_extern {
					front.log.report(
						p.diag,
						front.log.Level.Error,
						cloc,
						"`extern` cannot be combined with `const`",
						front.log.DiagCode.ParseExpectedToken
					);
				}
				if is_export {
					front.log.report(
						p.diag,
						front.log.Level.Error,
						export_loc,
						"`export` cannot be combined with `const fn`",
						front.log.DiagCode.ParseExpectedToken
					);
				}
				p.consume();
				return parse_type.into.func(
					p,
					body,
					is_pub,
					false,
					attrs,
					attr_loc,
					false,
					true
				);
			}
			if k == front.token.TokenKind.KwMacro {
				return parse_type.into.macro_def(p, body, is_pub, attrs, attr_loc);
			}
			if k == front.token.TokenKind.KwStruct {
				return parse_type.into.struct_type(p, body, is_pub, attrs, attr_loc);
			}
			if k == front.token.TokenKind.KwUnion {
				return parse_type.into.union_decl(p, body, is_pub, attrs, attr_loc);
			}
			if k == front.token.TokenKind.KwEnum {
				return parse_type.into.enum_tag(p, body, is_pub, attrs, attr_loc);
			}
			if k == front.token.TokenKind.KwTrait {
				return parse_type.into.trait_iface(p, body, is_pub, attrs, attr_loc);
			}
			if k == front.token.TokenKind.KwImpl {
				return impl_decl(p, body, attrs, attr_loc);
			}
			if k == .KwConst && !is_pub && !is_export && !is_extern && attrs.len == 0 {
				let next = p.peek(1).kind;
				if next == .KwIf || next == .LBrace {
					p.consume();
					let previous = p.expand_module;
					p.expand_module = true;
					if next == .KwIf {
						let _ = parse_mod.top_if(p, body);
					} else {
						parse_mod.const_mod.block(p, body);
					}
					p.expand_module = previous;
					return true;
				}
			}
			if k == front.token.TokenKind.KwLet || k == front.token.TokenKind.KwConst {
				return global(
					p,
					body,
					is_pub,
					is_export,
					k == front.token.TokenKind.KwConst,
					attrs,
					attr_loc,
					is_extern
				);
			}
			if k == .KwIf && !is_pub && !is_export && !is_extern && attrs.len == 0 {
				let previous = p.expand_module;
				if !previous {
					let loc = p.peek(0).loc;
					front.log.report.help(
						p.diag,
						.Error,
						front.log.SourceSpan.from_loc(loc),
						"module conditional requires `const if`",
						.ParseExpectedToken,
						"",
						"insert `const ` before `if`",
						"const ",
						front.log.SourceSpan.at(loc)
					);
				}
				p.expand_module = true;
				let parsed = parse_mod.top_if(p, body);
				p.expand_module = previous;
				return parsed;
			}

			let ut = p.peek(0);
			let mut mb [128]u8;
			let mut mp usize = 0;
			let pfx []u8 = "unexpected top-level token `";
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
			if !p.at(front.token.TokenKind.Eof) {
				p.consume();
			}
			if !inside_block {
				sync_top_level(p);
			}
			false
		}
	}

	/// Const module block helpers.
	pub mod const_mod {
		/// Helper `const_module_body`.
		pub fn body(p *mut Parser) front.aosoa.SpanU32 {
			p.expect(.LBrace, "'{'");
			let mut decls = front.aosoa.ValList<u32>.empty();
			for !p.at(.RBrace) && !p.at(.Eof) {
				let _ = parse_mod.into.top(p, &decls, true);
			}
			p.expect(.RBrace, "'}'");
			let span = p.aosoa.push_u32_span(decls.data[0..decls.len]);
			decls.free_array();
			span
		}

		/// Helper `const_module_block`.
		pub fn block(p *mut Parser, body *mut front.aosoa.ValList<u32>) {
			let loc = p.peek(0).loc;
			let decls = const_mod.body(p);
			let cd = p.aosoa.alloc_cond_decl(loc);
			p.aosoa.mark_cond_block(cd);
			let arm front.aosoa.CondArmId =
				p.aosoa.alloc_cond_arm(front.aosoa.null_id.EXPR, decls, loc);
			let arms [1]u32 = [arm.raw];
			p.aosoa.set_cond_arms(cd, p.aosoa.push_u32_span(arms[..]));
			let _ = body.push(&p.aosoa.arena, p.aosoa.alloc_top_decl(.Conditional, cd.raw).raw);
		}
	}

	/// Executes `top_if`.
	pub fn top_if(p *mut Parser, body *mut front.aosoa.ValList<u32>) bool {
		let loc = p.peek(0).loc;
		let cd = p.aosoa.alloc_cond_decl(loc);
		let mut abuf front.aosoa.ValList<u32>;
		abuf.init();
		for {
			let arm_loc = p.peek(0).loc;
			p.consume();
			let prev_struct_init = p.allow_struct_init;
			p.allow_struct_init = false;
			let cond = p.parse_expr();
			p.allow_struct_init = prev_struct_init;
			let bsp = const_mod.body(p);
			let _ = abuf.push(&p.aosoa.arena, p.aosoa.alloc_cond_arm(cond, bsp, arm_loc).raw);
			if !p.accept(front.token.TokenKind.KwElse) {
				break;
			}
			if !p.at(front.token.TokenKind.KwIf) {
				let else_loc = p.peek(0).loc;
				let esp = const_mod.body(p);
				let _ = abuf.push(
					&p.aosoa.arena,
					p.aosoa.alloc_cond_arm(front.aosoa.null_id.EXPR, esp, else_loc).raw
				);
				break;
			}
		}
		if abuf.len > 0 {
			p.aosoa.set_cond_arms(cd, p.aosoa.push_u32_span(abuf.data[0..abuf.len]));
			abuf.free_array();
		}
		let _ = body.push(
			&p.aosoa.arena,
			p.aosoa.alloc_top_decl(front.aosoa.TopKind.Conditional, cd.raw).raw
		);
		true
	}

	/// Executes `stmt_cb`.
	pub fn stmt_cb(p *mut Parser) front.aosoa.StmtId {
		parse_stmt.stmt(p, false)
	}

	/// Executes `module` (parse module).
	pub fn module(p *mut Parser, out *mut front.aosoa.Module) bool {
		p.parse_block_fn = parse_stmt.block_cb;
		p.parse_stmt_fn = stmt_cb;
		if starts_with_namespace_header(p) {
			let (fa, fal) = p.parse_attributes();
			out.file_attrs = fa;
			out.file_attrs_loc = fal;
			out.mod_loc = p.peek(0).loc;
			p.consume();
			let _ = parse_helper.dotted_path(p, &out.mod_path);
			p.expect(front.token.TokenKind.Semicolon, "';' after mod header");
		}
		let mut dbuf front.aosoa.ValList<u32>;
		dbuf.init();
		for !p.at(front.token.TokenKind.Eof) {
			let _ = into.top(p, &dbuf, false);
		}
		if dbuf.len > 0 {
			out.decls = p.aosoa.push_u32_span(dbuf.data[0..dbuf.len]);
		}
		!front.log.has_error(p.diag)
	}
}

/// Executes `sync_top_level`.
pub fn sync_top_level(p *mut Parser) {
	for !p.at(front.token.TokenKind.Eof) {
		if p.accept(front.token.TokenKind.Semicolon) {
			return;
		}
		if is_top_sync_token(p.peek(0).kind) {
			return;
		}
		p.consume();
	}
}
