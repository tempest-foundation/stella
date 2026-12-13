mod middle.sema.bounds.checker;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "middle/sema/bounds/domains.sl";
import "middle/sema/bounds/env.sl";
import "middle/sema/bounds/octagon.sl";
import "middle/symbol.sl";
import "middle/types.sl";
import "std/str.sl";

/// `SymPrecond` data structure.
pub struct SymPrecond {
	/// `op` field.
	pub op front.token.Op,
	/// `ty` field.
	pub ty *mut middle.types.StType,
	/// `lhs_param` field.
	pub lhs_param isize,
	/// `rhs_param` field.
	pub rhs_param isize,
	/// `rhs_const` field.
	pub rhs_const middle.sema.bounds.domains.Interval
}

/// `CheckResult` data structure.
pub struct CheckResult {
	/// `iv` field.
	pub iv middle.sema.bounds.domains.Interval,
	/// `kb` field.
	pub kb middle.sema.bounds.domains.KnownBits,
	/// `has_bool` field.
	pub has_bool bool,
	/// `bool_val` field.
	pub bool_val bool
}

/// `CheckCtx` data structure.
pub struct CheckCtx {
	/// `aosoa` field.
	pub aosoa *mut front.aosoa.AoSoAContext,
	/// `diag` field.
	pub diag *mut front.log.DiagState,
	/// `emit_errors` field.
	pub emit_errors bool,
	/// `commit_proofs` field.
	pub commit_proofs bool,
	/// `saw_ub` field.
	pub saw_ub bool,
	/// `fn_d` field.
	pub fn_d front.aosoa.FnDeclId,
	/// `preconds` field.
	pub preconds ?*mut front.aosoa.ValList<SymPrecond>,
	/// `driver` field.
	pub driver *opaque,
	/// `on_call` field.
	pub on_call fn(
		*opaque,
		front.aosoa.ExprId,
		[*]middle.sema.bounds.domains.Interval,
		[*]middle.sema.bounds.domains.KnownBits,
		usize,
		*mut middle.sema.bounds.domains.Interval,
		*mut middle.sema.bounds.domains.KnownBits
	) (),
	/// `ret_iv` field.
	pub ret_iv middle.sema.bounds.domains.Interval,
	/// `ret_kb` field.
	pub ret_kb middle.sema.bounds.domains.KnownBits,
	/// `ret_ty` field.
	pub ret_ty ?*mut middle.types.StType,
	/// `has_ret` field.
	pub has_ret bool,
	/// Accumulated abstract state at `break` statements for the innermost loop.
	pub loop_break_env ?*mut middle.sema.bounds.env.Env,
	/// Accumulated abstract state at `continue` statements for the innermost loop.
	pub loop_continue_env ?*mut middle.sema.bounds.env.Env
}

fn find_param_index(
	a *front.aosoa.AoSoAContext,
	fn_d front.aosoa.FnDeclId,
	e front.aosoa.ExprId
) isize {
	if fn_d.is_null() || e.is_null() || a.expr_kind(e) != front.aosoa.ExprKind.Ident
		|| a.expr_path(e).len != 1 {
		return -1;
	}
	let p = a.expr_path(e);
	let name []u8 = a.str(.{ raw = a.span_get(p, 0) });
	let fparams = a.fn_params(fn_d);
	for let mut i usize = 0; i < (fparams.len cast usize); i += 1 {
		let prm front.aosoa.ParamId = .{ raw = a.span_get(fparams, i) };
		if std.str.eq(a.param_name(prm), name) {
			return i cast isize;
		}
	}
	-1
}

fn record_loop_exit(
	target ?*mut middle.sema.bounds.env.Env,
	env *mut middle.sema.bounds.env.Env
) {
	if !env.reachable || target == null {
		return;
	}
	if !target.reachable && !middle.sema.bounds.env.env.has_big(env)
		&& target.num_packs == env.num_packs {
		middle.sema.bounds.env.env.into.copy(target, env);
	} else {
		middle.sema.bounds.env.env.into.join(target, env);
	}
}

fn loop_envs_have_big(ctx *CheckCtx) bool {
	let lb = ctx.loop_break_env;
	if lb != null && middle.sema.bounds.env.env.has_big(lb) {
		return true;
	}
	let lc = ctx.loop_continue_env;
	if lc != null && middle.sema.bounds.env.env.has_big(lc) {
		return true;
	}
	false
}

fn empty_result() CheckResult {
	return .{
		iv = middle.sema.bounds.domains.interval.empty(),
		kb = middle.sema.bounds.domains.kb.empty(),
		has_bool = false,
		bool_val = false
	};
}

fn report_ub(
	ctx *mut CheckCtx,
	loc front.log.SourceLoc,
	msg []u8,
	code front.log.DiagCode
) {
	ctx.saw_ub = true;
	if !ctx.emit_errors {
		return;
	}
	front.log.report(ctx.diag, front.log.Level.Error, loc, msg, code);
}

mod cmp_op {
	pub fn negate(op front.token.Op) front.token.Op {
		match op {
			.Lt => return .Ge,
			.Le => return .Gt,
			.Gt => return .Le,
			.Ge => return .Lt,
			.Eq => return .Ne,
			.Ne => return .Eq,
			_ => return op
		}
	}

	pub fn is_cmp(op front.token.Op) bool {
		op == .Lt || op == .Le || op == .Gt || op == .Ge || op == .Eq || op == .Ne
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

fn query_relational_bin(
	a *front.aosoa.AoSoAContext,
	env *mut middle.sema.bounds.env.Env,
	lhs front.aosoa.ExprId,
	rhs front.aosoa.ExprId,
	is_sub bool,
	out_iv *mut middle.sema.bounds.domains.Interval
) bool {
	let mut ln []u8 = "";
	let mut lf []u8 = "";
	let mut rn []u8 = "";
	let mut rf []u8 = "";
	if !extract_var_key(a, lhs, &ln, &lf) || !extract_var_key(a, rhs, &rn, &rf) {
		return false;
	}
	let li = middle.sema.bounds.env.var_slot.find(env.layout, ln, lf);
	let ri = middle.sema.bounds.env.var_slot.find(env.layout, rn, rf);
	if li < 0 || ri < 0 {
		return false;
	}
	let lvd = env.layout.vars.data[li cast usize];
	let rvd = env.layout.vars.data[ri cast usize];
	if lvd.pack_id != rvd.pack_id {
		return false;
	}
	let p *mut middle.sema.bounds.octagon.OctPack = &env.packs[lvd.pack_id];
	*out_iv = if is_sub {
		middle.sema.bounds.octagon.oct.query.diff(p, lvd.var_in_pack, rvd.var_in_pack)
	} else {
		middle.sema.bounds.octagon.oct.query.sum(p, lvd.var_in_pack, rvd.var_in_pack)
	};
	true
}

/// Bounds checking helpers.
pub mod check {
	/// Helper `int_arith`.
	pub fn int_arith(
		ctx *mut CheckCtx,
		e front.aosoa.ExprId,
		op front.token.Op,
		variant front.token.OpVariant,
		ty *mut middle.types.StType,
		lhs_iv middle.sema.bounds.domains.Interval,
		lhs_kb middle.sema.bounds.domains.KnownBits,
		rhs_iv middle.sema.bounds.domains.Interval,
		rhs_kb middle.sema.bounds.domains.KnownBits,
		rel_iv ?*middle.sema.bounds.domains.Interval
	) CheckResult {
		let mut res = empty_result();
		if lhs_iv.is_empty || rhs_iv.is_empty {
			return res;
		}
		let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
		let ty_min = middle.sema.bounds.domains.bi.type_bound.min(ty);
		let ty_max = middle.sema.bounds.domains.bi.type_bound.max(ty);
		let signed = middle.sema.bounds.domains.type_info.is_signed(ty);
		let w = middle.sema.bounds.domains.type_info.int_width(ty);
		let eff_w i32 = if w > 0 { w } else { 64 };

		match op {
			.Add | .Sub | .Mul => {
				let mut raw_iv middle.sema.bounds.domains.Interval = if rel_iv != null {
					*rel_iv
				} else if op == .Add {
					middle.sema.bounds.domains.interval.add(lhs_iv, rhs_iv)
				} else if op == .Sub {
					middle.sema.bounds.domains.interval.sub(lhs_iv, rhs_iv)
				} else {
					middle.sema.bounds.domains.interval.mul(lhs_iv, rhs_iv)
				};

				if variant == front.token.OpVariant.Wrap {
					res.iv = middle.sema.bounds.domains.interval.wrap(raw_iv, ty);
					res.kb = middle.sema.bounds.domains.kb.top(ty);
					middle.sema.bounds.domains.reduce_interval_bits(&res.iv, &res.kb, ty);
					if e.is_valid() {
						a.set_expr_flag(e, front.aosoa.expr_flag.PROVEN_SAFE, true);
					}
					return res;
				}
				if variant == front.token.OpVariant.Sat {
					res.iv = middle.sema.bounds.domains.interval.sat(raw_iv, ty);
					res.kb = middle.sema.bounds.domains.kb.top(ty);
					middle.sema.bounds.domains.reduce_interval_bits(&res.iv, &res.kb, ty);
					if e.is_valid() {
						a.set_expr_flag(e, front.aosoa.expr_flag.PROVEN_SAFE, true);
					}
					return res;
				}

				// OpVariant.Normal: UB on overflow
				if middle.sema.bounds.domains.bi.lt(raw_iv.max, ty_min)
					|| middle.sema.bounds.domains.bi.gt(raw_iv.min, ty_max) {
					let msg []u8 = if op == .Add {
						"definite integer overflow in addition"
					} else if op == .Sub {
						"definite integer overflow in subtraction"
					} else {
						"definite integer overflow in multiplication"
					};
					if e.is_valid() {
						report_ub(ctx, a.expr_loc(e), msg, front.log.DiagCode.IntegerOverflow);
					}
					res.iv = middle.sema.bounds.domains.interval.top(ty);
					res.kb = middle.sema.bounds.domains.kb.top(ty);
					return res;
				}

				if middle.sema.bounds.domains.bi.ge(raw_iv.min, ty_min)
					&& middle.sema.bounds.domains.bi.le(raw_iv.max, ty_max) {
					if e.is_valid() {
						a.set_expr_flag(e, front.aosoa.expr_flag.PROVEN_SAFE, true);
					}
				}

				res.iv = middle.sema.bounds.domains.interval.meet(
					raw_iv,
					middle.sema.bounds.domains.interval.range(ty_min, ty_max)
				);
				res.kb = middle.sema.bounds.domains.kb.top(ty);
				middle.sema.bounds.domains.reduce_interval_bits(&res.iv, &res.kb, ty);
				return res;
			}
			.Div | .Mod => {
				let zero = middle.sema.bounds.domains.bi.zero();
				let neg1 = middle.sema.bounds.domains.bi.neg_one();
				let must_zero bool = (middle.sema.bounds.domains.bi.eq(rhs_iv.min, zero)
					&& middle.sema.bounds.domains.bi.eq(rhs_iv.max, zero))
					|| (!rhs_kb.is_empty && rhs_kb.zeros == ~(0 cast u64) && eff_w <= 64);
				let must_min_neg1 bool = signed
					&& middle.sema.bounds.domains.bi.eq(lhs_iv.min, ty_min)
					&& middle.sema.bounds.domains.bi.eq(lhs_iv.max, ty_min)
					&& middle.sema.bounds.domains.bi.eq(rhs_iv.min, neg1)
					&& middle.sema.bounds.domains.bi.eq(rhs_iv.max, neg1);

				if must_zero {
					if e.is_valid() {
						report_ub(
							ctx,
							a.expr_loc(e),
							if op == .Div {
								"definite division by zero"
							} else {
								"definite modulo by zero"
							},
							front.log.DiagCode.DivisionByZero
						);
					}
					res.iv = middle.sema.bounds.domains.interval.top(ty);
					res.kb = middle.sema.bounds.domains.kb.top(ty);
					return res;
				}
				if must_min_neg1 {
					if e.is_valid() {
						report_ub(
							ctx,
							a.expr_loc(e),
							if op == .Div {
								"definite integer overflow in division"
							} else {
								"definite integer overflow in remainder"
							},
							front.log.DiagCode.IntegerOverflow
						);
					}
					res.iv = middle.sema.bounds.domains.interval.top(ty);
					res.kb = middle.sema.bounds.domains.kb.top(ty);
					return res;
				}

				let zero_possible bool = middle.sema.bounds.domains.bi.le(rhs_iv.min, zero)
					&& middle.sema.bounds.domains.bi.ge(rhs_iv.max, zero)
					&& (rhs_kb.ones == 0);
				let min_neg1_possible bool = signed
					&& middle.sema.bounds.domains.bi.le(lhs_iv.min, ty_min)
					&& middle.sema.bounds.domains.bi.ge(lhs_iv.max, ty_min)
					&& middle.sema.bounds.domains.bi.le(rhs_iv.min, neg1)
					&& middle.sema.bounds.domains.bi.ge(rhs_iv.max, neg1);
				if !zero_possible && !min_neg1_possible && e.is_valid() {
					a.set_expr_flag(e, front.aosoa.expr_flag.PROVEN_SAFE, true);
				}

				res.iv = if op == .Div {
					middle.sema.bounds.domains.interval.div(lhs_iv, rhs_iv, ty)
				} else {
					middle.sema.bounds.domains.interval.rem(lhs_iv, rhs_iv, ty)
				};
				if ctx.commit_proofs && op == .Div && e.is_valid()
					&& !lhs_kb.is_empty && eff_w <= 64
					&& middle.sema.bounds.domains.bi.eq(rhs_iv.min, rhs_iv.max)
					&& middle.sema.bounds.domains.bi.gt(rhs_iv.min, zero)
					&& middle.sema.bounds.domains.bi.u64_ops.fits(rhs_iv.min) {
					let rv_u64 = middle.sema.bounds.domains.bi.u64_ops.into(rhs_iv.min);
					if rv_u64 > 1 && (rv_u64 & (rv_u64 - 1)) == 0 {
						let mask u64 = rv_u64 - 1;
						a.set_expr_flag(
							e,
							front.aosoa.expr_flag.is_proven.EXACT,
							(lhs_kb.zeros & mask) == mask
						);
					}
				}
				res.kb = middle.sema.bounds.domains.kb.top(ty);
				middle.sema.bounds.domains.reduce_interval_bits(&res.iv, &res.kb, ty);
				return res;
			}
			.Shl | .Shr => {
				let zero = middle.sema.bounds.domains.bi.zero();
				let w_bi middle.sema.bounds.domains.BigInt =
					middle.sema.bounds.domains.bi.i64_ops.of(
					eff_w cast i64
				);
				let must_oob bool = middle.sema.bounds.domains.bi.lt(rhs_iv.max, zero)
					|| middle.sema.bounds.domains.bi.ge(rhs_iv.min, w_bi);
				if must_oob {
					if e.is_valid() {
						report_ub(
							ctx,
							a.expr_loc(e),
							"definite shift count out of bounds",
							front.log.DiagCode.OutOfBounds
						);
					}
					res.iv = middle.sema.bounds.domains.interval.top(ty);
					res.kb = middle.sema.bounds.domains.kb.top(ty);
					return res;
				}
				if middle.sema.bounds.domains.bi.ge(rhs_iv.min, zero)
					&& middle.sema.bounds.domains.bi.lt(rhs_iv.max, w_bi) && e.is_valid() {
					a.set_expr_flag(e, front.aosoa.expr_flag.PROVEN_SAFE, true);
				}
				res.iv = if op == .Shl {
					middle.sema.bounds.domains.interval.shl(lhs_iv, rhs_iv, ty)
				} else {
					middle.sema.bounds.domains.interval.shr(lhs_iv, rhs_iv, ty)
				};
				if ctx.commit_proofs && op == .Shr && e.is_valid()
					&& !lhs_kb.is_empty && eff_w <= 64
					&& middle.sema.bounds.domains.bi.eq(rhs_iv.min, rhs_iv.max)
					&& middle.sema.bounds.domains.bi.ge(rhs_iv.min, zero)
					&& middle.sema.bounds.domains.bi.lt(rhs_iv.min, w_bi)
					&& middle.sema.bounds.domains.bi.u64_ops.fits(rhs_iv.min) {
					let sh_u64 = middle.sema.bounds.domains.bi.u64_ops.into(rhs_iv.min);
					if sh_u64 == 0 {
						a.set_expr_flag(e, front.aosoa.expr_flag.is_proven.EXACT, true);
					} else if sh_u64 < 64 {
						let mask u64 = ((1 cast u64) << sh_u64) - 1;
						a.set_expr_flag(
							e,
							front.aosoa.expr_flag.is_proven.EXACT,
							(lhs_kb.zeros & mask) == mask
						);
					}
				}
				res.kb = if op == .Shl {
					middle.sema.bounds.domains.kb.shl(lhs_kb, rhs_iv, ty)
				} else {
					middle.sema.bounds.domains.kb.shr(lhs_kb, rhs_iv, ty)
				};
				middle.sema.bounds.domains.reduce_interval_bits(&res.iv, &res.kb, ty);
				return res;
			}
			.BitAnd => {
				if ctx.commit_proofs && e.is_valid() && eff_w <= 64
					&& !lhs_kb.is_empty && !rhs_kb.is_empty {
					let mask u64 = if eff_w == 64 {
						~(0 cast u64)
					} else {
						((1 cast u64) << (eff_w cast u64)) - 1
					};
					let is_zero bool = ((lhs_kb.zeros | rhs_kb.zeros) & mask) == mask;
					let is_id bool = !is_zero
						&& ((~rhs_kb.ones & ~lhs_kb.zeros) & mask) == 0;
					a.set_expr_flag(e, front.aosoa.expr_flag.is_proven.ZERO, is_zero);
					a.set_expr_flag(e, front.aosoa.expr_flag.is_proven.LHS_IDENTITY, is_id);
				}
				res.kb = middle.sema.bounds.domains.kb.and(lhs_kb, rhs_kb);
				res.iv = middle.sema.bounds.domains.interval.top(ty);
				middle.sema.bounds.domains.reduce_interval_bits(&res.iv, &res.kb, ty);
				return res;
			}
			.BitOr => {
				if ctx.commit_proofs && e.is_valid() && eff_w <= 64
					&& !lhs_kb.is_empty && !rhs_kb.is_empty {
					let mask u64 = if eff_w == 64 {
						~(0 cast u64)
					} else {
						((1 cast u64) << (eff_w cast u64)) - 1
					};
					let is_id bool = ((~rhs_kb.zeros & ~lhs_kb.ones) & mask) == 0;
					a.set_expr_flag(e, front.aosoa.expr_flag.is_proven.LHS_IDENTITY, is_id);
				}
				res.kb = middle.sema.bounds.domains.kb.or(lhs_kb, rhs_kb);
				res.iv = middle.sema.bounds.domains.interval.top(ty);
				middle.sema.bounds.domains.reduce_interval_bits(&res.iv, &res.kb, ty);
				return res;
			}
			.BitXor => {
				res.kb = middle.sema.bounds.domains.kb.xor(lhs_kb, rhs_kb);
				res.iv = middle.sema.bounds.domains.interval.top(ty);
				middle.sema.bounds.domains.reduce_interval_bits(&res.iv, &res.kb, ty);
				return res;
			}
			_ => {
				res.iv = middle.sema.bounds.domains.interval.top(ty);
				res.kb = middle.sema.bounds.domains.kb.top(ty);
				return res;
			}
		}
	}

	/// Helper `if_expr`.
	pub mod expr_kind {
		pub fn cond_if(
		ctx *mut CheckCtx,
		env *mut middle.sema.bounds.env.Env,
		s front.aosoa.StmtId
	) CheckResult {
		let mut res = empty_result();
		if s.is_null() || !env.reachable {
			return res;
		}
		let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
		if a.stmt_expands(s) {
			return expr_kind.cond_if(ctx, env, a.expansion(s));
		}
		let sk = a.stmt_kind(s);
		if sk == .Block {
			return expr_kind.block(ctx, env, s);
		}
		if sk != .If {
			stmt(ctx, env, s);
			return res;
		}
		let cond = a.stmt_cond(s);
		let then_b = a.stmt_then_block(s);
		let else_b = a.stmt_else_block(s);
		let cr = eval_expr(ctx, env, cond);
		if cr.has_bool {
			if cr.bool_val {
				if then_b.is_valid() {
					return expr_kind.cond_if(ctx, env, then_b);
				}
				return empty_result();
			}
			if else_b.is_valid() {
				return expr_kind.cond_if(ctx, env, else_b);
			}
			return empty_result();
		}
		let mut then_env = middle.sema.bounds.env.env.clone(env);
		let mut else_env = middle.sema.bounds.env.env.clone(env);
		narrow_cond(ctx, &then_env, cond, true);
		narrow_cond(ctx, &else_env, cond, false);
		let prev_preconds = ctx.preconds;
		ctx.preconds = null;
		let mut tres = empty_result();
		if then_env.reachable && then_b.is_valid() {
			tres = expr_kind.cond_if(ctx, &then_env, then_b);
		}
		let mut eres = empty_result();
		if else_env.reachable && else_b.is_valid() {
			eres = expr_kind.cond_if(ctx, &else_env, else_b);
		}
		if then_env.reachable && else_env.reachable {
			ctx.preconds = prev_preconds;
		}
		if !then_env.reachable {
			*env = else_env;
		} else if !else_env.reachable {
			*env = then_env;
		} else {
			middle.sema.bounds.env.env.into.join(&then_env, &else_env);
			*env = then_env;
		}
		res.iv = middle.sema.bounds.domains.interval.join(tres.iv, eres.iv);
		res.kb = middle.sema.bounds.domains.kb.join(tres.kb, eres.kb);
		res
	}

	/// Helper `block_expr`.
			pub fn block(
		ctx *mut CheckCtx,
		env *mut middle.sema.bounds.env.Env,
		s front.aosoa.StmtId
	) CheckResult {
		let mut res = empty_result();
		if s.is_null() || !env.reachable {
			return res;
		}
		let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
		let body = a.stmt_body(s);
		for let mut i usize = 0; i < (body.len cast usize); i += 1 {
			stmt(ctx, env, .{ raw = a.span_get(body, i) });
			if !env.reachable {
				return res;
			}
		}
		let tail = a.stmt_tail_expr(s);
		if tail.is_valid() {
			return eval_expr(ctx, env, tail);
		}
		res
	}
	}

	fn record_ret(
		ctx *mut CheckCtx,
		iv middle.sema.bounds.domains.Interval,
		kb middle.sema.bounds.domains.KnownBits
	) {
		if !ctx.has_ret {
			ctx.ret_iv = iv;
			ctx.ret_kb = kb;
			ctx.has_ret = true;
		} else {
			ctx.ret_iv = middle.sema.bounds.domains.interval.join(ctx.ret_iv, iv);
			ctx.ret_kb = middle.sema.bounds.domains.kb.join(ctx.ret_kb, kb);
		}
	}

	/// Executes `fn_body_bounds`.
	pub fn fn_body_bounds(
		ctx *mut CheckCtx,
		env *mut middle.sema.bounds.env.Env,
		body front.aosoa.StmtId
	) {
		if body.is_null() || !env.reachable {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
		if a.stmt_kind(body) == front.aosoa.StmtKind.Block {
			let stmts = a.stmt_body(body);
			let tail = a.stmt_tail_expr(body);
			let n usize = stmts.len cast usize;
			let has_implicit_stmt = tail.is_null() && n > 0
				&& ctx.ret_ty != null
				&& !middle.types.is_ty.unit(ctx.ret_ty);
			let limit usize = if has_implicit_stmt { n - 1 } else { n };
			for let mut i usize = 0; i < limit; i += 1 {
				stmt(ctx, env, .{ raw = a.span_get(stmts, i) });
				if !env.reachable {
					return;
				}
			}
			if tail.is_valid() {
				let tr = eval_expr(ctx, env, tail);
				record_ret(ctx, tr.iv, tr.kb);
			} else if has_implicit_stmt {
				let last_s front.aosoa.StmtId = .{ raw = a.span_get(stmts, n - 1) };
				let lsk = a.stmt_kind(last_s);
				if lsk == .If {
					let tr = expr_kind.cond_if(ctx, env, last_s);
					if env.reachable {
						record_ret(ctx, tr.iv, tr.kb);
					}
				} else if lsk == .Block {
					let tr = expr_kind.block(ctx, env, last_s);
					if env.reachable {
						record_ret(ctx, tr.iv, tr.kb);
					}
				} else {
					stmt(ctx, env, last_s);
					if env.reachable {
						record_ret(
							ctx,
							middle.sema.bounds.domains.interval.top(ctx.ret_ty),
							middle.sema.bounds.domains.kb.top(ctx.ret_ty)
						);
					}
				}
			}
			return;
		}
		stmt(ctx, env, body);
	}

	/// Executes `stmt`.
	pub fn stmt(
		ctx *mut CheckCtx,
		env *mut middle.sema.bounds.env.Env,
		s front.aosoa.StmtId
	) {
		if s.is_null() || !env.reachable {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
		if a.stmt_expands(s) {
			stmt(ctx, env, a.expansion(s));
			return;
		}
		match a.stmt_kind(s) {
			.Block => {
				let body = a.stmt_body(s);
				for let mut i usize = 0; i < (body.len cast usize); i += 1 {
					stmt(ctx, env, .{ raw = a.span_get(body, i) });
					if !env.reachable {
						return;
					}
				}
				let tail = a.stmt_tail_expr(s);
				if tail.is_valid() {
					let _ = eval_expr(ctx, env, tail);
				}
			}
			.ExprStmt => {
				let _ = eval_expr(ctx, env, a.stmt_expr(s));
			}
			.VarDecl | .ConstDecl => {
				let vars = a.stmt_vars(s);
				for let mut i usize = 0; i < (vars.len cast usize); i += 1 {
					let v front.aosoa.VarDeclId = .{ raw = a.span_get(vars, i) };
					let vname []u8 = a.var_name(v);
					let vinit = a.var_init(v);
					let is_persistent_mut = a.var_flag(v, front.aosoa.attr_flag.var.MUTABLE)
						&& (a.var_flag(v, front.aosoa.attr_flag.var.STATIC)
						|| a.var_flag(v, front.aosoa.attr_flag.var.THREAD_LOCAL));
					if is_persistent_mut {
						let vty = middle.sema.bounds.env.resolve_check_type(a.var_inferred_ty(v));
						if vty != null {
							middle.sema.bounds.env.env.slot.set(
								env,
								vname,
								"",
								middle.sema.bounds.domains.interval.top(vty),
								middle.sema.bounds.domains.kb.top(vty)
							);
						}
						continue;
					}
					if vinit.is_valid() {
						if a.expr_kind(vinit) == front.aosoa.ExprKind.StructLit {
							let fnames = a.expr_field_names(vinit);
							let args = a.expr_args(vinit);
							let fi_len usize = if (fnames.len cast usize) < (args.len cast usize) {
								fnames.len cast usize
							} else {
								args.len cast usize
							};
							for let mut fi usize = 0; fi < fi_len; fi += 1 {
								let fr CheckResult = eval_expr(
									ctx,
									env,
									.{ raw = a.span_get(args, fi) }
								);
								middle.sema.bounds.env.env.slot.set(
									env,
									vname,
									a.str(.{ raw = a.span_get(fnames, fi) }),
									fr.iv,
									fr.kb
								);
							}
							continue;
						}
						let init_res = eval_expr(ctx, env, vinit);
						if a.expr_kind(vinit) == front.aosoa.ExprKind.Binary
							&& (a.expr_op(vinit) == .Add || a.expr_op(vinit) == .Sub)
							&& a.expr_op_variant(vinit) == front.token.OpVariant.Normal {
							let mut rn []u8 = "";
							let mut rf []u8 = "";
							if extract_var_key(a, a.expr_lhs(vinit), &rn, &rf) {
								let r_rhs = eval_expr(ctx, env, a.expr_rhs(vinit));
								if !r_rhs.iv.is_empty
									&& middle.sema.bounds.domains.bi.eq(
										r_rhs.iv.min,
										r_rhs.iv.max
									) {
									let delta middle.sema.bounds.domains.BigInt =
										if a.expr_op(vinit) == .Add {
										r_rhs.iv.min
									} else {
										middle.sema.bounds.domains.bi.neg(r_rhs.iv.min)
									};
									if middle.sema.bounds.env.env.assign_var_rel(
										env,
										vname,
										"",
										rn,
										rf,
										delta
									) {
										continue;
									}
								}
							}
						}
						middle.sema.bounds.env.env.slot.set(
							env,
							vname,
							"",
							init_res.iv,
							init_res.kb
						);
					}
				}
			}
			.If => {
				let cond = a.stmt_cond(s);
				let then_b = a.stmt_then_block(s);
				let else_b = a.stmt_else_block(s);
				let cr = eval_expr(ctx, env, cond);
				if cr.has_bool {
					if cr.bool_val {
						stmt(ctx, env, then_b);
					} else if else_b.is_valid() {
						stmt(ctx, env, else_b);
					}
					return;
				}
				let mark middle.sema.bounds.octagon.EnvArenaMark =
					middle.sema.bounds.octagon.slab_arena.mark(env.arena);
				let mut then_env = middle.sema.bounds.env.env.clone(env);
				let mut else_env = middle.sema.bounds.env.env.clone(env);
				narrow_cond(ctx, &then_env, cond, true);
				narrow_cond(ctx, &else_env, cond, false);
				let then_reach = then_env.reachable;
				let else_reach = else_env.reachable;
				if ctx.commit_proofs && s.is_valid() {
					a.set_stmt_flag(s, front.aosoa.stmt_flag.prune.THEN, !then_reach);
					a.set_stmt_flag(s, front.aosoa.stmt_flag.prune.ELSE, !else_reach);
				}
				let prev_preconds = ctx.preconds;
				ctx.preconds = null;
				if then_reach {
					stmt(ctx, &then_env, then_b);
				}
				if else_reach && else_b.is_valid() {
					stmt(ctx, &else_env, else_b);
				}
				if then_env.reachable && else_env.reachable {
					ctx.preconds = prev_preconds;
				}
				let mut res_env *mut middle.sema.bounds.env.Env = &then_env;
				if !then_env.reachable {
					res_env = &else_env;
				} else if else_env.reachable {
					middle.sema.bounds.env.env.into.join(&then_env, &else_env);
				}
				if !middle.sema.bounds.env.env.has_big(res_env) && !loop_envs_have_big(ctx) {
					middle.sema.bounds.env.env.into.copy(env, res_env);
					middle.sema.bounds.octagon.slab_arena.restore(env.arena, mark);
				} else {
					*env = *res_env;
				}
			}
			.For => {
				let finits = a.stmt_for_inits(s);
				let fcond = a.stmt_for_cond(s);
				let fsteps = a.stmt_for_steps(s);
				let lbody = a.stmt_loop_body(s);
				for let mut i usize = 0; i < (finits.len cast usize); i += 1 {
					stmt(ctx, env, .{ raw = a.span_get(finits, i) });
				}
				let prev_emit = ctx.emit_errors;
				let prev_commit = ctx.commit_proofs;
				let prev_break = ctx.loop_break_env;
				let prev_cont = ctx.loop_continue_env;
				ctx.preconds = null;
				ctx.emit_errors = false;
				ctx.commit_proofs = false;
				ctx.loop_break_env = null;

				let mark_for middle.sema.bounds.octagon.EnvArenaMark =
					middle.sema.bounds.octagon.slab_arena.mark(env.arena);
				let mut cur = middle.sema.bounds.env.env.clone(env);
				for let mut iter usize = 0; iter < 64; iter += 1 {
					let mut had_empty = false;
					for let mut p usize = 0; p < cur.num_packs; p += 1 {
						if cur.packs[p].is_empty {
							had_empty = true;
							break;
						}
					}
					let mark_iter middle.sema.bounds.octagon.EnvArenaMark =
						middle.sema.bounds.octagon.slab_arena.mark(env.arena);
					let mut cont_env = middle.sema.bounds.env.env.clone(&cur);
					cont_env.reachable = false;
					ctx.loop_continue_env = &cont_env;
					let mut body_env middle.sema.bounds.env.Env =
						middle.sema.bounds.env.env.clone(&cur);
					if fcond.is_valid() {
						narrow_cond(ctx, &body_env, fcond, true);
					}
					if body_env.reachable {
						stmt(ctx, &body_env, lbody);
						middle.sema.bounds.env.env.into.join(&body_env, &cont_env);
						for let mut i usize = 0; i < (fsteps.len cast usize) && body_env.reachable;
							i += 1 {
							let _ = eval_expr(ctx, &body_env, .{ raw = a.span_get(fsteps, i) });
						}
					}
					middle.sema.bounds.env.env.into.join(&body_env, env);
					let widened = middle.sema.bounds.env.env.into.widen(&cur, &body_env);
					if !had_empty && !middle.sema.bounds.env.env.has_big(&cur) {
						middle.sema.bounds.octagon.slab_arena.restore(env.arena, mark_iter);
					}
					if !widened {
						break;
					}
				}

				// Narrowing pass (only when loop has a condition)
				if fcond.is_valid() {
					let mark_n middle.sema.bounds.octagon.EnvArenaMark =
						middle.sema.bounds.octagon.slab_arena.mark(env.arena);
					let mut cont_n = middle.sema.bounds.env.env.clone(&cur);
					cont_n.reachable = false;
					ctx.loop_continue_env = &cont_n;
					let mut body_n = middle.sema.bounds.env.env.clone(&cur);
					narrow_cond(ctx, &body_n, fcond, true);
					if body_n.reachable {
						stmt(ctx, &body_n, lbody);
						middle.sema.bounds.env.env.into.join(&body_n, &cont_n);
						for let mut i usize = 0; i < (fsteps.len cast usize) && body_n.reachable;
							i += 1 {
							let _ = eval_expr(ctx, &body_n, .{ raw = a.span_get(fsteps, i) });
						}
					}
					middle.sema.bounds.env.env.into.join(&body_n, env);
					middle.sema.bounds.env.env.into.narrow(&cur, &body_n);
					if !middle.sema.bounds.env.env.has_big(&cur) {
						middle.sema.bounds.octagon.slab_arena.restore(env.arena, mark_n);
					}
				}

				// Final pass: collect break states on converged `cur` and emit diagnostics if
				// enabled
				ctx.emit_errors = prev_emit;
				ctx.commit_proofs = prev_commit;
				let mut break_env = middle.sema.bounds.env.env.clone(&cur);
				break_env.reachable = false;
				let mut cont_f = middle.sema.bounds.env.env.clone(&cur);
				cont_f.reachable = false;
				ctx.loop_break_env = &break_env;
				ctx.loop_continue_env = &cont_f;
				let mut final_body middle.sema.bounds.env.Env =
					middle.sema.bounds.env.env.clone(&cur);
				if fcond.is_valid() {
					if prev_emit {
						let _ = eval_expr(ctx, &cur, fcond);
					}
					narrow_cond(ctx, &final_body, fcond, true);
				}
				if final_body.reachable {
					stmt(ctx, &final_body, lbody);
					middle.sema.bounds.env.env.into.join(&final_body, &cont_f);
					for let mut i usize = 0; i < (fsteps.len cast usize) && final_body.reachable;
						i += 1 {
						let _ = eval_expr(ctx, &final_body, .{ raw = a.span_get(fsteps, i) });
					}
				}
				ctx.loop_break_env = prev_break;
				ctx.loop_continue_env = prev_cont;

				if fcond.is_valid() {
					narrow_cond(ctx, &cur, fcond, false);
				} else {
					cur.reachable = false;
				}
				middle.sema.bounds.env.env.into.join(&cur, &break_env);
				if !middle.sema.bounds.env.env.has_big(&cur) && !loop_envs_have_big(ctx) {
					middle.sema.bounds.env.env.into.copy(env, &cur);
					middle.sema.bounds.octagon.slab_arena.restore(env.arena, mark_for);
				} else {
					*env = cur;
				}
			}
			.Match => {
				let scrutinee = a.stmt_scrutinee(s);
				let scr_res = eval_expr(ctx, env, scrutinee);
				let scr_ty ?*mut middle.types.StType = if scrutinee.is_valid() {
					middle.sema.bounds.env.resolve_check_type(a.expr_sema_ty(scrutinee))
				} else {
					null
				};
				let scr_is_int bool = scr_ty != null
					&& middle.sema.bounds.domains.is_checked_int_type(scr_ty);
				let mut scr_name []u8 = "";
				let mut scr_field []u8 = "";
				let has_scr_var bool = scr_is_int
					&& extract_var_key(a, scrutinee, &scr_name, &scr_field);
				let mark_match middle.sema.bounds.octagon.EnvArenaMark =
					middle.sema.bounds.octagon.slab_arena.mark(env.arena);
				let mut out_env = middle.sema.bounds.env.env.clone(env);
				out_env.reachable = false;
				let prev_preconds = ctx.preconds;
				ctx.preconds = null;
				let mut all_arms_fallthrough = true;
				let arms = a.stmt_arms(s);
				for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
					let arm front.aosoa.MatchArmId = .{ raw = a.span_get(arms, i) };
					let mark_arm middle.sema.bounds.octagon.EnvArenaMark =
						middle.sema.bounds.octagon.slab_arena.mark(env.arena);
					let mut arm_env = middle.sema.bounds.env.env.clone(env);
					if scr_is_int && arm_env.reachable {
						let patterns = a.match_arm_patterns(arm);
						let plen usize = patterns.len cast usize;
						if plen == 1 {
							let pat front.aosoa.MatchPatternId = .{ raw = a.span_get(patterns, 0) };
							if a.match_pat_kind(pat) == front.aosoa.MatchPatternKind.Value {
								let pexpr = a.match_pat_expr(pat);
								let pr = eval_expr(ctx, &arm_env, pexpr);
								if !pr.iv.is_empty && !scr_res.iv.is_empty {
									let inter = middle.sema.bounds.domains.interval.meet(
										scr_res.iv,
										pr.iv
									);
									if inter.is_empty {
										arm_env.reachable = false;
									} else {
										middle.sema.bounds.env.env.add_rel_cmp(
											a,
											&arm_env,
											scrutinee,
											pexpr,
											front.token.Op.Eq,
											scr_res.iv,
											pr.iv
										);
									}
								}
							}
						} else if plen > 1 && has_scr_var {
							let mut all_val = true;
							let mut arm_iv = middle.sema.bounds.domains.interval.empty();
							let mut arm_kb = middle.sema.bounds.domains.kb.empty();
							for let mut pi usize = 0; pi < plen; pi += 1 {
								let pat front.aosoa.MatchPatternId =
									.{ raw = a.span_get(patterns, pi) };
								if a.match_pat_kind(pat) != front.aosoa.MatchPatternKind.Value {
									all_val = false;
									break;
								}
								let pr = eval_expr(ctx, &arm_env, a.match_pat_expr(pat));
								if pr.iv.is_empty {
									all_val = false;
									break;
								}
								arm_iv = if pi == 0 {
									pr.iv
								} else {
									middle.sema.bounds.domains.interval.join(arm_iv, pr.iv)
								};
								arm_kb = if pi == 0 {
									pr.kb
								} else {
									middle.sema.bounds.domains.kb.join(arm_kb, pr.kb)
								};
							}
							if all_val && !arm_iv.is_empty && !scr_res.iv.is_empty {
								let inter = middle.sema.bounds.domains.interval.meet(
									scr_res.iv,
									arm_iv
								);
								if inter.is_empty {
									arm_env.reachable = false;
								} else {
									middle.sema.bounds.env.env.slot.set(
										&arm_env,
										scr_name,
										scr_field,
										inter,
										arm_kb
									);
								}
							}
						}
					}
					let arm_body = a.match_arm_body(arm);
					if ctx.commit_proofs && arm_body.is_valid() {
						a.set_stmt_flag(
							arm_body,
							front.aosoa.stmt_flag.prune.SELF,
							!arm_env.reachable
						);
					}
					if arm_env.reachable {
						stmt(ctx, &arm_env, arm_body);
						if !arm_env.reachable {
							all_arms_fallthrough = false;
						}
					}
					middle.sema.bounds.env.env.into.join(&out_env, &arm_env);
					if !middle.sema.bounds.env.env.has_big(&out_env) {
						middle.sema.bounds.octagon.slab_arena.restore(env.arena, mark_arm);
					}
				}
				if all_arms_fallthrough && out_env.reachable {
					ctx.preconds = prev_preconds;
				}
				if !middle.sema.bounds.env.env.has_big(&out_env) && !loop_envs_have_big(ctx) {
					middle.sema.bounds.env.env.into.copy(env, &out_env);
					middle.sema.bounds.octagon.slab_arena.restore(env.arena, mark_match);
				} else {
					*env = out_env;
				}
			}
			.Return => {
				let rv = a.stmt_ret_val(s);
				if rv.is_valid() {
					let rr = eval_expr(ctx, env, rv);
					if !ctx.has_ret {
						ctx.ret_iv = rr.iv;
						ctx.ret_kb = rr.kb;
						ctx.has_ret = true;
					} else {
						ctx.ret_iv = middle.sema.bounds.domains.interval.join(ctx.ret_iv, rr.iv);
						ctx.ret_kb = middle.sema.bounds.domains.kb.join(ctx.ret_kb, rr.kb);
					}
				}
				env.reachable = false;
			}
			.Yield => {
				let rv = a.stmt_ret_val(s);
				if rv.is_valid() {
					let _ = eval_expr(ctx, env, rv);
				}
				env.reachable = false;
			}
			.Break => {
				record_loop_exit(ctx.loop_break_env, env);
				env.reachable = false;
			}
			.Continue => {
				record_loop_exit(ctx.loop_continue_env, env);
				env.reachable = false;
			}
			.Unreachable => {
				env.reachable = false;
			}
			.Defer => {
				stmt(ctx, env, a.stmt_defer_body(s));
			}
			.Asm => {
				let inputs = a.stmt_asm_inputs(s);
				for let mut i usize = 0; i < (inputs.len cast usize); i += 1 {
					let op front.aosoa.AsmOperandId = .{ raw = a.span_get(inputs, i) };
					let op_expr = a.asm_op_expr(op);
					if op_expr.is_valid() {
						let _ = eval_expr(ctx, env, op_expr);
					}
				}
				let outputs = a.stmt_asm_outputs(s);
				for let mut i usize = 0; i < (outputs.len cast usize); i += 1 {
					let op front.aosoa.AsmOperandId = .{ raw = a.span_get(outputs, i) };
					let op_expr = a.asm_op_expr(op);
					if op_expr.is_valid() {
						let mut on []u8 = "";
						let mut of []u8 = "";
						if extract_var_key(a, op_expr, &on, &of) {
							let op_ty ?*mut middle.types.StType =
								middle.sema.bounds.env.resolve_check_type(a.expr_sema_ty(op_expr));
							if op_ty != null {
								middle.sema.bounds.env.env.slot.set(
									env,
									on,
									of,
									middle.sema.bounds.domains.interval.top(op_ty),
									middle.sema.bounds.domains.kb.top(op_ty)
								);
							}
						} else {
							let _ = eval_expr(ctx, env, op_expr);
						}
					}
				}
			}
			_ => {}
		}
	}
}

/// Executes `narrow_cond`.
pub fn narrow_cond(
	ctx *mut CheckCtx,
	env *mut middle.sema.bounds.env.Env,
	cond front.aosoa.ExprId,
	truthy bool
) {
	if !env.reachable || cond.is_null() {
		return;
	}
	let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
	let lhs = a.expr_lhs(cond);
	let rhs = a.expr_rhs(cond);
	match a.expr_kind(cond) {
		.BoolLit => {
			let b = a.expr_bool_val(cond);
			if b != truthy {
				env.reachable = false;
			}
			return;
		}
		.Unary => {
			if std.str.eq(a.expr_unary_op(cond), "!") {
				narrow_cond(ctx, env, rhs, !truthy);
				return;
			}
		}
		.Binary => {
			let op = a.expr_op(cond);
			if op == .LogicalAnd {
				if truthy {
					narrow_cond(ctx, env, lhs, true);
					narrow_cond(ctx, env, rhs, true);
				} else {
					let mut e1 = middle.sema.bounds.env.env.clone(env);
					let mut e2 = middle.sema.bounds.env.env.clone(env);
					narrow_cond(ctx, &e1, lhs, false);
					narrow_cond(ctx, &e2, rhs, false);
					*env = middle.sema.bounds.env.env.join(&e1, &e2);
				}
				return;
			}
			if op == .LogicalOr {
				if !truthy {
					narrow_cond(ctx, env, lhs, false);
					narrow_cond(ctx, env, rhs, false);
				} else {
					let mut e1 = middle.sema.bounds.env.env.clone(env);
					let mut e2 = middle.sema.bounds.env.env.clone(env);
					narrow_cond(ctx, &e1, lhs, true);
					narrow_cond(ctx, &e2, rhs, true);
					*env = middle.sema.bounds.env.env.join(&e1, &e2);
				}
				return;
			}
			if cmp_op.is_cmp(op) {
				let eff_op front.token.Op = if truthy { op } else { cmp_op.negate(op) };
				let lr = eval_expr(ctx, env, lhs);
				let rr = eval_expr(ctx, env, rhs);
				middle.sema.bounds.env.env.add_rel_cmp(
					a,
					env,
					lhs,
					rhs,
					eff_op,
					lr.iv,
					rr.iv
				);
				return;
			}
		}
		_ => {}
	}
	let cr = eval_expr(ctx, env, cond);
	if cr.has_bool && cr.bool_val != truthy {
		env.reachable = false;
	}
}

/// Executes `eval_expr`.
pub fn eval_expr(
	ctx *mut CheckCtx,
	env *mut middle.sema.bounds.env.Env,
	e front.aosoa.ExprId
) CheckResult {
	let res = walk_node(ctx, env, e);
	if ctx.commit_proofs && e.is_valid() {
		let is_nonneg bool = !res.iv.is_empty
			&& middle.sema.bounds.domains.bi.ge(
				res.iv.min,
				middle.sema.bounds.domains.bi.zero()
			);
		ctx.aosoa.set_expr_flag(e, front.aosoa.expr_flag.is_proven.NONNEG, is_nonneg);
	}
	res
}

fn walk_node(
	ctx *mut CheckCtx,
	env *mut middle.sema.bounds.env.Env,
	e front.aosoa.ExprId
) CheckResult {
	let mut res = empty_result();
	if e.is_null() || !env.reachable {
		return res;
	}
	let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
	let ty ?*mut middle.types.StType = middle.sema.bounds.env.resolve_check_type(a.expr_sema_ty(e));
	if ty == null {
		return res;
	}
	if ty.kind == middle.types.TypeKind.Never {
		env.reachable = false;
		return res;
	}
	let eloc = a.expr_loc(e);
	let lhs = a.expr_lhs(e);
	let rhs = a.expr_rhs(e);

	match a.expr_kind(e) {
		.IntLit => {
			let iv = a.expr_int_val(e);
			let v = middle.sema.bounds.domains.bi.u64_ops.of(iv);
			if middle.sema.bounds.domains.is_checked_int_type(ty) {
				let ty_min middle.sema.bounds.domains.BigInt =
					middle.sema.bounds.domains.bi.type_bound.min(
					ty
				);
				let ty_max middle.sema.bounds.domains.BigInt =
					middle.sema.bounds.domains.bi.type_bound.max(
					ty
				);
				if middle.sema.bounds.domains.bi.lt(v, ty_min)
					|| middle.sema.bounds.domains.bi.gt(v, ty_max) {
					report_ub(
						ctx,
						eloc,
						"integer literal out of bounds for target type",
						front.log.DiagCode.OutOfBounds
					);
					res.iv = middle.sema.bounds.domains.interval.top(ty);
					res.kb = middle.sema.bounds.domains.kb.top(ty);
					return res;
				}
				a.set_expr_flag(e, front.aosoa.expr_flag.PROVEN_SAFE, true);
			}
			res.iv = middle.sema.bounds.domains.interval.constant(v);
			res.kb = middle.sema.bounds.domains.kb.constant(iv);
			return res;
		}
		.CharLit => {
			let ch = a.expr_char_val(e) cast u64;
			let v = middle.sema.bounds.domains.bi.u64_ops.of(ch);
			res.iv = middle.sema.bounds.domains.interval.constant(v);
			res.kb = middle.sema.bounds.domains.kb.constant(ch);
			return res;
		}
		.BoolLit => {
			let b = a.expr_bool_val(e);
			let v u64 = if b { 1 } else { 0 };
			res.iv = middle.sema.bounds.domains.interval.constant(
				middle.sema.bounds.domains.bi.u64_ops.of(v)
			);
			res.kb = middle.sema.bounds.domains.kb.constant(v);
			res.has_bool = true;
			res.bool_val = b;
			return res;
		}
		.Ident => {
			let ssym ?*opaque = a.expr_sema_sym(e);
			if ssym != null {
				let sym = ssym cast *middle.symbol.Symbol;
				if sym.has_const_value && !sym.const_value_is_float {
					let sty ?*mut middle.types.StType = sym.ty;
					if sty != null {
						if sty.kind == middle.types.TypeKind.Bool {
							let v u64 = if sym.const_bool_val { 1 } else { 0 };
							res.iv = middle.sema.bounds.domains.interval.constant(
								middle.sema.bounds.domains.bi.u64_ops.of(v)
							);
							res.kb = middle.sema.bounds.domains.kb.constant(v);
							res.has_bool = true;
							res.bool_val = sym.const_bool_val;
							return res;
						}
					}
					let cval middle.sema.bounds.domains.BigInt =
						if middle.sema.bounds.domains.type_info.is_signed(
						ty
					) {
						middle.sema.bounds.domains.bi.i64_ops.of(sym.const_int_val cast i64)
					} else {
						middle.sema.bounds.domains.bi.u64_ops.of(sym.const_int_val)
					};
					res.iv = middle.sema.bounds.domains.interval.constant(cval);
					res.kb = middle.sema.bounds.domains.kb.constant(sym.const_int_val);
					return res;
				}
			}
			let p = a.expr_path(e);
			if p.len == 1 {
				middle.sema.bounds.env.env.slot.get(
					env,
					a.str(.{ raw = a.span_get(p, 0) }),
					"",
					ty,
					&res.iv,
					&res.kb
				);
				return res;
			}
			res.iv = middle.sema.bounds.domains.interval.top(ty);
			res.kb = middle.sema.bounds.domains.kb.top(ty);
			return res;
		}
		.Member => {
			let mut n []u8 = "";
			let mut f []u8 = "";
			if extract_var_key(a, e, &n, &f) {
				middle.sema.bounds.env.env.slot.get(env, n, f, ty, &res.iv, &res.kb);
				return res;
			}
			let _ = eval_expr(ctx, env, lhs);
			res.iv = middle.sema.bounds.domains.interval.top(ty);
			res.kb = middle.sema.bounds.domains.kb.top(ty);
			return res;
		}
		.Unary => {
			let uop []u8 = a.expr_unary_op(e);
			if std.str.eq(uop, "-") && rhs.is_valid()
				&& a.expr_kind(rhs) == front.aosoa.ExprKind.IntLit {
				let v middle.sema.bounds.domains.BigInt = middle.sema.bounds.domains.bi.neg(
					middle.sema.bounds.domains.bi.u64_ops.of(a.expr_int_val(rhs))
				);
				if middle.sema.bounds.domains.is_checked_int_type(ty) {
					let ty_min middle.sema.bounds.domains.BigInt =
						middle.sema.bounds.domains.bi.type_bound.min(ty);
					let ty_max middle.sema.bounds.domains.BigInt =
						middle.sema.bounds.domains.bi.type_bound.max(ty);
					if middle.sema.bounds.domains.bi.lt(v, ty_min)
						|| middle.sema.bounds.domains.bi.gt(v, ty_max) {
						report_ub(
							ctx,
							eloc,
							"integer literal out of bounds for target type",
							front.log.DiagCode.OutOfBounds
						);
						res.iv = middle.sema.bounds.domains.interval.top(ty);
						res.kb = middle.sema.bounds.domains.kb.top(ty);
						return res;
					}
					a.set_expr_flag(e, front.aosoa.expr_flag.PROVEN_SAFE, true);
					a.set_expr_flag(rhs, front.aosoa.expr_flag.PROVEN_SAFE, true);
				}
				res.iv = middle.sema.bounds.domains.interval.constant(v);
				res.kb = middle.sema.bounds.domains.kb.constant(
					middle.sema.bounds.domains.bi.u64_ops.into(v)
				);
				return res;
			}
			let inner = eval_expr(ctx, env, rhs);
			if std.str.eq(uop, "-") {
				if middle.sema.bounds.domains.is_checked_int_type(ty)
					&& middle.sema.bounds.domains.type_info.is_signed(ty) {
					let ty_min middle.sema.bounds.domains.BigInt =
						middle.sema.bounds.domains.bi.type_bound.min(ty);
					if middle.sema.bounds.domains.bi.eq(inner.iv.min, ty_min)
						&& middle.sema.bounds.domains.bi.eq(inner.iv.max, ty_min) {
						report_ub(
							ctx,
							eloc,
							"definite integer overflow in unary negation",
							front.log.DiagCode.IntegerOverflow
						);
						res.iv = middle.sema.bounds.domains.interval.top(ty);
						res.kb = middle.sema.bounds.domains.kb.top(ty);
						return res;
					}
					if middle.sema.bounds.domains.bi.gt(inner.iv.min, ty_min) {
						a.set_expr_flag(e, front.aosoa.expr_flag.PROVEN_SAFE, true);
					}
				}
				res.iv = middle.sema.bounds.domains.interval.neg(inner.iv);
				res.kb = middle.sema.bounds.domains.kb.top(ty);
				return res;
			}
			if std.str.eq(uop, "~") {
				res.iv = middle.sema.bounds.domains.interval.top(ty);
				res.kb = middle.sema.bounds.domains.kb.not(inner.kb);
				middle.sema.bounds.domains.reduce_interval_bits(&res.iv, &res.kb, ty);
				return res;
			}
			if std.str.eq(uop, "!") && inner.has_bool {
				res.has_bool = true;
				res.bool_val = !inner.bool_val;
				return res;
			}
			res.iv = middle.sema.bounds.domains.interval.top(ty);
			res.kb = middle.sema.bounds.domains.kb.top(ty);
			return res;
		}
		.Binary => {
			let op = a.expr_op(e);
			if op == .LogicalAnd {
				let lr = eval_expr(ctx, env, lhs);
				if lr.has_bool && !lr.bool_val {
					res.has_bool = true;
					res.bool_val = false;
					return res;
				}
				let prev_preconds = ctx.preconds;
				if !(lr.has_bool && lr.bool_val) {
					ctx.preconds = null;
				}
				if env.num_packs == 0 {
					let rr = eval_expr(ctx, env, rhs);
					ctx.preconds = prev_preconds;
					if lr.has_bool && lr.bool_val && rr.has_bool {
						res.has_bool = true;
						res.bool_val = rr.bool_val;
					}
					return res;
				}
				let mut rhs_env = middle.sema.bounds.env.env.clone(env);
				narrow_cond(ctx, &rhs_env, lhs, true);
				let rr = eval_expr(ctx, &rhs_env, rhs);
				ctx.preconds = prev_preconds;
				if lr.has_bool && lr.bool_val && rr.has_bool {
					res.has_bool = true;
					res.bool_val = rr.bool_val;
				}
				return res;
			}
			if op == .LogicalOr {
				let lr = eval_expr(ctx, env, lhs);
				if lr.has_bool && lr.bool_val {
					res.has_bool = true;
					res.bool_val = true;
					return res;
				}
				let prev_preconds = ctx.preconds;
				if !(lr.has_bool && !lr.bool_val) {
					ctx.preconds = null;
				}
				if env.num_packs == 0 {
					let rr = eval_expr(ctx, env, rhs);
					ctx.preconds = prev_preconds;
					if lr.has_bool && !lr.bool_val && rr.has_bool {
						res.has_bool = true;
						res.bool_val = rr.bool_val;
					}
					return res;
				}
				let mut rhs_env = middle.sema.bounds.env.env.clone(env);
				narrow_cond(ctx, &rhs_env, lhs, false);
				let rr = eval_expr(ctx, &rhs_env, rhs);
				ctx.preconds = prev_preconds;
				if lr.has_bool && !lr.bool_val && rr.has_bool {
					res.has_bool = true;
					res.bool_val = rr.bool_val;
				}
				return res;
			}
			let lr = eval_expr(ctx, env, lhs);
			let rr = eval_expr(ctx, env, rhs);
			if cmp_op.is_cmp(op) {
				if !lr.iv.is_empty && !rr.iv.is_empty {
					// Check relational comparison if both are in same pack
					let mut diff_iv middle.sema.bounds.domains.Interval =
						middle.sema.bounds.domains.interval.empty();
					if query_relational_bin(a, env, lhs, rhs, true, &diff_iv) {
						let zero middle.sema.bounds.domains.BigInt =
							middle.sema.bounds.domains.bi.zero();
						match op {
							.Lt => {
								if middle.sema.bounds.domains.bi.lt(diff_iv.max, zero) {
									res.has_bool = true;
									res.bool_val = true;
								} else if middle.sema.bounds.domains.bi.ge(diff_iv.min, zero) {
									res.has_bool = true;
									res.bool_val = false;
								}
							}
							.Le => {
								if middle.sema.bounds.domains.bi.le(diff_iv.max, zero) {
									res.has_bool = true;
									res.bool_val = true;
								} else if middle.sema.bounds.domains.bi.gt(diff_iv.min, zero) {
									res.has_bool = true;
									res.bool_val = false;
								}
							}
							.Gt => {
								if middle.sema.bounds.domains.bi.gt(diff_iv.min, zero) {
									res.has_bool = true;
									res.bool_val = true;
								} else if middle.sema.bounds.domains.bi.le(diff_iv.max, zero) {
									res.has_bool = true;
									res.bool_val = false;
								}
							}
							.Ge => {
								if middle.sema.bounds.domains.bi.ge(diff_iv.min, zero) {
									res.has_bool = true;
									res.bool_val = true;
								} else if middle.sema.bounds.domains.bi.lt(diff_iv.max, zero) {
									res.has_bool = true;
									res.bool_val = false;
								}
							}
							_ => {}
						}
					} else {
						match op {
							.Lt => {
								if middle.sema.bounds.domains.bi.lt(lr.iv.max, rr.iv.min) {
									res.has_bool = true;
									res.bool_val = true;
								} else if middle.sema.bounds.domains.bi.ge(lr.iv.min, rr.iv.max) {
									res.has_bool = true;
									res.bool_val = false;
								}
							}
							.Le => {
								if middle.sema.bounds.domains.bi.le(lr.iv.max, rr.iv.min) {
									res.has_bool = true;
									res.bool_val = true;
								} else if middle.sema.bounds.domains.bi.gt(lr.iv.min, rr.iv.max) {
									res.has_bool = true;
									res.bool_val = false;
								}
							}
							.Gt => {
								if middle.sema.bounds.domains.bi.gt(lr.iv.min, rr.iv.max) {
									res.has_bool = true;
									res.bool_val = true;
								} else if middle.sema.bounds.domains.bi.le(lr.iv.max, rr.iv.min) {
									res.has_bool = true;
									res.bool_val = false;
								}
							}
							.Ge => {
								if middle.sema.bounds.domains.bi.ge(lr.iv.min, rr.iv.max) {
									res.has_bool = true;
									res.bool_val = true;
								} else if middle.sema.bounds.domains.bi.lt(lr.iv.max, rr.iv.min) {
									res.has_bool = true;
									res.bool_val = false;
								}
							}
							.Eq => {
								if middle.sema.bounds.domains.bi.eq(lr.iv.min, lr.iv.max)
									&& middle.sema.bounds.domains.bi.eq(rr.iv.min, rr.iv.max)
									&& middle.sema.bounds.domains.bi.eq(lr.iv.min, rr.iv.min) {
									res.has_bool = true;
									res.bool_val = true;
								} else if middle.sema.bounds.domains.bi.lt(lr.iv.max, rr.iv.min)
									|| middle.sema.bounds.domains.bi.gt(lr.iv.min, rr.iv.max) {
									res.has_bool = true;
									res.bool_val = false;
								}
							}
							.Ne => {
								if middle.sema.bounds.domains.bi.eq(lr.iv.min, lr.iv.max)
									&& middle.sema.bounds.domains.bi.eq(rr.iv.min, rr.iv.max)
									&& middle.sema.bounds.domains.bi.eq(lr.iv.min, rr.iv.min) {
									res.has_bool = true;
									res.bool_val = false;
								} else if middle.sema.bounds.domains.bi.lt(lr.iv.max, rr.iv.min)
									|| middle.sema.bounds.domains.bi.gt(lr.iv.min, rr.iv.max) {
									res.has_bool = true;
									res.bool_val = true;
								}
							}
							_ => {}
						}
					}
				}
				if ctx.commit_proofs && e.is_valid() {
					a.set_expr_flag(
						e,
						front.aosoa.expr_flag.is_proven.TRUE,
						res.has_bool && res.bool_val
					);
					a.set_expr_flag(
						e,
						front.aosoa.expr_flag.is_proven.FALSE,
						res.has_bool && !res.bool_val
					);
				}
				return res;
			}
			let opv = a.expr_op_variant(e);
			if middle.sema.bounds.domains.is_checked_int_type(ty) {
				// Record symbolic parameter precondition when applicable for O(1) call-site
				// checking
				let pc ?*mut front.aosoa.ValList<SymPrecond> = ctx.preconds;
				if !ctx.emit_errors && pc != null && ctx.fn_d.is_valid()
					&& (op == .Add || op == .Sub || op == .Mul)
					&& opv == front.token.OpVariant.Normal {
					let lp = find_param_index(a, ctx.fn_d, lhs);
					let rp = find_param_index(a, ctx.fn_d, rhs);
					if lp >= 0 && (rp >= 0 || (!rr.iv.is_empty
						&& middle.sema.bounds.domains.bi.eq(rr.iv.min, rr.iv.max))) {
						let _ = pc.push(
							&a.arena,
							.{
								op = op,
								ty = ty,
								lhs_param = lp,
								rhs_param = rp,
								rhs_const = rr.iv
							}
						);
					}
				}
				let mut rel_iv middle.sema.bounds.domains.Interval =
					middle.sema.bounds.domains.interval.empty();
				let has_rel bool = (op == .Add || op == .Sub)
					&& query_relational_bin(a, env, lhs, rhs, op == .Sub, &rel_iv);
				let rel_ptr ?*middle.sema.bounds.domains.Interval = if has_rel {
					(&rel_iv) cast ?*middle.sema.bounds.domains.Interval
				} else {
					null
				};
				return check.int_arith(
					ctx,
					e,
					op,
					opv,
					ty,
					lr.iv,
					lr.kb,
					rr.iv,
					rr.kb,
					rel_ptr
				);
			}
			res.iv = middle.sema.bounds.domains.interval.top(ty);
			res.kb = middle.sema.bounds.domains.kb.top(ty);
			return res;
		}
		.Assign => {
			let rr = eval_expr(ctx, env, rhs);
			let lhs_ty ?*mut middle.types.StType = if lhs.is_valid() {
				middle.sema.bounds.env.resolve_check_type(a.expr_sema_ty(lhs))
			} else {
				null
			};
			let final_iv = rr.iv;
			let final_kb = rr.kb;

			let mut ln []u8 = "";
			let mut lf []u8 = "";
			if extract_var_key(a, lhs, &ln, &lf) {
				if !a.expr_flag(e, front.aosoa.expr_flag.is_kind.COMPOUND_ASSIGN)
					&& lf.len == 0 && rhs.is_valid()
					&& a.expr_kind(rhs) == front.aosoa.ExprKind.StructLit {
					let fnames = a.expr_field_names(rhs);
					let rargs = a.expr_args(rhs);
					let fi_len usize = if (fnames.len cast usize) < (rargs.len cast usize) {
						fnames.len cast usize
					} else {
						rargs.len cast usize
					};
					for let mut fi usize = 0; fi < fi_len; fi += 1 {
						let fr CheckResult = eval_expr(ctx, env, .{ raw = a.span_get(rargs, fi) });
						middle.sema.bounds.env.env.slot.set(
							env,
							ln,
							a.str(.{ raw = a.span_get(fnames, fi) }),
							fr.iv,
							fr.kb
						);
					}
					return res;
				}
				if rhs.is_valid()
					&& a.expr_kind(rhs) == front.aosoa.ExprKind.Binary
					&& (a.expr_op(rhs) == .Add || a.expr_op(rhs) == .Sub)
					&& a.expr_op_variant(rhs) == front.token.OpVariant.Normal {
					let mut rn []u8 = "";
					let mut rf []u8 = "";
					if extract_var_key(a, a.expr_lhs(rhs), &rn, &rf) {
						let r_rhs = eval_expr(ctx, env, a.expr_rhs(rhs));
						if !r_rhs.iv.is_empty
							&& middle.sema.bounds.domains.bi.eq(r_rhs.iv.min, r_rhs.iv.max) {
							let delta middle.sema.bounds.domains.BigInt =
								if a.expr_op(rhs) == .Add {
								r_rhs.iv.min
							} else {
								middle.sema.bounds.domains.bi.neg(r_rhs.iv.min)
							};
							if middle.sema.bounds.env.env.assign_var_rel(
								env,
								ln,
								lf,
								rn,
								rf,
								delta
							) {
								if lhs_ty != null {
									middle.sema.bounds.env.env.slot.get(
										env,
										ln,
										lf,
										lhs_ty,
										&res.iv,
										&res.kb
									);
								}
								return res;
							}
						}
					}
				}
				middle.sema.bounds.env.env.slot.set(env, ln, lf, final_iv, final_kb);
			}
			res.iv = final_iv;
			res.kb = final_kb;
			return res;
		}
		.Cast => {
			let inner = eval_expr(ctx, env, lhs);
			let src_ty ?*mut middle.types.StType = if lhs.is_valid() {
				middle.sema.bounds.env.resolve_check_type(a.expr_sema_ty(lhs))
			} else {
				null
			};
			if !a.expr_flag(e, front.aosoa.expr_flag.is_kind.BITCAST)
				&& middle.sema.bounds.domains.is_checked_int_type(ty)
				&& src_ty != null
				&& middle.sema.bounds.domains.is_checked_int_type(src_ty) && !inner.iv.is_empty {
				res.iv = middle.sema.bounds.domains.interval.wrap(inner.iv, ty);
				res.kb = middle.sema.bounds.domains.kb.top(ty);
				middle.sema.bounds.domains.reduce_interval_bits(&res.iv, &res.kb, ty);
				return res;
			}
			res.iv = middle.sema.bounds.domains.interval.top(ty);
			res.kb = middle.sema.bounds.domains.kb.top(ty);
			return res;
		}
		.Mutcast | .Deref | .AddrOf => {
			let _ = eval_expr(ctx, env, lhs);
			res.iv = middle.sema.bounds.domains.interval.top(ty);
			res.kb = middle.sema.bounds.domains.kb.top(ty);
			return res;
		}
		.Call => {
			let _ = eval_expr(ctx, env, lhs);
			let args = a.expr_args(e);
			let n = args.len cast usize;
			let mut stack_ivs [16]middle.sema.bounds.domains.Interval;
			let mut stack_kbs [16]middle.sema.bounds.domains.KnownBits;
			let mut aivs [*]mut middle.sema.bounds.domains.Interval =
				(&stack_ivs[0]) cast [*]mut middle.sema.bounds.domains.Interval;
			let mut akbs [*]mut middle.sema.bounds.domains.KnownBits =
				(&stack_kbs[0]) cast [*]mut middle.sema.bounds.domains.KnownBits;
			if n > 0 {
				if n > 16 {
					let iraw *mut u8 = middle.sema.bounds.octagon.slab_arena.alloc(
						env.arena,
						n * @of.size(middle.sema.bounds.domains.Interval)
					);
					let kraw *mut u8 = middle.sema.bounds.octagon.slab_arena.alloc(
						env.arena,
						n * @of.size(middle.sema.bounds.domains.KnownBits)
					);
					aivs = iraw cast [*]mut middle.sema.bounds.domains.Interval;
					akbs = kraw cast [*]mut middle.sema.bounds.domains.KnownBits;
				}
				for let mut i usize = 0; i < n; i += 1 {
					let ar CheckResult = eval_expr(ctx, env, .{ raw = a.span_get(args, i) });
					aivs[i] = ar.iv;
					akbs[i] = ar.kb;
				}
			}
			res.iv = middle.sema.bounds.domains.interval.top(ty);
			res.kb = middle.sema.bounds.domains.kb.top(ty);
			ctx.on_call(ctx.driver, e, aivs, akbs, n, &res.iv, &res.kb);
			return res;
		}
		.If => {
			let blk = a.expr_block(e);
			if blk.is_valid() {
				return check.expr_kind.cond_if(ctx, env, blk);
			}
			return empty_result();
		}
		.Block => {
			let blk = a.expr_block(e);
			if blk.is_valid() {
				return check.expr_kind.block(ctx, env, blk);
			}
			return res;
		}
		.Match => {
			let blk = a.expr_block(e);
			if blk.is_valid() {
				check.stmt(ctx, env, blk);
			}
			res.iv = middle.sema.bounds.domains.interval.top(ty);
			res.kb = middle.sema.bounds.domains.kb.top(ty);
			return res;
		}
		.Index => {
			let _ = eval_expr(ctx, env, lhs);
			let idx_res = eval_expr(ctx, env, rhs);
			let idx_low = a.expr_index_low(e);
			if idx_low.is_valid() {
				let _ = eval_expr(ctx, env, idx_low);
				res.iv = middle.sema.bounds.domains.interval.top(ty);
				res.kb = middle.sema.bounds.domains.kb.top(ty);
				return res;
			}
			let lhs_ty ?*mut middle.types.StType = if lhs.is_valid() {
				middle.sema.bounds.env.resolve_check_type(a.expr_sema_ty(lhs))
			} else {
				null
			};
			if lhs_ty != null {
				if lhs_ty.kind == middle.types.TypeKind.Array && !idx_res.iv.is_empty {
					let zero middle.sema.bounds.domains.BigInt =
						middle.sema.bounds.domains.bi.zero();
					let len_bi middle.sema.bounds.domains.BigInt =
						middle.sema.bounds.domains.bi.u64_ops.of(lhs_ty.array_len cast u64);
					if middle.sema.bounds.domains.bi.lt(idx_res.iv.max, zero)
						|| middle.sema.bounds.domains.bi.ge(idx_res.iv.min, len_bi) {
						report_ub(
							ctx,
							eloc,
							"definite array index out of bounds",
							front.log.DiagCode.OutOfBounds
						);
					} else if middle.sema.bounds.domains.bi.ge(idx_res.iv.min, zero)
						&& middle.sema.bounds.domains.bi.lt(idx_res.iv.max, len_bi) {
						a.set_expr_flag(e, front.aosoa.expr_flag.PROVEN_SAFE, true);
					}
				} else if lhs_ty.kind == middle.types.TypeKind.Slice && !idx_res.iv.is_empty {
					let zero middle.sema.bounds.domains.BigInt =
						middle.sema.bounds.domains.bi.zero();
					if middle.sema.bounds.domains.bi.lt(idx_res.iv.max, zero) {
						report_ub(
							ctx,
							eloc,
							"definite negative slice index",
							front.log.DiagCode.OutOfBounds
						);
					}
				}
			}
			res.iv = middle.sema.bounds.domains.interval.top(ty);
			res.kb = middle.sema.bounds.domains.kb.top(ty);
			return res;
		}
		.Slice => {
			let _ = eval_expr(ctx, env, lhs);
			let zero = middle.sema.bounds.domains.bi.zero();
			let lo_res CheckResult = if rhs.is_valid() {
				eval_expr(ctx, env, rhs)
			} else {
				.{
					iv = middle.sema.bounds.domains.interval.constant(zero),
					kb = middle.sema.bounds.domains.kb.constant(0),
					has_bool = false,
					bool_val = false
				}
			};
			let lhs_ty ?*mut middle.types.StType = if lhs.is_valid() {
				middle.sema.bounds.env.resolve_check_type(a.expr_sema_ty(lhs))
			} else {
				null
			};
			let idx_low = a.expr_index_low(e);
			let hi_res CheckResult = if idx_low.is_valid() {
				eval_expr(ctx, env, idx_low)
			} else if lhs_ty != null {
				if lhs_ty.kind == middle.types.TypeKind.Array {
					let len_bi middle.sema.bounds.domains.BigInt =
						middle.sema.bounds.domains.bi.u64_ops.of(lhs_ty.array_len cast u64);
					.{
						iv = middle.sema.bounds.domains.interval.constant(len_bi),
						kb = middle.sema.bounds.domains.kb.constant(lhs_ty.array_len cast u64),
						has_bool = false,
						bool_val = false
					}
				} else {
					.{
						iv = middle.sema.bounds.domains.interval.top(null),
						kb = middle.sema.bounds.domains.kb.top(null),
						has_bool = false,
						bool_val = false
					}
				}
			} else {
				.{
					iv = middle.sema.bounds.domains.interval.top(null),
					kb = middle.sema.bounds.domains.kb.top(null),
					has_bool = false,
					bool_val = false
				}
			};
			if lhs_ty != null {
				if lhs_ty.kind == middle.types.TypeKind.Array
					&& !lo_res.iv.is_empty && !hi_res.iv.is_empty {
				let len_bi middle.sema.bounds.domains.BigInt =
					middle.sema.bounds.domains.bi.u64_ops.of(lhs_ty.array_len cast u64);
				let bad_lo bool = middle.sema.bounds.domains.bi.lt(lo_res.iv.max, zero)
					|| middle.sema.bounds.domains.bi.gt(lo_res.iv.min, len_bi);
				let bad_hi bool = middle.sema.bounds.domains.bi.lt(hi_res.iv.max, zero)
					|| middle.sema.bounds.domains.bi.gt(hi_res.iv.min, len_bi);
				let bad_ord = middle.sema.bounds.domains.bi.lt(hi_res.iv.max, lo_res.iv.min);
				if bad_lo || bad_hi || bad_ord {
					report_ub(
						ctx,
						eloc,
						"definite array slice bounds out of range",
						front.log.DiagCode.OutOfBounds
					);
				} else if middle.sema.bounds.domains.bi.ge(lo_res.iv.min, zero)
					&& middle.sema.bounds.domains.bi.le(lo_res.iv.max, hi_res.iv.min)
					&& middle.sema.bounds.domains.bi.le(hi_res.iv.max, len_bi) {
					a.set_expr_flag(e, front.aosoa.expr_flag.PROVEN_SAFE, true);
				}
				} else if lhs_ty.kind == middle.types.TypeKind.Slice
					&& !lo_res.iv.is_empty && !hi_res.iv.is_empty {
					if middle.sema.bounds.domains.bi.lt(lo_res.iv.max, zero)
						|| middle.sema.bounds.domains.bi.lt(hi_res.iv.max, zero)
						|| middle.sema.bounds.domains.bi.lt(hi_res.iv.max, lo_res.iv.min) {
						report_ub(
							ctx,
							eloc,
							"definite slice bounds out of range",
							front.log.DiagCode.OutOfBounds
						);
					}
				}
			}
			res.iv = middle.sema.bounds.domains.interval.top(ty);
			res.kb = middle.sema.bounds.domains.kb.top(ty);
			return res;
		}
		.StructLit | .ArrayLit | .VariantInit => {
			let args = a.expr_args(e);
			for let mut i usize = 0; i < (args.len cast usize); i += 1 {
				let _ = eval_expr(ctx, env, .{ raw = a.span_get(args, i) });
			}
			res.iv = middle.sema.bounds.domains.interval.top(ty);
			res.kb = middle.sema.bounds.domains.kb.top(ty);
			return res;
		}
		_ => {
			res.iv = middle.sema.bounds.domains.interval.top(ty);
			res.kb = middle.sema.bounds.domains.kb.top(ty);
			return res;
		}
	}
}
