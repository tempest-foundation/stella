mod middle.sema.bounds_check;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "middle/resolver.sl";
import "middle/sema/bounds/checker.sl";
import "middle/sema/bounds/domains.sl";
import "middle/sema/bounds/env.sl";
import "middle/sema/bounds/octagon.sl";
import "middle/sema/validation.sl";
import "middle/symbol.sl";
import "middle/types.sl";
import "std/str.sl";

/// `FnEntry` data structure.
pub struct FnEntry {
	/// Body checked for this function or generic specialization.
	pub body front.aosoa.StmtId,
	/// Identifies a generic specialization sharing the same declaration.
	pub specialization ?*middle.symbol.Symbol,
	/// `fn_d` field.
	pub fn_d front.aosoa.FnDeclId,
	/// `param_tys` field.
	pub param_tys [*]*mut middle.types.StType,
	/// `num_params` field.
	pub num_params usize,
	/// `ret_ty` field.
	pub ret_ty ?*mut middle.types.StType,
	/// `param_ivs` field.
	pub param_ivs [*]mut middle.sema.bounds.domains.Interval,
	/// `param_kbs` field.
	pub param_kbs [*]mut middle.sema.bounds.domains.KnownBits,
	/// `ret_iv` field.
	pub ret_iv middle.sema.bounds.domains.Interval,
	/// `ret_kb` field.
	pub ret_kb middle.sema.bounds.domains.KnownBits,
	/// `has_ret` field.
	pub has_ret bool,
	/// `preconds` field.
	pub preconds front.aosoa.ValList<middle.sema.bounds.checker.SymPrecond>,
	/// `layout` field.
	pub layout middle.sema.bounds.env.FnLayout,
	/// `has_layout` field.
	pub has_layout bool,
	/// `has_internal_caller` field.
	pub has_internal_caller bool,
	/// `is_external_entry` field.
	pub is_external_entry bool,
	/// `analyzed` field.
	pub analyzed bool,
	/// `dirty` field.
	pub dirty bool,
	/// `saw_ub` field.
	pub saw_ub bool,
	/// `callers` field.
	pub callers front.aosoa.ValList<usize>
}

/// `BoundsDriver` data structure.
pub struct BoundsDriver {
	/// `sema` field.
	pub sema *mut middle.sema.validation.SemaContext,
	/// `slab_arena` field.
	pub slab_arena middle.sema.bounds.octagon.EnvArena,
	/// `fns` field.
	pub fns front.aosoa.ValList<FnEntry>,
	/// `fn_buckets` field.
	pub fn_buckets ?[*]mut isize,
	/// `fn_bucket_cap` field.
	pub fn_bucket_cap usize,
	/// `separate_tu` field.
	pub separate_tu bool,
	/// `cur_fn_idx` field.
	pub cur_fn_idx isize,
	/// `cur_emit_errors` field.
	pub cur_emit_errors bool,
	/// `cur_saw_ub` field.
	pub cur_saw_ub bool
}

fn hash_fn_id(id front.aosoa.FnDeclId) usize {
	let v = id.raw cast usize;
	((v >> 2) ^ (v << 7)) *% 11400714819323198485
}

fn rebuild_fn_map(drv *mut BoundsDriver) {
	let mut cap usize = 1024;
	for cap < drv.fns.len * 2 {
		cap *= 2;
	}
	let raw *mut u8 = front.aosoa.arena_mem.alloc(&drv.sema.aosoa.arena, cap * @of.size(isize));
	let buckets [*]mut isize = raw cast [*]mut isize;
	for let mut i usize = 0; i < cap; i += 1 {
		buckets[i] = -1;
	}
	let mask = cap - 1;
	for let mut i usize = 0; i < drv.fns.len; i += 1 {
		let mut slot usize = hash_fn_id(drv.fns.data[i].fn_d) & mask;
		for buckets[slot] >= 0 {
			slot = (slot + 1) & mask;
		}
		buckets[slot] = i cast isize;
	}
	drv.fn_buckets = buckets;
	drv.fn_bucket_cap = cap;
}

fn has_fn_attr(
	a *front.aosoa.AoSoAContext,
	attrs front.aosoa.SpanU32,
	name []u8
) bool {
	for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
		let attr front.aosoa.AttrId = .{ raw = a.span_get(attrs, i) };
		if !a.attr_negated(attr) && std.str.eq(a.attr_name(attr), name) {
			return true;
		}
	}
	false
}

mod find {
	pub mod entry {
		pub fn fn_item(drv *BoundsDriver, fn_d front.aosoa.FnDeclId) isize {
		if fn_d.is_null() {
			return -1;
		}
		let fb ?[*]mut isize = drv.fn_buckets;
		if fb != null && drv.fn_bucket_cap > 0 {
			let mask = drv.fn_bucket_cap - 1;
			let mut slot usize = hash_fn_id(fn_d) & mask;
			for {
				let idx = fb[slot];
				if idx < 0 {
					return -1;
				}
				if drv.fns.data[idx cast usize].fn_d.eq(fn_d) {
					return idx;
				}
				slot = (slot + 1) & mask;
			}
		}
		for let mut i usize = 0; i < drv.fns.len; i += 1 {
			if drv.fns.data[i].fn_d.eq(fn_d) {
				return i cast isize;
			}
		}
		-1
	}

		pub fn symbol(drv *BoundsDriver, sym *middle.symbol.Symbol) isize {
		let a *front.aosoa.AoSoAContext = drv.sema.aosoa;
		if a.fn_generic_params(sym.fn_decl).len == 0 {
			return fn_item(drv, sym.fn_decl);
		}
		for let mut i usize = 0; i < drv.fns.len; i += 1 {
			if drv.fns.data[i].specialization == (sym cast ?*middle.symbol.Symbol) {
				return i cast isize;
			}
		}
		-1
	}
	}
}

mod add {
	pub fn fn_entry(
		drv *mut BoundsDriver,
		fn_d front.aosoa.FnDeclId,
		sym ?*middle.symbol.Symbol,
		body front.aosoa.StmtId
	) {
		let a *front.aosoa.AoSoAContext = drv.sema.aosoa;
		if fn_d.is_null() || a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXTERN)
			|| body.is_null() || a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.MACRO) {
			return;
		}
		let is_generic = a.fn_generic_params(fn_d).len > 0;
		if is_generic && sym == null {
			return;
		}
		if !is_generic && find.entry.fn_item(drv, fn_d) >= 0 {
			return;
		}

		let fparams = a.fn_params(fn_d);
		let nparams = fparams.len cast usize;
		let alloc_n usize = if nparams > 0 { nparams } else { 1 };
		let raw *mut u8 = front.aosoa.arena_mem.alloc(
			&drv.sema.aosoa.arena,
			alloc_n * @of.size(usize)
		);
		let ptys [*]mut *mut middle.types.StType = raw cast [*]mut *mut middle.types.StType;
		let iraw *mut u8 = front.aosoa.arena_mem.alloc(
			&drv.sema.aosoa.arena,
			alloc_n * @of.size(middle.sema.bounds.domains.Interval)
		);
		let kraw *mut u8 = front.aosoa.arena_mem.alloc(
			&drv.sema.aosoa.arena,
			alloc_n * @of.size(middle.sema.bounds.domains.KnownBits)
		);
		let pivs [*]mut middle.sema.bounds.domains.Interval =
			iraw cast [*]mut middle.sema.bounds.domains.Interval;
		let pkbs [*]mut middle.sema.bounds.domains.KnownBits =
			kraw cast [*]mut middle.sema.bounds.domains.KnownBits;
		for let mut i usize = 0; i < nparams; i += 1 {
			ptys[i] = drv.sema.tx.unit_t;
			pivs[i] = middle.sema.bounds.domains.interval.empty();
			pkbs[i] = middle.sema.bounds.domains.kb.empty();
		}
		let mut ret_ty ?*mut middle.types.StType = null;
		if sym != null {
			let sty ?*mut middle.types.StType = sym.ty;
			if sty != null {
				let fty *mut middle.types.StType = middle.types.underlying(sty);
				if fty.kind == middle.types.TypeKind.Function {
					ret_ty = fty.return_type();
					for let mut i usize = 0; i < nparams && i < fty.fn_params.len; i += 1 {
						ptys[i] = fty.fn_params.data[i];
					}
				}
			}
		}
		for let mut i usize = 0; i < nparams; i += 1 {
			let prm front.aosoa.ParamId = .{ raw = a.span_get(fparams, i) };
			let pty = a.param_ty(prm);
			if ptys[i] == drv.sema.tx.unit_t && pty.is_valid() {
				ptys[i] = drv.sema.resolve_type(pty);
			}
		}
		let fret = a.fn_ret(fn_d);
		if ret_ty == null && fret.is_valid() {
			ret_ty = drv.sema.resolve_type(fret);
		}

		let is_exp bool = a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXPORT)
			|| (drv.separate_tu && a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.PUB));

		let _ = drv.fns.push(&drv.sema.aosoa.arena, .{
			fn_d = fn_d,
			body = body,
			specialization = if is_generic { sym } else { null },
			param_tys = ptys cast [*]*mut middle.types.StType,
			num_params = nparams,
			ret_ty = ret_ty,
			param_ivs = pivs,
			param_kbs = pkbs,
			ret_iv = middle.sema.bounds.domains.interval.empty(),
			ret_kb = middle.sema.bounds.domains.kb.empty(),
			has_ret = false,
			preconds = front.aosoa.ValList<middle.sema.bounds.checker.SymPrecond>.empty(),
			layout = .{
				vars = front.aosoa.ValList<middle.sema.bounds.env.VarDesc>.empty(),
				escaped = front.aosoa.ValList<[]u8>.empty(),
				thresholds = front.aosoa.ValList<middle.sema.bounds.domains.BigInt>.empty(),
				packs = front.aosoa.ValList<middle.sema.bounds.env.PackDesc>.empty(),
				uf_parent = front.aosoa.ValList<usize>.empty(),
				uf_size = front.aosoa.ValList<usize>.empty()
			},
			has_layout = false,
			has_internal_caller = false,
			is_external_entry = is_exp,
			analyzed = false,
			dirty = false,
			saw_ub = false,
			callers = front.aosoa.ValList<usize>.empty()
		});
	}

	pub fn caller_edge(drv *mut BoundsDriver, callee_idx usize, caller_idx usize) {
		let fe *mut FnEntry = &drv.fns.data[callee_idx];
		fe.has_internal_caller = true;
		for let mut i usize = 0; i < fe.callers.len; i += 1 {
			if fe.callers.data[i] == caller_idx {
				return;
			}
		}
		let _ = fe.callers.push(&drv.sema.aosoa.arena, caller_idx);
	}
}

fn collect_fns_in_decls(
	drv *mut BoundsDriver,
	decls front.aosoa.SpanU32,
	mod_path *front.aosoa.ValList<[]u8>
) {
	if decls.len == 0 {
		return;
	}
	let a *front.aosoa.AoSoAContext = drv.sema.aosoa;
	let prev_mod ?*front.aosoa.ValList<[]u8> = drv.sema.current_mod_path;
	drv.sema.current_mod_path = if mod_path.len > 0 {
		mod_path cast ?*front.aosoa.ValList<[]u8>
	} else {
		null
	};
	for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
		let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
		if td.is_null() {
			continue;
		}
		let tk = a.top_kind(td);
		if tk == front.aosoa.TopKind.Mod && a.top_payload(td) != 0 {
			let md front.aosoa.ModDeclId = .{ raw = a.top_payload(td) };
			let mut child front.aosoa.ValList<[]u8> =
				middle.sema.validation.SemaContext.make_child_mod_path(
					&drv.sema.aosoa.arena,
					mod_path,
					a.mod_name(md)
				);
			collect_fns_in_decls(drv, a.mod_body(md), &child);
		} else if tk == front.aosoa.TopKind.Fn && a.top_payload(td) != 0 {
			let fd front.aosoa.FnDeclId = .{ raw = a.top_payload(td) };
			if a.fn_generic_params(fd).len == 0 {
				add.fn_entry(drv, fd, null, a.fn_body(fd));
			}
		} else if tk == front.aosoa.TopKind.Impl && a.top_payload(td) != 0 {
			let imp front.aosoa.ImplDeclId = .{ raw = a.top_payload(td) };
			if a.impl_generic_params(imp).len == 0 {
				let prev_self ?*mut middle.types.StType = drv.sema.current_self_ty;
				let tty = a.impl_target_type(imp);
				if tty.is_valid() {
					drv.sema.current_self_ty = drv.sema.resolve_type(tty);
				}
				let methods = a.impl_methods(imp);
				for let mut j usize = 0; j < (methods.len cast usize); j += 1 {
					let md front.aosoa.FnDeclId = .{ raw = a.span_get(methods, j) };
					if md.is_valid() && a.fn_generic_params(md).len == 0 {
						add.fn_entry(drv, md, null, a.fn_body(md));
					}
				}
				drv.sema.current_self_ty = prev_self;
			}
		}
	}
	drv.sema.current_mod_path = prev_mod;
}

fn resolve_callee_entry(drv *BoundsDriver, e front.aosoa.ExprId) isize {
	if e.is_null() {
		return -1;
	}
	let a *front.aosoa.AoSoAContext = drv.sema.aosoa;
	let sym ?*opaque = a.expr_sema_sym(e);
	if sym != null {
		let callee = sym cast *middle.symbol.Symbol;
		if callee.kind == .Fn {
			return find.entry.symbol(drv, callee);
		}
	}
	let lhs = a.expr_lhs(e);
	if lhs.is_valid() {
		let sym ?*opaque = a.expr_sema_sym(lhs);
		if sym != null {
			let callee = sym cast *middle.symbol.Symbol;
			if callee.kind == .Fn {
				return find.entry.symbol(drv, callee);
			}
		}
	}
	-1
}

mod scan {
	pub mod calls {
		pub fn expr(
		drv *mut BoundsDriver,
		caller_idx usize,
		e front.aosoa.ExprId,
		is_call_target bool
	) {
		if e.is_null() {
			return;
		}
		let a *front.aosoa.AoSoAContext = drv.sema.aosoa;
		let lhs = a.expr_lhs(e);
		let rhs = a.expr_rhs(e);
		match a.expr_kind(e) {
			.Call => {
				let idx = resolve_callee_entry(drv, e);
				if idx >= 0 {
					add.caller_edge(drv, idx cast usize, caller_idx);
				}
				expr(drv, caller_idx, lhs, true);
				let args = a.expr_args(e);
				for let mut i usize = 0; i < (args.len cast usize); i += 1 {
					expr(drv, caller_idx, .{ raw = a.span_get(args, i) }, false);
				}
			}
			.Ident => {
				let ssym ?*opaque = a.expr_sema_sym(e);
				if !is_call_target && ssym != null {
					let s = ssym cast *middle.symbol.Symbol;
					if s.kind == middle.symbol.SymKind.Fn && s.fn_decl.is_valid() {
						let idx = find.entry.symbol(drv, s);
						if idx >= 0 {
							drv.fns.data[idx cast usize].is_external_entry = true;
						}
					}
				}
			}
			.Member => {
				let ssym ?*opaque = a.expr_sema_sym(e);
				if !is_call_target && ssym != null {
					let s = ssym cast *middle.symbol.Symbol;
					if s.kind == middle.symbol.SymKind.Fn && s.fn_decl.is_valid() {
						let idx = find.entry.symbol(drv, s);
						if idx >= 0 {
							drv.fns.data[idx cast usize].is_external_entry = true;
						}
					}
				}
				expr(drv, caller_idx, lhs, false);
			}
			.Unary => {
				expr(drv, caller_idx, rhs, false);
			}
			.Cast | .Mutcast | .Deref | .AddrOf => {
				expr(drv, caller_idx, lhs, false);
			}
			.Binary | .Assign => {
				expr(drv, caller_idx, lhs, false);
				expr(drv, caller_idx, rhs, false);
			}
			.If | .Block | .Match => stmt(drv, caller_idx, a.expr_block(e)),
			.Index | .Slice => {
				expr(drv, caller_idx, lhs, false);
				expr(drv, caller_idx, rhs, false);
				expr(drv, caller_idx, a.expr_index_low(e), false);
			}
			.StructLit | .ArrayLit | .VariantInit => {
				let args = a.expr_args(e);
				for let mut i usize = 0; i < (args.len cast usize); i += 1 {
					expr(drv, caller_idx, .{ raw = a.span_get(args, i) }, false);
				}
			}
			_ => {}
		}
	}

		pub fn stmt(drv *mut BoundsDriver, caller_idx usize, s front.aosoa.StmtId) {
		if s.is_null() {
			return;
		}
		let a *front.aosoa.AoSoAContext = drv.sema.aosoa;
		if a.stmt_expands(s) {
			stmt(drv, caller_idx, a.expansion(s));
			return;
		}
		match a.stmt_kind(s) {
			.Block => {
				let body = a.stmt_body(s);
				for let mut i usize = 0; i < (body.len cast usize); i += 1 {
					stmt(drv, caller_idx, .{ raw = a.span_get(body, i) });
				}
				expr(drv, caller_idx, a.stmt_tail_expr(s), false);
			}
			.ExprStmt => expr(drv, caller_idx, a.stmt_expr(s), false),
			.VarDecl | .ConstDecl => {
				let vars = a.stmt_vars(s);
				for let mut i usize = 0; i < (vars.len cast usize); i += 1 {
					let v front.aosoa.VarDeclId = .{ raw = a.span_get(vars, i) };
					expr(drv, caller_idx, a.var_init(v), false);
				}
			}
			.If => {
				expr(drv, caller_idx, a.stmt_cond(s), false);
				stmt(drv, caller_idx, a.stmt_then_block(s));
				stmt(drv, caller_idx, a.stmt_else_block(s));
			}
			.For => {
				let fis = a.stmt_for_inits(s);
				for let mut i usize = 0; i < (fis.len cast usize); i += 1 {
					stmt(drv, caller_idx, .{ raw = a.span_get(fis, i) });
				}
				expr(drv, caller_idx, a.stmt_for_cond(s), false);
				let fss = a.stmt_for_steps(s);
				for let mut i usize = 0; i < (fss.len cast usize); i += 1 {
					expr(drv, caller_idx, .{ raw = a.span_get(fss, i) }, false);
				}
				stmt(drv, caller_idx, a.stmt_loop_body(s));
			}
			.Match => {
				expr(drv, caller_idx, a.stmt_scrutinee(s), false);
				let arms = a.stmt_arms(s);
				for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
					let arm front.aosoa.MatchArmId = .{ raw = a.span_get(arms, i) };
					stmt(drv, caller_idx, a.match_arm_body(arm));
				}
			}
			.Return | .Yield => expr(drv, caller_idx, a.stmt_ret_val(s), false),
			.Defer => stmt(drv, caller_idx, a.stmt_defer_body(s)),
			_ => {}
		}
	}
	}
}

fn ensure_layout(a *mut front.aosoa.AoSoAContext, fe *mut FnEntry) {
	if !fe.has_layout {
		fe.layout = middle.sema.bounds.env.layout_fn(a, fe.fn_d, fe.param_tys, fe.num_params);
		fe.has_layout = true;
	}
}

/// Bounds check entry points.
pub mod check {
	/// Helper `call_preconds`.
	pub fn call_preconds(
		drv *mut BoundsDriver,
		callee *FnEntry,
		call_expr front.aosoa.ExprId,
		arg_ivs [*]middle.sema.bounds.domains.Interval,
		num_args usize
	) {
		if callee.preconds.len == 0 || num_args == 0 {
			return;
		}
		let a *front.aosoa.AoSoAContext = drv.sema.aosoa;
		for let mut pi usize = 0; pi < callee.preconds.len; pi += 1 {
			let pc = callee.preconds.data[pi];
			if pc.lhs_param < 0 || (pc.lhs_param cast usize) >= num_args {
				continue;
			}
			let l_iv = arg_ivs[pc.lhs_param cast usize];
			let r_iv middle.sema.bounds.domains.Interval = if pc.rhs_param >= 0 {
				if (pc.rhs_param cast usize) >= num_args { continue; }
				arg_ivs[pc.rhs_param cast usize]
			} else {
				pc.rhs_const
			};
			if l_iv.is_empty || r_iv.is_empty {
				continue;
			}
			let res_iv middle.sema.bounds.domains.Interval = if pc.op == .Add {
				middle.sema.bounds.domains.interval.add(l_iv, r_iv)
			} else if pc.op == .Sub {
				middle.sema.bounds.domains.interval.sub(l_iv, r_iv)
			} else {
				middle.sema.bounds.domains.interval.mul(l_iv, r_iv)
			};
			let ty_min middle.sema.bounds.domains.BigInt =
				middle.sema.bounds.domains.bi.type_bound.min(pc.ty);
			let ty_max middle.sema.bounds.domains.BigInt =
				middle.sema.bounds.domains.bi.type_bound.max(pc.ty);
			if middle.sema.bounds.domains.bi.lt(res_iv.max, ty_min)
				|| middle.sema.bounds.domains.bi.gt(res_iv.min, ty_max) {
				drv.cur_saw_ub = true;
				if drv.cur_emit_errors && call_expr.is_valid() {
					front.log.report(
						drv.sema.diag,
						front.log.Level.Error,
						a.expr_loc(call_expr),
						"call arguments cause definite integer overflow in callee",
						front.log.DiagCode.IntegerOverflow
					);
				}
			}
		}
	}

	/// Executes `program`.
	pub fn program(
		mtable *middle.resolver.ModuleTable,
		sema *mut middle.sema.validation.SemaContext,
		separate_tu bool
	) bool {
		if false {
			return true;
		}
		let a *mut front.aosoa.AoSoAContext = sema.aosoa;
		let mut drv BoundsDriver = .{
			sema = sema,
			slab_arena = middle.sema.bounds.octagon.slab_arena.init(),
			fns = front.aosoa.ValList<FnEntry>.empty(),
			fn_buckets = null,
			fn_bucket_cap = 0,
			separate_tu = separate_tu,
			cur_fn_idx = -1,
			cur_emit_errors = false,
			cur_saw_ub = false
		};

		for let mut mi usize = 0; mi < mtable.modules.len; mi += 1 {
			let m *front.aosoa.Module = &mtable.modules.data[mi].mod_unit;
			let mut mp front.aosoa.ValList<[]u8> = middle.sema.validation.span_to_str_list(
				a,
				m.mod_path
			);
			collect_fns_in_decls(&drv, m.decls, &mp);
			mp.free_array();
		}
		for let mut gi usize = 0; gi < sema.generic_fns.len; gi += 1 {
			let g *middle.sema.validation.GenericFnInst = &sema.generic_fns.data[gi];
			let prev_mod ?*front.aosoa.ValList<[]u8> = drv.sema.current_mod_path;
			drv.sema.current_mod_path = if g.mod_path.len > 0 {
				(&g.mod_path) cast ?*front.aosoa.ValList<[]u8>
			} else {
				null
			};
			add.fn_entry(&drv, g.origin_fn, g.sym, g.body);
			drv.sema.current_mod_path = prev_mod;
		}
		rebuild_fn_map(&drv);

		for let mut fi usize = 0; fi < drv.fns.len; fi += 1 {
			scan.calls.stmt(&drv, fi, drv.fns.data[fi].body);
		}

		// Seed externally callable and uncalled root functions with top parameter ranges
		for let mut fi usize = 0; fi < drv.fns.len; fi += 1 {
			let fe *mut FnEntry = &drv.fns.data[fi];
			if fe.is_external_entry || !fe.has_internal_caller {
				for let mut pi usize = 0; pi < fe.num_params; pi += 1 {
					fe.param_ivs[pi] = middle.sema.bounds.domains.interval.top(fe.param_tys[pi]);
					fe.param_kbs[pi] = middle.sema.bounds.domains.kb.top(fe.param_tys[pi]);
				}
				fe.dirty = true;
			}
		}

		// Flat worklist fixed-point convergence (no artificial depth or context limits)
		for {
			let mut any_dirty = false;
			for let mut fi usize = 0; fi < drv.fns.len; fi += 1 {
				let fe *mut FnEntry = &drv.fns.data[fi];
				if fe.dirty {
					fe.dirty = false;
					any_dirty = true;
					analyze_fn(&drv, fi, false);
				}
			}
			if !any_dirty {
				break;
			}
		}

		// Final diagnostic pass only on functions where definite UB was observed
		for let mut fi usize = 0; fi < drv.fns.len; fi += 1 {
			if drv.fns.data[fi].saw_ub {
				analyze_fn(&drv, fi, true);
			}
		}

		// Check top-level const/var initializers
		for let mut mi usize = 0; mi < mtable.modules.len; mi += 1 {
			let decls = mtable.modules.data[mi].mod_unit.decls;
			for let mut di usize = 0; di < (decls.len cast usize); di += 1 {
				let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, di) };
				if td.is_valid()
					&& (a.top_kind(td) == front.aosoa.TopKind.Const || a.top_kind(td)
					== front.aosoa.TopKind.Var) {
					let gd front.aosoa.GlobalDeclId = .{ raw = a.top_payload(td) };
					if gd.is_valid() && a.global_init(gd).is_valid() {
						let mut g_layout middle.sema.bounds.env.FnLayout =
							middle.sema.bounds.env.layout_fn(
								a,
								front.aosoa.null_id.decl.FN,
								null,
								0
							);
						let mut g_env middle.sema.bounds.env.Env = middle.sema.bounds.env.env.init(
							&drv.slab_arena,
							a,
							&g_layout,
							front.aosoa.null_id.decl.FN,
							null,
							null,
							0
						);
						let mut g_ctx middle.sema.bounds.checker.CheckCtx = .{
							aosoa = a,
							diag = drv.sema.diag,
							emit_errors = true,
							commit_proofs = true,
							saw_ub = false,
							fn_d = front.aosoa.null_id.decl.FN,
							preconds = null,
							driver = (&drv) cast *opaque,
							on_call = driver_on_call,
							ret_iv = middle.sema.bounds.domains.interval.empty(),
							ret_kb = middle.sema.bounds.domains.kb.empty(),
							ret_ty = null,
							has_ret = false,
							loop_break_env = null,
							loop_continue_env = null
						};
						let _ =
							middle.sema.bounds.checker.eval_expr(&g_ctx, &g_env, a.global_init(gd));
					}
				}
			}
		}

		middle.sema.bounds.octagon.slab_arena.deinit(&drv.slab_arena);
		!front.log.has_error(drv.sema.diag)
	}
}

fn driver_on_call(
	raw_drv *opaque,
	call_expr front.aosoa.ExprId,
	arg_ivs [*]middle.sema.bounds.domains.Interval,
	arg_kbs [*]middle.sema.bounds.domains.KnownBits,
	num_args usize,
	iv_out *mut middle.sema.bounds.domains.Interval,
	kb_out *mut middle.sema.bounds.domains.KnownBits
) {
	let drv *mut BoundsDriver = (raw_drv mutcast) cast *mut BoundsDriver;
	let idx = resolve_callee_entry(drv, call_expr);
	if idx < 0 {
		return;
	}
	let ui = idx cast usize;
	let fe *mut FnEntry = &drv.fns.data[ui];
	let ncheck usize = if num_args < fe.num_params { num_args } else { fe.num_params };

	// Join (or widen if already analyzed, to guarantee termination on recursive cycles)
	let mut params_grew = !fe.analyzed;
	for let mut i usize = 0; i < ncheck; i += 1 {
		let j_iv middle.sema.bounds.domains.Interval = if fe.analyzed {
			middle.sema.bounds.domains.interval.widen_threshold(
				fe.param_ivs[i],
				arg_ivs[i],
				[],
				fe.param_tys[i]
			)
		} else {
			middle.sema.bounds.domains.interval.join(fe.param_ivs[i], arg_ivs[i])
		};
		let j_kb middle.sema.bounds.domains.KnownBits =
			middle.sema.bounds.domains.kb.join(fe.param_kbs[i], arg_kbs[i]);
		if !middle.sema.bounds.domains.interval.eq(j_iv, fe.param_ivs[i])
			|| !middle.sema.bounds.domains.kb.eq(j_kb, fe.param_kbs[i]) {
			fe.param_ivs[i] = j_iv;
			fe.param_kbs[i] = j_kb;
			params_grew = true;
		}
	}
	for let mut i usize = ncheck; i < fe.num_params; i += 1 {
		let top_iv = middle.sema.bounds.domains.interval.top(fe.param_tys[i]);
		let top_kb = middle.sema.bounds.domains.kb.top(fe.param_tys[i]);
		if !middle.sema.bounds.domains.interval.eq(top_iv, fe.param_ivs[i])
			|| !middle.sema.bounds.domains.kb.eq(top_kb, fe.param_kbs[i]) {
			fe.param_ivs[i] = top_iv;
			fe.param_kbs[i] = top_kb;
			params_grew = true;
		}
	}
	if params_grew {
		fe.dirty = true;
	}

	// Check callee's symbolic preconditions against this call site's exact argument intervals
	check.call_preconds(drv, fe, call_expr, arg_ivs, num_args);

	if fe.has_ret {
		*iv_out = fe.ret_iv;
		*kb_out = fe.ret_kb;
	}
}

fn analyze_fn(drv *mut BoundsDriver, fn_idx usize, emit_errors bool) {
	let a *mut front.aosoa.AoSoAContext = drv.sema.aosoa;
	let fe *mut FnEntry = &drv.fns.data[fn_idx];
	if fe.body.is_null()
		|| (a.stmt_kind(fe.body) == front.aosoa.StmtKind.Block
		&& a.stmt_body(fe.body).len == 0
		&& a.stmt_tail_expr(fe.body).is_null()) {
		fe.analyzed = true;
		return;
	}
	ensure_layout(a, fe);
	let mut env middle.sema.bounds.env.Env = middle.sema.bounds.env.env.init(
		&drv.slab_arena,
		a,
		&fe.layout,
		fe.fn_d,
		fe.param_ivs cast [*]middle.sema.bounds.domains.Interval,
		fe.param_kbs cast [*]middle.sema.bounds.domains.KnownBits,
		fe.num_params
	);
	let mut ctx middle.sema.bounds.checker.CheckCtx = .{
		aosoa = a,
		diag = drv.sema.diag,
		emit_errors = emit_errors,
		commit_proofs = true,
		saw_ub = false,
		fn_d = fe.fn_d,
		preconds = if !fe.analyzed {
			(&fe.preconds) cast ?*mut front.aosoa.ValList<middle.sema.bounds.checker.SymPrecond>
		} else {
			null
		},
		driver = drv cast *opaque,
		on_call = driver_on_call,
		ret_iv = middle.sema.bounds.domains.interval.empty(),
		ret_kb = middle.sema.bounds.domains.kb.empty(),
		ret_ty = fe.ret_ty,
		has_ret = false,
		loop_break_env = null,
		loop_continue_env = null
	};
	drv.cur_fn_idx = fn_idx cast isize;
	drv.cur_emit_errors = emit_errors;
	drv.cur_saw_ub = false;
	middle.sema.bounds.checker.check.fn_body_bounds(&ctx, &env, fe.body);
	middle.sema.bounds.octagon.slab_arena.reset(&drv.slab_arena);

	if ctx.saw_ub || drv.cur_saw_ub {
		fe.saw_ub = true;
	}
	fe.analyzed = true;

	if ctx.has_ret {
		let j_iv middle.sema.bounds.domains.Interval = if fe.has_ret {
			middle.sema.bounds.domains.interval.widen_threshold(
				fe.ret_iv,
				ctx.ret_iv,
				[],
				fe.ret_ty
			)
		} else {
			ctx.ret_iv
		};
		let j_kb middle.sema.bounds.domains.KnownBits = if fe.has_ret {
			middle.sema.bounds.domains.kb.join(fe.ret_kb, ctx.ret_kb)
		} else {
			ctx.ret_kb
		};
		if !fe.has_ret || !middle.sema.bounds.domains.interval.eq(j_iv, fe.ret_iv)
			|| !middle.sema.bounds.domains.kb.eq(j_kb, fe.ret_kb) {
			fe.ret_iv = j_iv;
			fe.ret_kb = j_kb;
			fe.has_ret = true;
			for let mut ci usize = 0; ci < fe.callers.len; ci += 1 {
				let cidx = fe.callers.data[ci];
				if drv.fns.data[cidx].analyzed {
					drv.fns.data[cidx].dirty = true;
				}
			}
		}
	}
}
