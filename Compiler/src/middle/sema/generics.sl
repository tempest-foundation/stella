mod middle.sema.generics;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "middle/types.sl";
import "std/str.sl";

/// Represents the `GenericSubstEntry` data structure.
pub struct GenericSubstEntry {
	/// Stores the `name` field (name).
	pub name []u8,
	/// Stores the `is_const` field (is const).
	pub is_const bool,
	/// Stores the `ty` field (ty).
	pub ty *mut middle.types.StType,
	/// Stores the `const_val` field (const val).
	pub const_val i64,
	/// Abstract definition-time `GenericParamId.raw`, or `0` for concrete instantiation.
	pub gp_id u32
}

/// Type-set constraint helpers.
pub mod type_set_constraint {
	/// Executes `matches_type_set_constraint` (matches type set constraint).
	pub fn matches(
		ctx *front.aosoa.AoSoAContext,
		gp front.aosoa.GenericParamId,
		arg_ty ?*mut middle.types.StType
	) bool {
		if gp.is_null() || arg_ty == null {
			return true;
		}
		let ts = ctx.gparam_type_set(gp);
		if ts.len == 0 {
			return true;
		}
		let u *mut middle.types.StType = middle.types.underlying(arg_ty);
		if u.kind == middle.types.TypeKind.Poison {
			return true;
		}
		if u.kind == middle.types.TypeKind.TypeParam {
			return type_param.entails_set(ctx, gp, .{ raw = u.generic_param_id });
		}
		for let mut i usize = 0; i < (ts.len cast usize); i += 1 {
			let m front.aosoa.TypeSetMemberId = .{ raw = ctx.span_get(ts, i) };
			match ctx.tsm_kind(m) {
				.Sint => {
					if u.kind == middle.types.TypeKind.SInt
						|| u.kind == middle.types.TypeKind.IntLit {
						return true;
					}
				}
				.Uint => {
					if u.kind == middle.types.TypeKind.UInt
						|| u.kind == middle.types.TypeKind.IntLit {
						return true;
					}
				}
				.Float => {
					if u.kind == middle.types.TypeKind.Float
						|| u.kind == middle.types.TypeKind.FloatLit {
						return true;
					}
				}
				.Exact => { if std.str.eq(u.name, ctx.tsm_name(m)) { return true; } }
			}
		}
		false
	}

	/// Executes `check_type_set_constraint` (check type set constraint).
	pub fn check(
		diag *mut front.log.DiagState,
		ctx *front.aosoa.AoSoAContext,
		gp front.aosoa.GenericParamId,
		arg_ty ?*mut middle.types.StType,
		loc front.log.SourceLoc
	) bool {
		if gp.is_null() || arg_ty == null {
			return true;
		}
		let ts = ctx.gparam_type_set(gp);
		if ts.len == 0 {
			return true;
		}
		let u *mut middle.types.StType = middle.types.underlying(arg_ty);
		if u.kind == middle.types.TypeKind.Poison {
			return true;
		}
		if u.kind == middle.types.TypeKind.TypeParam {
			return type_param.entails_set(ctx, gp, .{ raw = u.generic_param_id });
		}
		for let mut i usize = 0; i < (ts.len cast usize); i += 1 {
			let m front.aosoa.TypeSetMemberId = .{ raw = ctx.span_get(ts, i) };
			match ctx.tsm_kind(m) {
				.Sint => {
					if u.kind == middle.types.TypeKind.SInt {
						return true;
					}
				}
				.Uint => {
					if u.kind == middle.types.TypeKind.UInt {
						return true;
					}
				}
				.Float => {
					if u.kind == middle.types.TypeKind.Float {
						return true;
					}
				}
				.Exact => {
					if std.str.eq(u.name, ctx.tsm_name(m)) {
						return true;
					}
				}
			}
		}
		front.log.report(
			diag,
			front.log.Level.Error,
			loc,
			"type argument does not satisfy generic type-set constraint",
			front.log.DiagCode.GenericConstraint
		);
		false
	}
}

/// Executes `lookup_generic_subst` (lookup generic subst).
pub fn lookup_generic_subst(
	subst ?*front.aosoa.ValList<GenericSubstEntry>,
	name []u8
) ?*mut middle.types.StType {
	if subst == null {
		return null;
	}
	let mut i = subst.len;
	for i > 0 {
		i -= 1;
		if !subst.data[i].is_const && std.str.eq(subst.data[i].name, name) {
			return subst.data[i].ty;
		}
	}
	null
}

/// Type-set capability helpers for rigid generic type parameters.
pub mod type_param {
	enum ExactPrimKind u8 {
		Sint,
		Uint,
		Float,
		Other
	}

	fn classify_exact(n []u8) ExactPrimKind {
		if std.str.eq(n, "isize") {
			return .Sint;
		}
		if std.str.eq(n, "usize") {
			return .Uint;
		}
		if std.str.eq(n, "f16") || std.str.eq(n, "f32")
			|| std.str.eq(n, "f64") || std.str.eq(n, "f128") {
			return .Float;
		}
		if n.len >= 2 && (n[0] == 'i' || n[0] == 'u') {
			let mut has_nonzero = false;
			for let mut i usize = 1; i < n.len; i += 1 {
				if n[i] < '0' || n[i] > '9' {
					return .Other;
				}
				if n[i] != '0' {
					has_nonzero = true;
				}
			}
			if has_nonzero {
				return if n[0] == 'i' { ExactPrimKind.Sint } else { ExactPrimKind.Uint };
			}
		}
		.Other
	}

	/// Type-set homogeneity predicates.
	pub mod all {
		/// Reports whether every member of `gp`'s type set is an integer type (`i` or `u`).
		pub fn int(ctx *front.aosoa.AoSoAContext, gp front.aosoa.GenericParamId) bool {
			if gp.is_null() {
				return false;
			}
			let ts = ctx.gparam_type_set(gp);
			if ts.len == 0 {
				return false;
			}
			for let mut i usize = 0; i < (ts.len cast usize); i += 1 {
				let m front.aosoa.TypeSetMemberId = .{ raw = ctx.span_get(ts, i) };
				match ctx.tsm_kind(m) {
					.Sint | .Uint => {}
					.Float => return false,
					.Exact => {
						let k = classify_exact(ctx.tsm_name(m));
						if k != .Sint && k != .Uint {
							return false;
						}
					}
				}
			}
			true
		}

		/// Reports whether every member of `gp`'s type set is a floating-point type (`f`).
		pub fn float(ctx *front.aosoa.AoSoAContext, gp front.aosoa.GenericParamId) bool {
			if gp.is_null() {
				return false;
			}
			let ts = ctx.gparam_type_set(gp);
			if ts.len == 0 {
				return false;
			}
			for let mut i usize = 0; i < (ts.len cast usize); i += 1 {
				let m front.aosoa.TypeSetMemberId = .{ raw = ctx.span_get(ts, i) };
				match ctx.tsm_kind(m) {
					.Float => {}
					.Sint | .Uint => return false,
					.Exact => {
						if classify_exact(ctx.tsm_name(m)) != .Float {
							return false;
						}
					}
				}
			}
			true
		}

		/// Reports whether every member of `gp`'s type set is arithmetic (`i`, `u`, or `f`).
		pub fn arith(ctx *front.aosoa.AoSoAContext, gp front.aosoa.GenericParamId) bool {
			if gp.is_null() {
				return false;
			}
			let ts = ctx.gparam_type_set(gp);
			if ts.len == 0 {
				return false;
			}
			for let mut i usize = 0; i < (ts.len cast usize); i += 1 {
				let m front.aosoa.TypeSetMemberId = .{ raw = ctx.span_get(ts, i) };
				match ctx.tsm_kind(m) {
					.Sint | .Uint | .Float => {}
					.Exact => {
						if classify_exact(ctx.tsm_name(m)) == .Other {
							return false;
						}
					}
				}
			}
			true
		}
	}

	/// Reports whether every member of `gp`'s type set supports `op` with `opv`.
	pub fn supports_op(
		ctx *front.aosoa.AoSoAContext,
		gp front.aosoa.GenericParamId,
		op front.token.Op,
		opv front.token.OpVariant
	) bool {
		match op {
			.Eq | .Ne | .Lt | .Le | .Gt | .Ge => return all.arith(ctx, gp),
			.Add | .Sub | .Mul => {
				if opv == front.token.OpVariant.Wrap || opv == front.token.OpVariant.Sat {
					return all.int(ctx, gp);
				}
				return all.arith(ctx, gp);
			}
			.Div | .Mod => return all.arith(ctx, gp),
			.BitAnd | .BitOr | .BitXor | .Shl | .Shr => return all.int(ctx, gp),
			_ => return false
		}
	}

	/// Reports whether `src_gp`'s type set is a subset of `dst_gp`'s type set.
	pub fn entails_set(
		ctx *front.aosoa.AoSoAContext,
		dst_gp front.aosoa.GenericParamId,
		src_gp front.aosoa.GenericParamId
	) bool {
		let dst_ts = ctx.gparam_type_set(dst_gp);
		if dst_ts.len == 0 {
			return true;
		}
		let src_ts = ctx.gparam_type_set(src_gp);
		if src_ts.len == 0 {
			return false;
		}
		for let mut si usize = 0; si < (src_ts.len cast usize); si += 1 {
			let sm front.aosoa.TypeSetMemberId = .{ raw = ctx.span_get(src_ts, si) };
			let sk = ctx.tsm_kind(sm);
			let mut covered = false;
			for let mut di usize = 0; di < (dst_ts.len cast usize); di += 1 {
				let dm front.aosoa.TypeSetMemberId = .{ raw = ctx.span_get(dst_ts, di) };
				let dk = ctx.tsm_kind(dm);
				if sk == dk {
					if sk != .Exact || std.str.eq(ctx.tsm_name(sm), ctx.tsm_name(dm)) {
						covered = true;
						break;
					}
				} else if sk == .Exact {
					let ek = classify_exact(ctx.tsm_name(sm));
					if (dk == .Sint && ek == .Sint)
						|| (dk == .Uint && ek == .Uint)
						|| (dk == .Float && ek == .Float) {
						covered = true;
						break;
					}
				}
			}
			if !covered {
				return false;
			}
		}
		true
	}
}
