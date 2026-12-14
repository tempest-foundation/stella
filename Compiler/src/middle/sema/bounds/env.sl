mod middle.sema.bounds.env;
import "front/aosoa.sl";
import "front/token.sl";
import "middle/sema/bounds/domains.sl";
import "middle/sema/bounds/octagon.sl";
import "middle/symbol.sl";
import "middle/types.sl";
import "std/str.sl";

/// `VarDesc` data structure.
pub struct VarDesc {
	/// `name` field.
	pub name []u8,
	/// `field` field.
	pub field []u8,
	/// `ty` field.
	pub ty *mut middle.types.StType,
	/// `pack_id` field.
	pub pack_id usize,
	/// `var_in_pack` field.
	pub var_in_pack usize
}

/// `PackDesc` data structure.
pub struct PackDesc {
	/// `var_indices` field.
	pub var_indices front.aosoa.ValList<usize>,
	/// `tys` field.
	pub tys front.aosoa.ValList<*mut middle.types.StType>
}

/// `FnLayout` data structure.
pub struct FnLayout {
	/// `arena` field.
	pub arena *mut front.aosoa.NodeArena,
	/// `vars` field.
	pub vars front.aosoa.ValList<VarDesc>,
	/// `escaped` field.
	pub escaped front.aosoa.ValList<[]u8>,
	/// `thresholds` field.
	pub thresholds front.aosoa.ValList<middle.sema.bounds.domains.BigInt>,
	/// `packs` field.
	pub packs front.aosoa.ValList<PackDesc>,
	/// `uf_parent` field.
	pub uf_parent front.aosoa.ValList<usize>,
	/// `uf_size` field.
	pub uf_size front.aosoa.ValList<usize>
}

/// `Env` data structure.
pub struct Env {
	/// `arena` field.
	pub arena *mut middle.sema.bounds.octagon.EnvArena,
	/// `reachable` field.
	pub reachable bool,
	/// `layout` field.
	pub layout *FnLayout,
	/// `packs` field.
	pub packs [*]mut middle.sema.bounds.octagon.OctPack,
	/// `num_packs` field.
	pub num_packs usize
}

/// Executes `resolve_check_type`.
pub fn resolve_check_type(raw_ty ?*opaque) ?*mut middle.types.StType {
	if raw_ty == null {
		return null;
	}
	let ty *mut middle.types.StType = (raw_ty mutcast) cast *mut middle.types.StType;
	middle.types.underlying(ty)
}

mod escaped {
	pub fn is_var(layout *FnLayout, name []u8) bool {
		for let mut i usize = 0; i < layout.escaped.len; i += 1 {
			if std.str.eq(layout.escaped.data[i], name) {
				return true;
			}
		}
		false
	}

	pub fn mark(layout *mut FnLayout, name []u8) {
		if name.len == 0 || is_var(layout, name) {
			return;
		}
		let _ = layout.escaped.push(layout.arena, name);
	}
}

fn add_threshold(layout *mut FnLayout, v middle.sema.bounds.domains.BigInt) {
	if layout.thresholds.len >= 64 {
		return;
	}
	for let mut i usize = 0; i < layout.thresholds.len; i += 1 {
		if middle.sema.bounds.domains.bi.eq(layout.thresholds.data[i], v) {
			return;
		}
	}
	let _ = layout.thresholds.push(layout.arena, v);
}

mod uf {
	pub fn find(layout *mut FnLayout, mut x usize) usize {
		for layout.uf_parent.data[x] != x {
			layout.uf_parent.data[x] = layout.uf_parent.data[layout.uf_parent.data[x]];
			x = layout.uf_parent.data[x];
		}
		x
	}

	pub fn unite(layout *mut FnLayout, a usize, b usize) {
		let ra = find(layout, a);
		let rb = find(layout, b);
		if ra == rb {
			return;
		}
		if layout.uf_size.data[ra] + layout.uf_size.data[rb] > 8 {
			return;
		}
		if layout.uf_size.data[ra] < layout.uf_size.data[rb] {
			layout.uf_parent.data[ra] = rb;
			layout.uf_size.data[rb] += layout.uf_size.data[ra];
		} else {
			layout.uf_parent.data[rb] = ra;
			layout.uf_size.data[ra] += layout.uf_size.data[rb];
		}
	}
}

/// Variable slot lookup and creation helpers.
pub mod var_slot {
	/// Executes `find`.
	pub fn find(layout *FnLayout, name []u8, field []u8) isize {
		if name.len == 0 || escaped.is_var(layout, name) {
			return -1;
		}
		for let mut i usize = 0; i < layout.vars.len; i += 1 {
			if std.str.eq(layout.vars.data[i].name, name)
				&& std.str.eq(layout.vars.data[i].field, field) {
				return i cast isize;
			}
		}
		-1
	}

	pub fn ensure(
		layout *mut FnLayout,
		name []u8,
		field []u8,
		ty ?*mut middle.types.StType
	) isize {
		if name.len == 0 || std.str.eq(name, "_") || escaped.is_var(layout, name) {
			return -1;
		}
		if ty == null {
			return -1;
		}
		if !middle.sema.bounds.domains.is_checked_int_type(ty) {
			return -1;
		}
		let existing = find(layout, name, field);
		if existing >= 0 {
			return existing;
		}
		let idx = layout.vars.len;
		let _ = layout.vars.push(layout.arena, .{
			name = name,
			field = field,
			ty = ty,
			pack_id = 0,
			var_in_pack = 0
		});
		let _ = layout.uf_parent.push(layout.arena, idx);
		let _ = layout.uf_size.push(layout.arena, 1);
		idx cast isize
	}
}

fn extract_var_key(
	a *front.aosoa.AoSoAContext,
	e front.aosoa.ExprId,
	name_out *mut []u8,
	field_out *mut []u8
) bool {
	if e.is_null() {
		return false;
	}
	let ek = a.expr_kind(e);
	if ek == front.aosoa.ExprKind.Ident && a.expr_path(e).len == 1 {
		let p = a.expr_path(e);
		*name_out = a.str(.{ raw = a.span_get(p, 0) });
		*field_out = "";
		return true;
	}
	let lhs = a.expr_lhs(e);
	if ek == front.aosoa.ExprKind.Member && lhs.is_valid()
		&& a.expr_kind(lhs) == front.aosoa.ExprKind.Ident && a.expr_path(lhs).len == 1 {
		let p = a.expr_path(lhs);
		*name_out = a.str(.{ raw = a.span_get(p, 0) });
		*field_out = a.expr_member(e);
		return true;
	}
	false
}

fn extract_root_var_name(
	a *front.aosoa.AoSoAContext,
	mut e front.aosoa.ExprId,
	name_out *mut []u8
) bool {
	for e.is_valid() {
		let ek = a.expr_kind(e);
		if ek == front.aosoa.ExprKind.Ident && a.expr_path(e).len == 1 {
			let p = a.expr_path(e);
			*name_out = a.str(.{ raw = a.span_get(p, 0) });
			return true;
		}
		if ek == front.aosoa.ExprKind.Member || ek == front.aosoa.ExprKind.Index {
			e = a.expr_lhs(e);
			continue;
		}
		break;
	}
	false
}

fn collect_cond_thresholds(
	a *front.aosoa.AoSoAContext,
	layout *mut FnLayout,
	e front.aosoa.ExprId
) {
	if e.is_null() {
		return;
	}
	match a.expr_kind(e) {
		.IntLit => {
			let iv = a.expr_int_val(e);
			add_threshold(layout, middle.sema.bounds.domains.bi.u64_ops.of(iv));
			add_threshold(
				layout,
				middle.sema.bounds.domains.bi.sub(
					middle.sema.bounds.domains.bi.u64_ops.of(iv),
					middle.sema.bounds.domains.bi.one()
				)
			);
			add_threshold(
				layout,
				middle.sema.bounds.domains.bi.add(
					middle.sema.bounds.domains.bi.u64_ops.of(iv),
					middle.sema.bounds.domains.bi.one()
				)
			);
		}
		.Unary => collect_cond_thresholds(a, layout, a.expr_rhs(e)),
		.Binary => {
			collect_cond_thresholds(a, layout, a.expr_lhs(e));
			collect_cond_thresholds(a, layout, a.expr_rhs(e));
		}
		_ => {}
	}
}

mod scan_layout {
	pub fn expr(
		a *front.aosoa.AoSoAContext,
		layout *mut FnLayout,
		e front.aosoa.ExprId
	) {
		if e.is_null() {
			return;
		}
		let lhs = a.expr_lhs(e);
		let rhs = a.expr_rhs(e);
		match a.expr_kind(e) {
			.AddrOf => {
				let mut n []u8 = "";
				if extract_root_var_name(a, lhs, &n) {
					escaped.mark(layout, n);
				}
				expr(a, layout, lhs);
			}
			.Member => {
				let mut n []u8 = "";
				let mut f []u8 = "";
				if extract_var_key(a, e, &n, &f) {
					let ty ?*mut middle.types.StType = resolve_check_type(a.expr_sema_ty(e));
					let _ = var_slot.ensure(layout, n, f, ty);
				}
				expr(a, layout, lhs);
			}
			.Unary => {
				if std.str.eq(a.expr_unary_op(e), "-") && rhs.is_valid()
					&& a.expr_kind(rhs) == front.aosoa.ExprKind.IntLit {
					add_threshold(
						layout,
						middle.sema.bounds.domains.bi.neg(
							middle.sema.bounds.domains.bi.u64_ops.of(a.expr_int_val(rhs))
						)
					);
				}
				expr(a, layout, rhs);
			}
			.Binary => {
				expr(a, layout, lhs);
				expr(a, layout, rhs);
				let op = a.expr_op(e);
				if op == .Add || op == .Sub || op == .Lt || op == .Le
					|| op == .Gt || op == .Ge || op == .Eq || op == .Ne {
					let mut ln []u8 = "";
					let mut lf []u8 = "";
					let mut rn []u8 = "";
					let mut rf []u8 = "";
					if extract_var_key(a, lhs, &ln, &lf) && extract_var_key(a, rhs, &rn, &rf) {
						let li = var_slot.find(layout, ln, lf);
						let ri = var_slot.find(layout, rn, rf);
						if li >= 0 && ri >= 0 {
							uf.unite(layout, li cast usize, ri cast usize);
						}
					}
				}
			}
			.Assign => {
				expr(a, layout, lhs);
				expr(a, layout, rhs);
			}
			.Call => {
				if a.expr_flag(e, front.aosoa.expr_flag.is_call.METHOD)
					&& lhs.is_valid()
					&& a.expr_kind(lhs) == front.aosoa.ExprKind.Member {
					let mut mutates_rcv = true;
					let lraw ?*opaque = a.expr_sema_ty(lhs);
					if lraw != null {
						let lty *mut middle.types.StType =
							(lraw mutcast) cast *mut middle.types.StType;
						let lu *mut middle.types.StType = middle.types.underlying(lty);
						if lu.kind == middle.types.TypeKind.Function && lu.fn_params.len > 0 {
							let p0u *mut middle.types.StType =
								middle.types.underlying(lu.fn_params.data[0]);
							mutates_rcv = p0u.kind == middle.types.TypeKind.Pointer
								&& p0u.is_mutable;
						}
					}
					if mutates_rcv {
						let mut n []u8 = "";
						if extract_root_var_name(a, a.expr_lhs(lhs), &n) {
							escaped.mark(layout, n);
						}
					}
				}
				expr(a, layout, lhs);
				let args = a.expr_args(e);
				for let mut i usize = 0; i < (args.len cast usize); i += 1 {
					expr(a, layout, .{ raw = a.span_get(args, i) });
				}
			}
			.If | .Block | .Match => {
				stmt(a, layout, a.expr_block(e));
			}
			.Cast | .Mutcast | .Deref => {
				expr(a, layout, lhs);
			}
			.Index | .Slice => {
				expr(a, layout, lhs);
				expr(a, layout, rhs);
				expr(a, layout, a.expr_index_low(e));
			}
			.StructLit | .ArrayLit | .VariantInit => {
				let args = a.expr_args(e);
				for let mut i usize = 0; i < (args.len cast usize); i += 1 {
					expr(a, layout, .{ raw = a.span_get(args, i) });
				}
			}
			_ => {}
		}
	}

	pub fn stmt(
		a *front.aosoa.AoSoAContext,
		layout *mut FnLayout,
		s front.aosoa.StmtId
	) {
		if s.is_null() {
			return;
		}
		if a.stmt_expands(s) {
			stmt(a, layout, a.expansion(s));
			return;
		}
		match a.stmt_kind(s) {
			.Block => {
				let body = a.stmt_body(s);
				for let mut i usize = 0; i < (body.len cast usize); i += 1 {
					stmt(a, layout, .{ raw = a.span_get(body, i) });
				}
				expr(a, layout, a.stmt_tail_expr(s));
			}
			.ExprStmt => expr(a, layout, a.stmt_expr(s)),
			.VarDecl | .ConstDecl => {
				let vars = a.stmt_vars(s);
				for let mut i usize = 0; i < (vars.len cast usize); i += 1 {
					let v front.aosoa.VarDeclId = .{ raw = a.span_get(vars, i) };
					let vinit = a.var_init(v);
					let mut vty ?*mut middle.types.StType =
						resolve_check_type(a.var_inferred_ty(v));
					if vty == null && vinit.is_valid() {
						vty = resolve_check_type(a.expr_sema_ty(vinit));
					}
					let _ = var_slot.ensure(layout, a.var_name(v), "", vty);
					expr(a, layout, vinit);
				}
			}
			.If => {
				expr(a, layout, a.stmt_cond(s));
				stmt(a, layout, a.stmt_then_block(s));
				stmt(a, layout, a.stmt_else_block(s));
			}
			.For => {
				let fis = a.stmt_for_inits(s);
				for let mut i usize = 0; i < (fis.len cast usize); i += 1 {
					stmt(a, layout, .{ raw = a.span_get(fis, i) });
				}
				let fc = a.stmt_for_cond(s);
				expr(a, layout, fc);
				collect_cond_thresholds(a, layout, fc);
				let fss = a.stmt_for_steps(s);
				for let mut i usize = 0; i < (fss.len cast usize); i += 1 {
					expr(a, layout, .{ raw = a.span_get(fss, i) });
				}
				stmt(a, layout, a.stmt_loop_body(s));
			}
			.Match => {
				expr(a, layout, a.stmt_scrutinee(s));
				let arms = a.stmt_arms(s);
				for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
					let arm front.aosoa.MatchArmId = .{ raw = a.span_get(arms, i) };
					stmt(a, layout, a.match_arm_body(arm));
				}
			}
			.Return | .Yield => expr(a, layout, a.stmt_ret_val(s)),
			.Defer => stmt(a, layout, a.stmt_defer_body(s)),
			_ => {}
		}
	}
}

fn stmt_has_loop(a *front.aosoa.AoSoAContext, s front.aosoa.StmtId) bool {
	if s.is_null() {
		return false;
	}
	if a.stmt_expands(s) {
		return stmt_has_loop(a, a.expansion(s));
	}
	match a.stmt_kind(s) {
		.For => return true,
		.Block => {
			let body = a.stmt_body(s);
			for let mut i usize = 0; i < (body.len cast usize); i += 1 {
				if stmt_has_loop(a, .{ raw = a.span_get(body, i) }) {
					return true;
				}
			}
			return false;
		}
		.If => return stmt_has_loop(a, a.stmt_then_block(s)) || stmt_has_loop(
			a,
			a.stmt_else_block(s)
		),
		.Match => {
			let arms = a.stmt_arms(s);
			for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
				let arm front.aosoa.MatchArmId = .{ raw = a.span_get(arms, i) };
				if stmt_has_loop(a, a.match_arm_body(arm)) {
					return true;
				}
			}
			return false;
		}
		.Defer => return stmt_has_loop(a, a.stmt_defer_body(s)),
		_ => return false
	}
}

/// Executes `layout_fn`.
pub fn layout_fn(
	a *mut front.aosoa.AoSoAContext,
	fn_d front.aosoa.FnDeclId,
	param_tys ?[*]*mut middle.types.StType,
	num_params usize
) FnLayout {
	let mut layout FnLayout = .{
		arena = &a.arena,
		vars = front.aosoa.ValList<VarDesc>.empty(),
		escaped = front.aosoa.ValList<[]u8>.empty(),
		thresholds = front.aosoa.ValList<middle.sema.bounds.domains.BigInt>.empty(),
		packs = front.aosoa.ValList<PackDesc>.empty(),
		uf_parent = front.aosoa.ValList<usize>.empty(),
		uf_size = front.aosoa.ValList<usize>.empty()
	};
	if fn_d.is_null() {
		return layout;
	}
	let fbody = a.fn_body(fn_d);
	if stmt_has_loop(a, fbody) {
		add_threshold(&layout, middle.sema.bounds.domains.bi.zero());
		add_threshold(&layout, middle.sema.bounds.domains.bi.one());
		add_threshold(&layout, middle.sema.bounds.domains.bi.neg_one());
	}
	let fparams = a.fn_params(fn_d);
	for let mut i usize = 0; i < num_params && i < (fparams.len cast usize); i += 1 {
		let prm front.aosoa.ParamId = .{ raw = a.span_get(fparams, i) };
		if param_tys != null {
			let _ = var_slot.ensure(&layout, a.param_name(prm), "", param_tys[i]);
		}
	}
	scan_layout.stmt(a, &layout, fbody);

	// Remove any variables that were marked escaped during scan
	// and finalize disjoint OctPacks
	for let mut i usize = 0; i < layout.vars.len; i += 1 {
		if escaped.is_var(&layout, layout.vars.data[i].name) {
			continue;
		}
		let root = uf.find(&layout, i);
		let mut pid isize = -1;
		for let mut p usize = 0; p < layout.packs.len; p += 1 {
			if layout.packs.data[p].var_indices.len > 0
				&& uf.find(&layout, layout.packs.data[p].var_indices.data[0]) == root {
				pid = p cast isize;
				break;
			}
		}
		if pid < 0 {
			let mut pd PackDesc = .{
				var_indices = front.aosoa.ValList<usize>.empty(),
				tys = front.aosoa.ValList<*mut middle.types.StType>.empty()
			};
			let _ = pd.var_indices.push(layout.arena, i);
			let _ = pd.tys.push(layout.arena, layout.vars.data[i].ty);
			layout.vars.data[i].pack_id = layout.packs.len;
			layout.vars.data[i].var_in_pack = 0;
			let _ = layout.packs.push(layout.arena, pd);
		} else {
			let pu = pid cast usize;
			layout.vars.data[i].pack_id = pu;
			layout.vars.data[i].var_in_pack = layout.packs.data[pu].var_indices.len;
			let _ = layout.packs.data[pu].var_indices.push(layout.arena, i);
			let _ = layout.packs.data[pu].tys.push(layout.arena, layout.vars.data[i].ty);
		}
	}
	layout
}

/// `env` namespace.
pub mod env {
	pub mod into {
		/// Executes `join_into`.
		pub fn join(dst *mut Env, src *mut Env) {
			if !src.reachable {
				return;
			}
			if !dst.reachable {
				*dst = clone(src);
				return;
			}
			for let mut p usize = 0; p < dst.num_packs; p += 1 {
				middle.sema.bounds.octagon.oct.into.join(&dst.packs[p], &src.packs[p]);
			}
		}

		/// Widens `dst` in-place against `next`, returning `true` if `dst` changed.
		pub fn widen(dst *mut Env, next *mut Env) bool {
			if !next.reachable {
				return false;
			}
			if !dst.reachable {
				*dst = clone(next);
				return true;
			}
			let mut changed = false;
			for let mut p usize = 0; p < dst.num_packs; p += 1 {
				if middle.sema.bounds.octagon.oct.into.widen(
					&dst.packs[p],
					&next.packs[p],
					dst.layout.thresholds.data[0..dst.layout.thresholds.len]
				) {
					changed = true;
				}
			}
			changed
		}

		/// Executes `copy_into`.
		pub fn copy(dst *mut Env, src *Env) {
			dst.reachable = src.reachable;
			if !src.reachable {
				return;
			}
			for let mut p usize = 0; p < dst.num_packs && p < src.num_packs; p += 1 {
				let dp *mut middle.sema.bounds.octagon.OctPack = &dst.packs[p];
				let sp *middle.sema.bounds.octagon.OctPack = &src.packs[p];
				dp.is_empty = sp.is_empty;
				dp.is_closed = sp.is_closed;
				dp.s_iv = sp.s_iv;
				dp.s_kb = sp.s_kb;
				if !sp.is_scalar && !sp.is_empty {
					let total = dp.dim * dp.dim;
					if total > 0 {
						std.mem.copy(
							dp.m cast [*]mut u8,
							sp.m cast [*]u8,
							total * @of.size(middle.sema.bounds.octagon.OctEntry)
						);
					}
					if dp.nvars > 0 {
						std.mem.copy(
							dp.kbs cast [*]mut u8,
							sp.kbs cast [*]u8,
							dp.nvars * @of.size(middle.sema.bounds.domains.KnownBits)
						);
					}
				}
			}
		}

		/// Executes `narrow_into`.
		pub fn narrow(dst *mut Env, next *mut Env) {
			if !dst.reachable || !next.reachable {
				dst.reachable = false;
				return;
			}
			for let mut p usize = 0; p < dst.num_packs; p += 1 {
				middle.sema.bounds.octagon.oct.into.narrow(&dst.packs[p], &next.packs[p]);
			}
		}
	}

	pub mod slot {
		/// Executes `get_var`.
		pub fn get(
			env *mut Env,
			name []u8,
			field []u8,
			ty *mut middle.types.StType,
			iv_out *mut middle.sema.bounds.domains.Interval,
			kb_out *mut middle.sema.bounds.domains.KnownBits
		) {
			if !env.reachable {
				*iv_out = middle.sema.bounds.domains.interval.empty();
				*kb_out = middle.sema.bounds.domains.kb.empty();
				return;
			}
			let idx = var_slot.find(env.layout, name, field);
			if idx < 0 {
				*iv_out = middle.sema.bounds.domains.interval.top(ty);
				*kb_out = middle.sema.bounds.domains.kb.top(ty);
				return;
			}
			let vd = env.layout.vars.data[idx cast usize];
			let p *mut middle.sema.bounds.octagon.OctPack = &env.packs[vd.pack_id];
			if p.is_scalar {
				if p.is_empty {
					env.reachable = false;
					*iv_out = middle.sema.bounds.domains.interval.empty();
					*kb_out = middle.sema.bounds.domains.kb.empty();
					return;
				}
				*iv_out = p.s_iv;
				*kb_out = p.s_kb;
				return;
			}
			middle.sema.bounds.octagon.oct.close(p);
			if p.is_empty {
				env.reachable = false;
				*iv_out = middle.sema.bounds.domains.interval.empty();
				*kb_out = middle.sema.bounds.domains.kb.empty();
				return;
			}
			*iv_out = middle.sema.bounds.octagon.oct.var_interval.get(p, vd.var_in_pack);
			*kb_out = p.kbs[vd.var_in_pack];
		}

		/// Executes `set_var`.
		pub fn set(
			env *mut Env,
			name []u8,
			field []u8,
			mut iv middle.sema.bounds.domains.Interval,
			mut kb middle.sema.bounds.domains.KnownBits
		) {
			if !env.reachable {
				return;
			}
			let idx = var_slot.find(env.layout, name, field);
			if idx < 0 {
				return;
			}
			let vd = env.layout.vars.data[idx cast usize];
			let p *mut middle.sema.bounds.octagon.OctPack = &env.packs[vd.pack_id];
			middle.sema.bounds.domains.reduce_interval_bits(&iv, &kb, vd.ty);
			if iv.is_empty || kb.is_empty {
				env.reachable = false;
				p.is_empty = true;
				return;
			}
			if p.is_scalar {
				p.s_iv = iv;
				p.s_kb = kb;
				return;
			}
			middle.sema.bounds.octagon.oct.forget_var(p, vd.var_in_pack);
			middle.sema.bounds.octagon.oct.var_interval.set(p, vd.var_in_pack, iv);
			p.kbs[vd.var_in_pack] = kb;
		}
	}

	/// Executes `init`.
	pub fn init(
		arena *mut middle.sema.bounds.octagon.EnvArena,
		a *front.aosoa.AoSoAContext,
		layout *FnLayout,
		fn_d front.aosoa.FnDeclId,
		param_ivs ?[*]middle.sema.bounds.domains.Interval,
		param_kbs ?[*]middle.sema.bounds.domains.KnownBits,
		num_params usize
	) Env {
		let npacks = layout.packs.len;
		let raw *mut u8 = middle.sema.bounds.octagon.slab_arena.alloc(
			arena,
			npacks * @of.size(middle.sema.bounds.octagon.OctPack)
		);
		let packs [*]mut middle.sema.bounds.octagon.OctPack =
			raw cast [*]mut middle.sema.bounds.octagon.OctPack;
		for let mut p usize = 0; p < npacks; p += 1 {
			let pd *PackDesc = &layout.packs.data[p];
			packs[p] = middle.sema.bounds.octagon.oct.pack.alloc(
				arena,
				pd.var_indices.len,
				pd.tys.data cast [*]*mut middle.types.StType
			);
		}
		let mut env Env = .{
			arena = arena,
			reachable = true,
			layout = layout,
			packs = packs,
			num_packs = npacks
		};
		if fn_d.is_valid() && num_params > 0 && param_ivs != null && param_kbs != null {
			let fparams = a.fn_params(fn_d);
			for let mut i usize = 0; i < num_params && i < (fparams.len cast usize); i += 1 {
				if param_ivs[i].is_empty || param_kbs[i].is_empty {
					env.reachable = false;
					return env;
				}
				let prm front.aosoa.ParamId = .{ raw = a.span_get(fparams, i) };
				slot.set(&env, a.param_name(prm), "", param_ivs[i], param_kbs[i]);
			}
		}
		env
	}

	/// Executes `unreachable_env`.
	pub fn unreachable_env(
		arena *mut middle.sema.bounds.octagon.EnvArena,
		layout *FnLayout
	) Env {
		let dummy *mut u8 = middle.sema.bounds.octagon.slab_arena.alloc(arena, 0);
		return .{
			arena = arena,
			reachable = false,
			layout = layout,
			packs = dummy cast [*]mut middle.sema.bounds.octagon.OctPack,
			num_packs = 0
		};
	}

	/// Executes `clone`.
	pub fn clone(src *Env) Env {
		if !src.reachable {
			return unreachable_env(src.arena, src.layout);
		}
		let npacks = src.num_packs;
		let raw *mut u8 = middle.sema.bounds.octagon.slab_arena.alloc(
			src.arena,
			npacks * @of.size(middle.sema.bounds.octagon.OctPack)
		);
		let packs [*]mut middle.sema.bounds.octagon.OctPack =
			raw cast [*]mut middle.sema.bounds.octagon.OctPack;
		for let mut p usize = 0; p < npacks; p += 1 {
			packs[p] = middle.sema.bounds.octagon.oct.pack.clone(&src.packs[p]);
		}
		return .{
			arena = src.arena,
			reachable = true,
			layout = src.layout,
			packs = packs,
			num_packs = npacks
		};
	}

	/// Executes `join`.
	pub fn join(a *mut Env, b *mut Env) Env {
		if !a.reachable {
			return clone(b);
		}
		if !b.reachable {
			return clone(a);
		}
		let mut res = clone(a);
		into.join(&res, b);
		res
	}

	/// Executes `widen_to_top`.
	pub fn widen_to_top(dst *mut Env, next *mut Env) {
		if !next.reachable {
			return;
		}
		if !dst.reachable {
			*dst = clone(next);
			return;
		}
		for let mut p usize = 0; p < dst.num_packs; p += 1 {
			middle.sema.bounds.octagon.oct.widen_to_top(&dst.packs[p], &next.packs[p]);
		}
	}

	/// Executes `has_big`.
	pub fn has_big(e *Env) bool {
		if !e.reachable {
			return false;
		}
		for let mut p usize = 0; p < e.num_packs; p += 1 {
			let pk *middle.sema.bounds.octagon.OctPack = &e.packs[p];
			if pk.is_empty || pk.is_scalar {
				continue;
			}
			let total = pk.dim * pk.dim;
			for let mut i usize = 0; i < total; i += 1 {
				if pk.m[i].tag == 3 {
					return true;
				}
			}
		}
		false
	}

	/// Executes `widen`.
	pub fn widen(prev *mut Env, next *mut Env) Env {
		let mut res = clone(prev);
		let _ = into.widen(&res, next);
		res
	}

	/// Executes `narrow`.
	pub fn narrow(prev *mut Env, next *mut Env) Env {
		let mut res = clone(prev);
		into.narrow(&res, next);
		res
	}

	/// Executes `eq`.
	pub fn eq(a *mut Env, b *mut Env) bool {
		if !a.reachable && !b.reachable {
			return true;
		}
		if a.reachable != b.reachable {
			return false;
		}
		for let mut p usize = 0; p < a.num_packs; p += 1 {
			if !middle.sema.bounds.octagon.oct.eq(&a.packs[p], &b.packs[p]) {
				return false;
			}
		}
		true
	}

	/// Apply `var := var + delta` or `var := rhs_var + delta` preserving relational constraints.
	pub fn assign_var_rel(
		env *mut Env,
		dst_name []u8,
		dst_field []u8,
		src_name []u8,
		src_field []u8,
		delta middle.sema.bounds.domains.BigInt
	) bool {
		if !env.reachable {
			return false;
		}
		let di = var_slot.find(env.layout, dst_name, dst_field);
		let si = var_slot.find(env.layout, src_name, src_field);
		if di < 0 || si < 0 {
			return false;
		}
		let dvd = env.layout.vars.data[di cast usize];
		let svd = env.layout.vars.data[si cast usize];
		if dvd.pack_id != svd.pack_id {
			return false;
		}
		let p *mut middle.sema.bounds.octagon.OctPack = &env.packs[dvd.pack_id];
		if p.is_scalar {
			let mut niv middle.sema.bounds.domains.Interval =
				middle.sema.bounds.domains.interval.add(
					p.s_iv,
					middle.sema.bounds.domains.interval.constant(delta)
				);
			let ty_min middle.sema.bounds.domains.BigInt =
				middle.sema.bounds.domains.bi.type_bound.min(dvd.ty);
			let ty_max middle.sema.bounds.domains.BigInt =
				middle.sema.bounds.domains.bi.type_bound.max(dvd.ty);
			niv = middle.sema.bounds.domains.interval.meet(
				niv,
				middle.sema.bounds.domains.interval.range(ty_min, ty_max)
			);
			let mut nkb middle.sema.bounds.domains.KnownBits =
				middle.sema.bounds.domains.kb.top(dvd.ty);
			middle.sema.bounds.domains.reduce_interval_bits(&niv, &nkb, dvd.ty);
			p.s_iv = niv;
			p.s_kb = nkb;
			if niv.is_empty {
				p.is_empty = true;
				env.reachable = false;
			}
			return true;
		}
		if dvd.var_in_pack == svd.var_in_pack {
			// x = x + delta: shift all bounds involving x
			let d = p.dim;
			let i0 = 2 * dvd.var_in_pack;
			let i1 = 2 * dvd.var_in_pack + 1;
			let two = middle.sema.bounds.domains.bi.i64_ops.of(2);
			let neg_delta middle.sema.bounds.domains.BigInt =
				middle.sema.bounds.domains.bi.neg(delta);
			let delta2 middle.sema.bounds.domains.BigInt = middle.sema.bounds.domains.bi.mul(
				delta,
				two
			);
			let neg_delta2 middle.sema.bounds.domains.BigInt =
				middle.sema.bounds.domains.bi.neg(delta2);
			for let mut j usize = 0; j < d; j += 1 {
				if j == i0 || j == i1 {
					continue;
				}
				p.m[j * d + i0] = middle.sema.bounds.octagon.oct.entry.shift(
					p.arena,
					p.m[j * d + i0],
					delta
				);
				p.m[i0 * d + j] = middle.sema.bounds.octagon.oct.entry.shift(
					p.arena,
					p.m[i0 * d + j],
					neg_delta
				);
				p.m[j * d + i1] = middle.sema.bounds.octagon.oct.entry.shift(
					p.arena,
					p.m[j * d + i1],
					neg_delta
				);
				p.m[i1 * d + j] = middle.sema.bounds.octagon.oct.entry.shift(
					p.arena,
					p.m[i1 * d + j],
					delta
				);
			}
			p.m[i1 * d + i0] = middle.sema.bounds.octagon.oct.entry.shift(
				p.arena,
				p.m[i1 * d + i0],
				delta2
			);
			p.m[i0 * d + i1] = middle.sema.bounds.octagon.oct.entry.shift(
				p.arena,
				p.m[i0 * d + i1],
				neg_delta2
			);
			p.kbs[dvd.var_in_pack] = middle.sema.bounds.domains.kb.top(dvd.ty);
			p.is_closed = false;
			middle.sema.bounds.octagon.oct.close(p);
			if p.is_empty {
				env.reachable = false;
			}
			return true;
		}
		// dst = src + delta (different variables in same pack): forget dst, set dst - src == delta
		middle.sema.bounds.octagon.oct.forget_var(p, dvd.var_in_pack);
		middle.sema.bounds.octagon.oct.add_le.diff(p, dvd.var_in_pack, svd.var_in_pack, delta);
		middle.sema.bounds.octagon.oct.add_le.diff(
			p,
			svd.var_in_pack,
			dvd.var_in_pack,
			middle.sema.bounds.domains.bi.neg(delta)
		);
		middle.sema.bounds.octagon.oct.close(p);
		if p.is_empty {
			env.reachable = false;
		}
		true
	}

	/// Executes `add_rel_cmp`.
	pub fn add_rel_cmp(
		a *front.aosoa.AoSoAContext,
		env *mut Env,
		lhs front.aosoa.ExprId,
		rhs front.aosoa.ExprId,
		op front.token.Op,
		lhs_iv middle.sema.bounds.domains.Interval,
		rhs_iv middle.sema.bounds.domains.Interval
	) {
		if !env.reachable || lhs.is_null() || rhs.is_null() {
			return;
		}
		let mut ln []u8 = "";
		let mut lf []u8 = "";
		let mut rn []u8 = "";
		let mut rf []u8 = "";
		let has_l = extract_var_key(a, lhs, &ln, &lf);
		let has_r = extract_var_key(a, rhs, &rn, &rf);

		// Both are tracked variables in the same pack -> relational octagon constraint!
		if has_l && has_r {
			let li = var_slot.find(env.layout, ln, lf);
			let ri = var_slot.find(env.layout, rn, rf);
			if li >= 0 && ri >= 0 {
				let lvd = env.layout.vars.data[li cast usize];
				let rvd = env.layout.vars.data[ri cast usize];
				if lvd.pack_id == rvd.pack_id {
					let p *mut middle.sema.bounds.octagon.OctPack = &env.packs[lvd.pack_id];
					let zero middle.sema.bounds.domains.BigInt =
						middle.sema.bounds.domains.bi.zero();
					let neg1 middle.sema.bounds.domains.BigInt =
						middle.sema.bounds.domains.bi.neg_one();
					match op {
						.Lt => middle.sema.bounds.octagon.oct.add_le.diff(
							p,
							lvd.var_in_pack,
							rvd.var_in_pack,
							neg1
						),
						.Le => middle.sema.bounds.octagon.oct.add_le.diff(
							p,
							lvd.var_in_pack,
							rvd.var_in_pack,
							zero
						),
						.Gt => middle.sema.bounds.octagon.oct.add_le.diff(
							p,
							rvd.var_in_pack,
							lvd.var_in_pack,
							neg1
						),
						.Ge => middle.sema.bounds.octagon.oct.add_le.diff(
							p,
							rvd.var_in_pack,
							lvd.var_in_pack,
							zero
						),
						.Eq => {
							middle.sema.bounds.octagon.oct.add_le.diff(
								p,
								lvd.var_in_pack,
								rvd.var_in_pack,
								zero
							);
							middle.sema.bounds.octagon.oct.add_le.diff(
								p,
								rvd.var_in_pack,
								lvd.var_in_pack,
								zero
							);
						}
						_ => {}
					}
					middle.sema.bounds.octagon.oct.close(p);
					if p.is_empty {
						env.reachable = false;
					}
				}
			}
		}

		// Also narrow individual variable intervals against the other side's interval
		if has_l && !rhs_iv.is_empty {
			let li = var_slot.find(env.layout, ln, lf);
			if li >= 0 {
				let vd = env.layout.vars.data[li cast usize];
				let p *mut middle.sema.bounds.octagon.OctPack = &env.packs[vd.pack_id];
				let one = middle.sema.bounds.domains.bi.one();
				let mut bound = lhs_iv;
				match op {
					.Lt => bound.max = middle.sema.bounds.domains.bi.min(
						bound.max,
						middle.sema.bounds.domains.bi.sub(rhs_iv.max, one)
					),
					.Le => bound.max = middle.sema.bounds.domains.bi.min(bound.max, rhs_iv.max),
					.Gt => bound.min = middle.sema.bounds.domains.bi.max(
						bound.min,
						middle.sema.bounds.domains.bi.add(rhs_iv.min, one)
					),
					.Ge => bound.min = middle.sema.bounds.domains.bi.max(bound.min, rhs_iv.min),
					.Eq => bound = middle.sema.bounds.domains.interval.meet(bound, rhs_iv),
					.Ne => {
						if middle.sema.bounds.domains.bi.eq(rhs_iv.min, rhs_iv.max) {
							if middle.sema.bounds.domains.bi.eq(bound.min, rhs_iv.min) {
								bound.min = middle.sema.bounds.domains.bi.add(bound.min, one);
							}
							if middle.sema.bounds.domains.bi.eq(bound.max, rhs_iv.max) {
								bound.max = middle.sema.bounds.domains.bi.sub(bound.max, one);
							}
						}
					}
					_ => {}
				}
				let narrowed middle.sema.bounds.domains.Interval =
					middle.sema.bounds.domains.interval.range(bound.min, bound.max);
				middle.sema.bounds.octagon.oct.var_interval.set(p, vd.var_in_pack, narrowed);
				middle.sema.bounds.octagon.oct.close(p);
				if p.is_empty {
					env.reachable = false;
				}
			}
		}

		if has_r && !lhs_iv.is_empty {
			let ri = var_slot.find(env.layout, rn, rf);
			if ri >= 0 {
				let vd = env.layout.vars.data[ri cast usize];
				let p *mut middle.sema.bounds.octagon.OctPack = &env.packs[vd.pack_id];
				let one = middle.sema.bounds.domains.bi.one();
				let mut bound = rhs_iv;
				match op {
					.Lt => bound.min = middle.sema.bounds.domains.bi.max(
						bound.min,
						middle.sema.bounds.domains.bi.add(lhs_iv.min, one)
					),
					.Le => bound.min = middle.sema.bounds.domains.bi.max(bound.min, lhs_iv.min),
					.Gt => bound.max = middle.sema.bounds.domains.bi.min(
						bound.max,
						middle.sema.bounds.domains.bi.sub(lhs_iv.max, one)
					),
					.Ge => bound.max = middle.sema.bounds.domains.bi.min(bound.max, lhs_iv.max),
					.Eq => bound = middle.sema.bounds.domains.interval.meet(bound, lhs_iv),
					.Ne => {
						if middle.sema.bounds.domains.bi.eq(lhs_iv.min, lhs_iv.max) {
							if middle.sema.bounds.domains.bi.eq(bound.min, lhs_iv.min) {
								bound.min = middle.sema.bounds.domains.bi.add(bound.min, one);
							}
							if middle.sema.bounds.domains.bi.eq(bound.max, lhs_iv.max) {
								bound.max = middle.sema.bounds.domains.bi.sub(bound.max, one);
							}
						}
					}
					_ => {}
				}
				let narrowed middle.sema.bounds.domains.Interval =
					middle.sema.bounds.domains.interval.range(bound.min, bound.max);
				middle.sema.bounds.octagon.oct.var_interval.set(p, vd.var_in_pack, narrowed);
				middle.sema.bounds.octagon.oct.close(p);
				if p.is_empty {
					env.reachable = false;
				}
			}
		}
	}
}
