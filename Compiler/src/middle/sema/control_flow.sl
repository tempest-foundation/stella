mod middle.sema.control_flow;
import "front/aosoa.sl";
import "front/log.sl";
import "middle/types.sl";

/// Statement control-flow predicates.
pub mod stmt {
	/// Executes `always_returns` (stmt always returns).
	pub fn returns(ctx *front.aosoa.AoSoAContext, s front.aosoa.StmtId) bool {
		always_exits(ctx, s, false)
	}

	/// Returns whether execution leaves the containing block before its next statement.
	pub fn exits_block(ctx *front.aosoa.AoSoAContext, s front.aosoa.StmtId) bool {
		always_exits(ctx, s, true)
	}

	/// Helper `has_break`.
	pub fn has_break(ctx *front.aosoa.AoSoAContext, s front.aosoa.StmtId) bool {
		if s.is_null() {
			return false;
		}
		if ctx.stmt_expands(s) {
			return has_break(ctx, ctx.expansion(s));
		}
		match ctx.stmt_kind(s) {
			.Break => return true,
			.For => return false,
			.Block => {
				let body = ctx.stmt_body(s);
				for let mut i usize = 0; i < (body.len cast usize); i += 1 {
					if has_break(ctx, .{ raw = ctx.span_get(body, i) }) {
						return true;
					}
				}
				return false;
			}
			.If => {
				return has_break(ctx, ctx.stmt_then_block(s))
					|| has_break(ctx, ctx.stmt_else_block(s));
			}
			.Match => {
				let arms = ctx.stmt_arms(s);
				for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
					let arm front.aosoa.MatchArmId = .{ raw = ctx.span_get(arms, i) };
					if has_break(ctx, ctx.match_arm_body(arm)) {
						return true;
					}
				}
				return false;
			}
			_ => return false
		}
	}

	/// Helper `always_exits`.
	pub fn always_exits(
		ctx *front.aosoa.AoSoAContext,
		s front.aosoa.StmtId,
		loop_exits bool
	) bool {
		if s.is_null() {
			return false;
		}
		if ctx.stmt_expands(s) {
			let exp = ctx.expansion(s);
			if exp.is_null() && ctx.stmt_kind(s) == .If {
				return true;
			}
			return always_exits(ctx, exp, loop_exits);
		}
		match ctx.stmt_kind(s) {
			.Return | .Yield | .Unreachable => return true,
			.ExprStmt => return expr_always_diverges(ctx, ctx.stmt_expr(s)),
			.Break | .Continue => return loop_exits,
			.For => return is_unconditional_loop(ctx, s) && !has_break(ctx, ctx.stmt_loop_body(s)),
			.Block => {
				let tail = ctx.stmt_tail_expr(s);
				if tail.is_valid() && (!loop_exits || expr_always_diverges(ctx, tail)) {
					return true;
				}
				let body = ctx.stmt_body(s);
				for let mut i usize = 0; i < (body.len cast usize); i += 1 {
					if always_exits(ctx, .{ raw = ctx.span_get(body, i) }, loop_exits) {
						return true;
					}
				}
				return false;
			}
			.If => {
				let eb = ctx.stmt_else_block(s);
				return eb.is_valid()
					&& always_exits(ctx, ctx.stmt_then_block(s), loop_exits)
					&& always_exits(ctx, eb, loop_exits);
			}
			.Match => {
				let arms = ctx.stmt_arms(s);
				if arms.len == 0 {
					return false;
				}
				for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
					let arm front.aosoa.MatchArmId = .{ raw = ctx.span_get(arms, i) };
					if !always_exits(ctx, ctx.match_arm_body(arm), loop_exits) {
						return false;
					}
				}
				return true;
			}
			_ => return false
		}
	}
}

fn expr_always_diverges(ctx *front.aosoa.AoSoAContext, e front.aosoa.ExprId) bool {
	if e.is_null() {
		return false;
	}
	if ctx.expr_kind(e) == front.aosoa.ExprKind.RtTrap {
		return true;
	}
	let ty_ptr ?*opaque = ctx.expr_sema_ty(e);
	if ty_ptr != null {
		let ty *mut middle.types.StType = (ty_ptr mutcast) cast *mut middle.types.StType;
		if middle.types.underlying(ty).kind == middle.types.TypeKind.Never {
			return true;
		}
	}
	false
}

fn is_unconditional_loop(ctx *front.aosoa.AoSoAContext, s front.aosoa.StmtId) bool {
	let cond = ctx.stmt_for_cond(s);
	if cond.is_null() {
		return true;
	}
	ctx.expr_kind(cond) == front.aosoa.ExprKind.BoolLit && ctx.expr_bool_val(cond)
}
