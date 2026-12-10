mod middle.sema.validation;
import "front/aosoa.sl";
import "front/log.sl";
import "middle/resolver.sl";
import "middle/symbol.sl";
import "std/err.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/str.sl";

struct ImportTarget {
	imp front.aosoa.ImportDeclId,
	targets front.aosoa.PtrList<middle.resolver.LoadedModule>,
	used bool
}

struct ImportScanCtx {
	aosoa *mut front.aosoa.AoSoAContext,
	entries front.aosoa.ValList<ImportTarget>,
	root_mod_path front.aosoa.SpanU32
}

fn str_ends_with(s []u8, suffix []u8) bool {
	if s.len < suffix.len {
		return false;
	}
	std.str.eq(s[(s.len - suffix.len)..s.len], suffix)
}

mod span {
	pub mod prefix_of {
		pub fn span(
			ctx *front.aosoa.AoSoAContext,
			prefix front.aosoa.SpanU32,
			full front.aosoa.SpanU32
		) bool {
			if prefix.len > full.len {
				return false;
			}
			for let mut i usize = 0; i < (prefix.len cast usize); i += 1 {
				if !std.str.eq(
					ctx.str(.{ raw = ctx.span_get(prefix, i) }),
					ctx.str(.{ raw = ctx.span_get(full, i) })
				) {
					return false;
				}
			}
			true
		}

		pub fn list(
			ctx *front.aosoa.AoSoAContext,
			prefix front.aosoa.SpanU32,
			list *front.aosoa.ValList<[]u8>
		) bool {
			if (prefix.len cast usize) > list.len {
				return false;
			}
			for let mut i usize = 0; i < (prefix.len cast usize); i += 1 {
				if !std.str.eq(ctx.str(.{ raw = ctx.span_get(prefix, i) }), list.data[i]) {
					return false;
				}
			}
			true
		}
	}
}

fn has_lm(
	list *front.aosoa.PtrList<middle.resolver.LoadedModule>,
	lm *mut middle.resolver.LoadedModule
) bool {
	for let mut i usize = 0; i < list.len; i += 1 {
		if list.data[i] == lm {
			return true;
		}
	}
	false
}

fn add_target_recursive(
	mtable *mut middle.resolver.ModuleTable,
	lm ?*mut middle.resolver.LoadedModule,
	out *mut front.aosoa.PtrList<middle.resolver.LoadedModule>
) {
	if lm == null {
		return;
	}
	if has_lm(out, lm) {
		return;
	}
	let _ = out.push(&mtable.aosoa.arena, lm);
	let ctx *front.aosoa.AoSoAContext = mtable.aosoa;
	for let mut i usize = 0; i < (lm.mod_unit.decls.len cast usize); i += 1 {
		let td front.aosoa.TopDeclId = .{ raw = ctx.span_get(lm.mod_unit.decls, i) };
		if td.is_valid() && ctx.top_kind(td) == front.aosoa.TopKind.Import {
			let imp front.aosoa.ImportDeclId = .{ raw = ctx.top_payload(td) };
			if imp.is_valid() && ctx.import_is_pub(imp) {
				collect_import_targets(mtable, lm.path, ctx.import_written_path(imp), out);
			}
		}
	}
}

fn collect_import_targets(
	mtable *mut middle.resolver.ModuleTable,
	from_path []u8,
	wp []u8,
	out *mut front.aosoa.PtrList<middle.resolver.LoadedModule>
) {
	if wp.len == 0 {
		return;
	}
	let mut dir_rel []u8 = "";
	let mut suffix []u8 = "";
	if middle.resolver.ModuleTable.parse_dir_glob(wp, &dir_rel, &suffix) {
		let dir_path []u8 = mtable.resolve_dir_path(from_path, dir_rel);
		if dir_path.len == 0 {
			return;
		}
		let cdir [*]mut u8 = front.aosoa.arena_mem.alloc(
			&mtable.aosoa.arena,
			dir_path.len + 1
		) cast [*]mut u8;
		std.mem.copy(cdir, dir_path.ptr, dir_path.len);
		cdir[dir_path.len] = 0;
		match std.io.dir.open(cdir) {
			.Ok(mut d_handle) => {
				let mut name_buf [512]u8;
				for {
					let mut ent std.io.dir.Entry;
					let code std.err.Code = std.io.dir.next(
						&d_handle,
						(&name_buf[0]) cast [*]mut u8,
						512,
						&ent
					);
					if code != std.err.Code.Success || ent.name_length == 0 {
						break;
					}
					let ename []u8 = name_buf[0..ent.name_length];
					if middle.resolver.ModuleTable.match_dir_entry(&ent, ename, suffix) {
						let full []u8 = middle.resolver.join_path(
							&mtable.aosoa.arena,
							dir_path,
							ename
						);
						add_target_recursive(mtable, mtable.find(full), out);
					}
				}
				let _ = d_handle.close();
			}
			.Err(_) => {}
		}
		return;
	}
	let resolved []u8 = mtable.resolve_import_path(from_path, wp);
	if resolved.len > 0 {
		add_target_recursive(mtable, mtable.find(resolved), out);
	}
}

mod decls {
	pub fn has_name(
		ctx *front.aosoa.AoSoAContext,
		decls front.aosoa.SpanU32,
		name []u8
	) bool {
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = ctx.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let p = ctx.top_payload(td);
			match ctx.top_kind(td) {
				.Mod => {
					let md front.aosoa.ModDeclId = .{ raw = p };
					if md.is_valid()
						&& (std.str.eq(ctx.mod_name(md), name)
							|| has_name(ctx, ctx.mod_body(md), name)) {
						return true;
					}
				}
				.Fn => {
					let fd front.aosoa.FnDeclId = .{ raw = p };
					if fd.is_valid() && std.str.eq(ctx.fn_name(fd), name) {
						return true;
					}
				}
				.Struct => {
					let st front.aosoa.StructDeclId = .{ raw = p };
					if st.is_valid() && std.str.eq(ctx.struct_name(st), name) {
						return true;
					}
				}
				.Union => {
					let un front.aosoa.UnionDeclId = .{ raw = p };
					if un.is_valid() && std.str.eq(ctx.union_name(un), name) {
						return true;
					}
				}
				.Enum => {
					let en front.aosoa.EnumDeclId = .{ raw = p };
					if en.is_valid() && std.str.eq(ctx.enum_name(en), name) {
						return true;
					}
				}
				.TypeBinding => {
					let tb front.aosoa.TypeBindingDeclId = .{ raw = p };
					if tb.is_valid() && std.str.eq(ctx.tb_name(tb), name) {
						return true;
					}
				}
				.Var | .Const => {
					let g front.aosoa.GlobalDeclId = .{ raw = p };
					if g.is_valid() && std.str.eq(ctx.global_name(g), name) {
						return true;
					}
				}
				.Trait => {
					let tr front.aosoa.TraitDeclId = .{ raw = p };
					if tr.is_valid() && std.str.eq(ctx.trait_name(tr), name) {
						return true;
					}
				}
				_ => {}
			}
		}
		false
	}

	pub fn have_member(
		ctx *front.aosoa.AoSoAContext,
		decls front.aosoa.SpanU32,
		member []u8
	) bool {
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = ctx.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let k = ctx.top_kind(td);
			let p = ctx.top_payload(td);
			if k == front.aosoa.TopKind.Mod {
				let md front.aosoa.ModDeclId = .{ raw = p };
				if md.is_valid() && have_member(ctx, ctx.mod_body(md), member) {
					return true;
				}
			} else if k == front.aosoa.TopKind.Impl {
				let im front.aosoa.ImplDeclId = .{ raw = p };
				if im.is_valid() {
					let methods = ctx.impl_methods(im);
					for let mut j usize = 0; j < (methods.len cast usize); j += 1 {
						let m front.aosoa.FnDeclId = .{ raw = ctx.span_get(methods, j) };
						if m.is_valid() && std.str.eq(ctx.fn_name(m), member) {
							return true;
						}
					}
					let consts = ctx.impl_consts(im);
					for let mut j usize = 0; j < (consts.len cast usize); j += 1 {
						let c front.aosoa.GlobalDeclId = .{ raw = ctx.span_get(consts, j) };
						if c.is_valid() && std.str.eq(ctx.global_name(c), member) {
							return true;
						}
					}
				}
			}
		}
		false
	}

	pub fn in_submod(
		ctx *front.aosoa.AoSoAContext,
		decls front.aosoa.SpanU32,
		mod_path *front.aosoa.ValList<[]u8>,
		depth usize,
		name []u8
	) bool {
		if depth >= mod_path.len {
			return has_name(ctx, decls, name);
		}
		let seg []u8 = mod_path.data[depth];
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = ctx.span_get(decls, i) };
			if td.is_valid() && ctx.top_kind(td) == front.aosoa.TopKind.Mod {
				let md front.aosoa.ModDeclId = .{ raw = ctx.top_payload(td) };
				if md.is_valid() && std.str.eq(ctx.mod_name(md), seg)
					&& in_submod(ctx, ctx.mod_body(md), mod_path, depth + 1, name) {
					return true;
				}
			}
		}
		false
	}
}

mod mark {
	pub fn path(ctx *mut ImportScanCtx, path *front.aosoa.ValList<[]u8>) {
		if path.len == 0 {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
		for let mut ei usize = 0; ei < ctx.entries.len; ei += 1 {
			if ctx.entries.data[ei].used {
				continue;
			}
			let targets *front.aosoa.PtrList<middle.resolver.LoadedModule> =
				&ctx.entries.data[ei].targets;
			for let mut ti usize = 0; ti < targets.len; ti += 1 {
				let lm *middle.resolver.LoadedModule = targets.data[ti];
				let ns = lm.mod_unit.mod_path;
				if path.len > (ns.len cast usize) && ns.len > 0 {
					let mut prefix_ok = true;
					for let mut k usize = 0; k < (ns.len cast usize); k += 1 {
						if !std.str.eq(path.data[k], a.str(.{ raw = a.span_get(ns, k) })) {
							prefix_ok = false;
							break;
						}
					}
					if prefix_ok && decls.has_name(
						a,
						lm.mod_unit.decls,
						path.data[ns.len cast usize]
					) {
						ctx.entries.data[ei].used = true;
						break;
					}
				} else if ns.len == 0 && decls.has_name(a, lm.mod_unit.decls, path.data[0]) {
					ctx.entries.data[ei].used = true;
					break;
				} else if path.len == 1 && span.prefix_of.span(a, ns, ctx.root_mod_path)
					&& decls.has_name(a, lm.mod_unit.decls, path.data[0]) {
					ctx.entries.data[ei].used = true;
					break;
				}
			}
		}
	}

	pub fn span_path(ctx *mut ImportScanCtx, sp front.aosoa.SpanU32) {
		if sp.len == 0 {
			return;
		}
		let mut buf front.aosoa.ValList<[]u8>;
		buf.init();
		for let mut i usize = 0; i < (sp.len cast usize); i += 1 {
			let _ = buf.push(&ctx.aosoa.arena, ctx.aosoa.str(.{ raw = ctx.aosoa.span_get(sp, i) }));
		}
		path(ctx, &buf);
	}

	pub fn member_name(ctx *mut ImportScanCtx, member []u8) {
		if member.len == 0 {
			return;
		}
		for let mut ei usize = 0; ei < ctx.entries.len; ei += 1 {
			if ctx.entries.data[ei].used {
				continue;
			}
			let targets *front.aosoa.PtrList<middle.resolver.LoadedModule> =
				&ctx.entries.data[ei].targets;
			for let mut ti usize = 0; ti < targets.len; ti += 1 {
				let lm *middle.resolver.LoadedModule = targets.data[ti];
				if decls.have_member(ctx.aosoa, lm.mod_unit.decls, member) {
					ctx.entries.data[ei].used = true;
					break;
				}
			}
		}
	}
}

fn flatten_member_chain(
	a *mut front.aosoa.AoSoAContext,
	e front.aosoa.ExprId,
	out *mut front.aosoa.ValList<[]u8>
) bool {
	if e.is_null() {
		return false;
	}
	if a.expr_kind(e) == front.aosoa.ExprKind.Ident {
		let path = a.expr_path(e);
		for let mut i usize = 0; i < (path.len cast usize); i += 1 {
			let _ = out.push(&a.arena, a.str(.{ raw = a.span_get(path, i) }));
		}
		return out.len > 0;
	}
	if a.expr_kind(e) == front.aosoa.ExprKind.Member {
		let lhs = a.expr_lhs(e);
		let mem []u8 = a.expr_member(e);
		if lhs.is_valid() && mem.len > 0 {
			if flatten_member_chain(a, lhs, out) {
				let _ = out.push(&a.arena, mem);
				return true;
			}
		}
	}
	false
}

mod scan {
	pub mod generic {
		pub fn params(ctx *mut ImportScanCtx, gps front.aosoa.SpanU32) {
			let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
			for let mut i usize = 0; i < (gps.len cast usize); i += 1 {
				let gp front.aosoa.GenericParamId = .{ raw = a.span_get(gps, i) };
				type_ref(ctx, a.gparam_const_type(gp));
				let tbs = a.gparam_trait_bounds(gp);
				for let mut j usize = 0; j < (tbs.len cast usize); j += 1 {
					type_ref(ctx, .{ raw = a.span_get(tbs, j) });
				}
			}
		}

		pub fn args(ctx *mut ImportScanCtx, args front.aosoa.SpanU32) {
			let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
			for let mut i usize = 0; i < (args.len cast usize); i += 1 {
				let arg front.aosoa.GenericArgId = .{ raw = a.span_get(args, i) };
				type_ref(ctx, a.garg_ty(arg));
				expr(ctx, a.garg_value(arg));
			}
		}
	}

	pub fn type_ref(ctx *mut ImportScanCtx, tr front.aosoa.TypeRefId) {
		if tr.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
		let k = a.typeref_kind(tr);
		if k == front.aosoa.TypeRefKind.Named {
			mark.span_path(ctx, a.typeref_path(tr));
			generic.args(ctx, a.typeref_generic_args(tr));
		} else if k == front.aosoa.TypeRefKind.Pointer || k == front.aosoa.TypeRefKind.Slice {
			type_ref(ctx, a.typeref_base(tr));
		} else if k == front.aosoa.TypeRefKind.Array {
			type_ref(ctx, a.typeref_base(tr));
			expr(ctx, a.typeref_array_len_expr(tr));
		} else if k == front.aosoa.TypeRefKind.Function {
			let fparams = a.typeref_fn_params(tr);
			for let mut i usize = 0; i < (fparams.len cast usize); i += 1 {
				type_ref(ctx, .{ raw = a.span_get(fparams, i) });
			}
			type_ref(ctx, a.typeref_fn_ret(tr));
		} else if k == front.aosoa.TypeRefKind.TypeOf
			|| k == front.aosoa.TypeRefKind.SizedPrim {
			expr(ctx, a.typeref_typeof_expr(tr));
		}
	}

	pub fn expr(ctx *mut ImportScanCtx, e front.aosoa.ExprId) {
		if e.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
		let k = a.expr_kind(e);
		if k == front.aosoa.ExprKind.Ident {
			mark.span_path(ctx, a.expr_path(e));
		} else if k == front.aosoa.ExprKind.Member {
			let mut chain front.aosoa.ValList<[]u8> = front.aosoa.ValList<[]u8>.empty();
			if flatten_member_chain(a, e, &chain) {
				mark.path(ctx, &chain);
			}
			let mem []u8 = a.expr_member(e);
			if mem.len > 0 {
				mark.member_name(ctx, mem);
			}
		}
		match k {
			.Unary => expr(ctx, a.expr_rhs(e)),
			.Binary | .Assign => {
				expr(ctx, a.expr_lhs(e));
				expr(ctx, a.expr_rhs(e));
			}
			.If | .Match | .Block => stmt(ctx, a.expr_block(e)),
			.Index | .Slice => {
				expr(ctx, a.expr_lhs(e));
				expr(ctx, a.expr_rhs(e));
				expr(ctx, a.expr_index_low(e));
			}
			.Call | .StructLit | .ArrayLit | .VariantInit
				| .AtomicLoad | .AtomicStore | .AtomicSwap | .AtomicCas | .AtomicCasWeak
				| .AtomicFetchAdd | .AtomicFetchSub | .AtomicFetchAnd | .AtomicFetchOr
				| .AtomicFetchXor | .AtomicFence => {
				expr(ctx, a.expr_lhs(e));
				let args = a.expr_args(e);
				for let mut i usize = 0; i < (args.len cast usize); i += 1 {
					expr(ctx, .{ raw = a.span_get(args, i) });
				}
				generic.args(ctx, a.expr_generic_args(e));
			}
			.Ident => generic.args(ctx, a.expr_generic_args(e)),
			.Member | .Mutcast | .AddrOf | .Deref => expr(ctx, a.expr_lhs(e)),
			.Cast => {
				expr(ctx, a.expr_lhs(e));
				type_ref(ctx, a.expr_cast_type(e));
			}
			.TypeValue => {
				type_ref(ctx, a.expr_layout_type(e));
			}
			.Sizeof | .Alignof | .Bitsof | .Offsetof | .NameOfType | .NameOfTag | .LenOf
				| .ModEntry | .ModDecl | .FnParams | .FnRet => {
				expr(ctx, a.expr_lhs(e));
			}
			.VaArg => {
				expr(ctx, a.expr_lhs(e));
				type_ref(ctx, a.expr_va_arg_ty(e));
			}
			_ => {}
		}
	}

	pub fn stmt(ctx *mut ImportScanCtx, s front.aosoa.StmtId) {
		if s.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
		match a.stmt_kind(s) {
			.Block => {
				let body = a.stmt_body(s);
				for let mut i usize = 0; i < (body.len cast usize); i += 1 {
					stmt(ctx, .{ raw = a.span_get(body, i) });
				}
				expr(ctx, a.stmt_tail_expr(s));
			}
			.ExprStmt => expr(ctx, a.stmt_expr(s)),
			.VarDecl | .ConstDecl => {
				let vars = a.stmt_vars(s);
				for let mut i usize = 0; i < (vars.len cast usize); i += 1 {
					let vid front.aosoa.VarDeclId = .{ raw = a.span_get(vars, i) };
					type_ref(ctx, a.var_ty(vid));
					expr(ctx, a.var_init(vid));
				}
			}
			.If => {
				expr(ctx, a.stmt_cond(s));
				stmt(ctx, a.stmt_then_block(s));
				stmt(ctx, a.stmt_else_block(s));
			}
			.For => {
				let fis = a.stmt_for_inits(s);
				for let mut i usize = 0; i < (fis.len cast usize); i += 1 {
					stmt(ctx, .{ raw = a.span_get(fis, i) });
				}
				expr(ctx, a.stmt_for_cond(s));
				let fss = a.stmt_for_steps(s);
				for let mut i usize = 0; i < (fss.len cast usize); i += 1 {
					expr(ctx, .{ raw = a.span_get(fss, i) });
				}
				stmt(ctx, a.stmt_loop_body(s));
			}
			.Match => {
				expr(ctx, a.stmt_scrutinee(s));
				let arms = a.stmt_arms(s);
				for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
					let arm front.aosoa.MatchArmId = .{ raw = a.span_get(arms, i) };
					let pats = a.match_arm_patterns(arm);
					for let mut pi usize = 0; pi < (pats.len cast usize); pi += 1 {
						let pat front.aosoa.MatchPatternId = .{ raw = a.span_get(pats, pi) };
						expr(ctx, a.match_pat_expr(pat));
					}
					stmt(ctx, a.match_arm_body(arm));
				}
			}
			.Return | .Yield => expr(ctx, a.stmt_ret_val(s)),
			.Defer => stmt(ctx, a.stmt_defer_body(s)),
			.Asm => {
				let outs = a.stmt_asm_outputs(s);
				for let mut i usize = 0; i < (outs.len cast usize); i += 1 {
					expr(ctx, a.asm_op_expr(.{ raw = a.span_get(outs, i) }));
				}
				let ins = a.stmt_asm_inputs(s);
				for let mut i usize = 0; i < (ins.len cast usize); i += 1 {
					expr(ctx, a.asm_op_expr(.{ raw = a.span_get(ins, i) }));
				}
			}
			_ => {}
		}
	}

	pub fn fn_decl(ctx *mut ImportScanCtx, fd front.aosoa.FnDeclId) {
		if fd.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
		let params = a.fn_params(fd);
		for let mut i usize = 0; i < (params.len cast usize); i += 1 {
			let pid front.aosoa.ParamId = .{ raw = a.span_get(params, i) };
			type_ref(ctx, a.param_ty(pid));
		}
		type_ref(ctx, a.fn_ret(fd));
		generic.params(ctx, a.fn_generic_params(fd));
		stmt(ctx, a.fn_body(fd));
	}

	pub fn all_decls(ctx *mut ImportScanCtx, decls front.aosoa.SpanU32) {
		let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let p = a.top_payload(td);
			match a.top_kind(td) {
				.Mod => {
					let md front.aosoa.ModDeclId = .{ raw = p };
					if md.is_valid() {
						all_decls(ctx, a.mod_body(md));
					}
				}
				.Fn => fn_decl(ctx, .{ raw = p }),
				.Struct => {
					let st front.aosoa.StructDeclId = .{ raw = p };
					if st.is_valid() {
						let fcnt = a.struct_field_count(st);
						for let mut j usize = 0; j < (fcnt cast usize); j += 1 {
							type_ref(ctx, a.struct_field_type(st, j));
						}
						generic.params(ctx, a.struct_generic_params(st));
					}
				}
				.Union => {
					let un front.aosoa.UnionDeclId = .{ raw = p };
					if un.is_valid() {
						let fcnt = a.union_field_count(un);
						for let mut j usize = 0; j < (fcnt cast usize); j += 1 {
							type_ref(ctx, a.union_field_type(un, j));
						}
						generic.params(ctx, a.union_generic_params(un));
					}
				}
				.TypeBinding => {
					let tb front.aosoa.TypeBindingDeclId = .{ raw = p };
					if tb.is_valid() {
						type_ref(ctx, a.tb_target(tb));
						generic.params(ctx, a.tb_generic_params(tb));
					}
				}
				.Var | .Const => {
					let g front.aosoa.GlobalDeclId = .{ raw = p };
					if g.is_valid() {
						type_ref(ctx, a.global_ty(g));
						expr(ctx, a.global_init(g));
					}
				}
				.Enum => {
					let en front.aosoa.EnumDeclId = .{ raw = p };
					if en.is_valid() {
						type_ref(ctx, a.enum_backing(en));
						let mems = a.enum_members(en);
						for let mut j usize = 0; j < (mems.len cast usize); j += 1 {
							let m front.aosoa.EnumMemberId = .{ raw = a.span_get(mems, j) };
							expr(ctx, a.enum_member_value(m));
						}
						generic.params(ctx, a.enum_generic_params(en));
					}
				}
				.Trait => {
					let tr front.aosoa.TraitDeclId = .{ raw = p };
					if tr.is_valid() {
						let methods = a.trait_methods(tr);
						for let mut j usize = 0; j < (methods.len cast usize); j += 1 {
							fn_decl(ctx, .{ raw = a.span_get(methods, j) });
						}
					}
				}
				.Impl => {
					let im front.aosoa.ImplDeclId = .{ raw = p };
					if im.is_valid() {
						let tp = a.impl_trait_path(im);
						if tp.len > 0 {
							mark.span_path(ctx, tp);
						}
						type_ref(ctx, a.impl_target_type(im));
						generic.params(ctx, a.impl_generic_params(im));
						let consts = a.impl_consts(im);
						for let mut j usize = 0; j < (consts.len cast usize); j += 1 {
							let c front.aosoa.GlobalDeclId = .{ raw = a.span_get(consts, j) };
							if c.is_valid() {
								type_ref(ctx, a.global_ty(c));
								expr(ctx, a.global_init(c));
							}
						}
						let methods = a.impl_methods(im);
						for let mut j usize = 0; j < (methods.len cast usize); j += 1 {
							fn_decl(ctx, .{ raw = a.span_get(methods, j) });
						}
					}
				}
				_ => {}
			}
		}
	}
}

impl SemaContext {
	/// Warns on private imports in `root_lm` whose symbols are never referenced.
	pub fn check_unused_imports(
		self *SemaContext,
		mtable *mut middle.resolver.ModuleTable,
		root_lm *middle.resolver.LoadedModule
	) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let mut ctx ImportScanCtx = .{
			aosoa = a,
			entries = front.aosoa.ValList<ImportTarget>.empty(),
			root_mod_path = root_lm.mod_unit.mod_path
		};
		for let mut i usize = 0; i < (root_lm.mod_unit.decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(root_lm.mod_unit.decls, i) };
			if td.is_valid() && a.top_kind(td) == front.aosoa.TopKind.Import {
				let imp front.aosoa.ImportDeclId = .{ raw = a.top_payload(td) };
				if imp.is_valid() && !a.import_is_pub(imp) {
					let mut entry ImportTarget = .{
						imp = imp,
						targets = front.aosoa.PtrList<middle.resolver.LoadedModule>.empty(),
						used = false
					};
					collect_import_targets(
						mtable,
						root_lm.path,
						a.import_written_path(imp),
						&entry.targets
					);
					let _ = ctx.entries.push(&self.aosoa.arena, entry);
				}
			}
		}
		if ctx.entries.len == 0 {
			return;
		}
		for let mut si usize = 0; si < self.imported_syms.len; si += 1 {
			let sym *middle.symbol.Symbol = self.imported_syms.data[si].sym;
			if sym.used {
				for let mut ei usize = 0; ei < ctx.entries.len; ei += 1 {
					if ctx.entries.data[ei].used {
						continue;
					}
					let targets *front.aosoa.PtrList<middle.resolver.LoadedModule> =
						&ctx.entries.data[ei].targets;
					for let mut ti usize = 0; ti < targets.len; ti += 1 {
						let lm *middle.resolver.LoadedModule = targets.data[ti];
						let sym_mp *front.aosoa.ValList<[]u8> =
							&self.imported_syms.data[si].mod_path;
						if span.prefix_of.list(a, lm.mod_unit.mod_path, sym_mp)
							&& decls.in_submod(
								a,
								lm.mod_unit.decls,
								sym_mp,
								lm.mod_unit.mod_path.len cast usize,
								sym.simple
							) {
							ctx.entries.data[ei].used = true;
							break;
						}
					}
				}
			}
		}
		scan.all_decls(&ctx, root_lm.mod_unit.decls);
		for let mut ei usize = 0; ei < ctx.entries.len; ei += 1 {
			if !ctx.entries.data[ei].used {
				front.log.report(
					self.diag,
					front.log.Level.Warning,
					a.import_loc(ctx.entries.data[ei].imp),
					"unused import",
					front.log.DiagCode.WarningGeneral
				);
			}
		}
	}
}
