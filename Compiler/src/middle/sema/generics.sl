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
				.Exact => {
					if type_param.exact_matches(u, ctx.tsm_name(m), true) {
						return true;
					}
				}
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
			if type_param.entails_set(ctx, gp, .{ raw = u.generic_param_id }) {
				return true;
			}
			front.log.report(
				diag,
				front.log.Level.Error,
				loc,
				"type argument does not satisfy generic type-set constraint",
				front.log.DiagCode.GenericConstraint
			);
			return false;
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
					if type_param.exact_matches(u, ctx.tsm_name(m), false) {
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

	fn parse_exact_prim(n []u8, out_width *mut i32) ExactPrimKind {
		*out_width = 0;
		if std.str.eq(n, "isize") {
			*out_width = -1;
			return .Sint;
		}
		if std.str.eq(n, "usize") {
			*out_width = -1;
			return .Uint;
		}
		if std.str.eq(n, "f16") {
			*out_width = 16;
			return .Float;
		}
		if std.str.eq(n, "f32") {
			*out_width = 32;
			return .Float;
		}
		if std.str.eq(n, "f64") {
			*out_width = 64;
			return .Float;
		}
		if std.str.eq(n, "f128") {
			*out_width = 128;
			return .Float;
		}
		if n.len >= 2 && (n[0] == 'i' || n[0] == 'u') {
			let mut w u64 = 0;
			for let mut i usize = 1; i < n.len; i += 1 {
				if n[i] < '0' || n[i] > '9' {
					return .Other;
				}
				let d u64 = (n[i] - '0') cast u64;
				if w > ((0x7FFFFFFF cast u64) - d) / 10 {
					return .Other;
				}
				w = w * 10 + d;
			}
			if w > 0 {
				*out_width = w cast i32;
				return if n[0] == 'i' { ExactPrimKind.Sint } else { ExactPrimKind.Uint };
			}
		}
		.Other
	}

	fn classify_exact(n []u8) ExactPrimKind {
		let mut w i32 = 0;
		parse_exact_prim(n, &w)
	}

	/// Reports whether concrete type `u` matches exact type-set member `name`.
	pub fn exact_matches(
		u *mut middle.types.StType,
		name []u8,
		allow_lit bool
	) bool {
		if std.str.eq(name, "bool") {
			return u.kind == middle.types.TypeKind.Bool;
		}
		let mut w i32 = 0;
		let ek = parse_exact_prim(name, &w);
		match ek {
			.Sint => {
				if allow_lit && u.kind == middle.types.TypeKind.IntLit {
					return true;
				}
				if u.kind != middle.types.TypeKind.SInt {
					return false;
				}
				if w < 0 {
					return std.str.eq(u.name, "isize");
				}
				return u.width == w;
			}
			.Uint => {
				if allow_lit && u.kind == middle.types.TypeKind.IntLit {
					return true;
				}
				if u.kind != middle.types.TypeKind.UInt {
					return false;
				}
				if w < 0 {
					return std.str.eq(u.name, "usize");
				}
				return u.width == w;
			}
			.Float => {
				if allow_lit && u.kind == middle.types.TypeKind.FloatLit {
					return true;
				}
				return u.kind == middle.types.TypeKind.Float && u.width == w;
			}
			.Other => return std.str.eq(u.name, name)
		}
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
		/// Reports whether every member of `gp`'s type set supports equality (`==`, `!=`).
		pub fn eq(ctx *front.aosoa.AoSoAContext, gp front.aosoa.GenericParamId) bool {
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
						let n = ctx.tsm_name(m);
						if classify_exact(n) == .Other && !std.str.eq(n, "bool") {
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
			.Eq | .Ne => return all.eq(ctx, gp),
			.Lt | .Le | .Gt | .Ge => return all.arith(ctx, gp),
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

	fn is_exact_atomic_int(n []u8) bool {
		std.str.eq(n, "i8") || std.str.eq(n, "i16") || std.str.eq(n, "i32")
			|| std.str.eq(n, "i64") || std.str.eq(n, "isize")
			|| std.str.eq(n, "u8") || std.str.eq(n, "u16") || std.str.eq(n, "u32")
			|| std.str.eq(n, "u64") || std.str.eq(n, "usize")
	}

	/// Reports whether every member of `gp`'s type set supports atomic operation `k`.
	pub fn supports_atomic(
		ctx *front.aosoa.AoSoAContext,
		gp front.aosoa.GenericParamId,
		k front.aosoa.ExprKind
	) bool {
		if gp.is_null() {
			return false;
		}
		let ts = ctx.gparam_type_set(gp);
		if ts.len == 0 {
			return false;
		}
		let allow_bool bool = k != front.aosoa.ExprKind.AtomicFetchAdd
			&& k != front.aosoa.ExprKind.AtomicFetchSub;
		for let mut i usize = 0; i < (ts.len cast usize); i += 1 {
			let m front.aosoa.TypeSetMemberId = .{ raw = ctx.span_get(ts, i) };
			match ctx.tsm_kind(m) {
				.Sint | .Uint | .Float => return false,
				.Exact => {
					let n = ctx.tsm_name(m);
					if !is_exact_atomic_int(n) && !(allow_bool && std.str.eq(n, "bool")) {
						return false;
					}
				}
			}
		}
		true
	}

	fn exact_names_overlap(a []u8, b []u8) bool {
		if std.str.eq(a, b) {
			return true;
		}
		if (std.str.eq(a, "usize") && (std.str.eq(b, "u32") || std.str.eq(b, "u64")))
			|| (std.str.eq(b, "usize") && (std.str.eq(a, "u32") || std.str.eq(a, "u64"))) {
			return true;
		}
		if (std.str.eq(a, "isize") && (std.str.eq(b, "i32") || std.str.eq(b, "i64")))
			|| (std.str.eq(b, "isize") && (std.str.eq(a, "i32") || std.str.eq(a, "i64"))) {
			return true;
		}
		false
	}

	/// Reports whether `gp_a` and `gp_b` have overlapping type-set constraints.
	pub fn sets_overlap(
		ctx *front.aosoa.AoSoAContext,
		gp_a front.aosoa.GenericParamId,
		gp_b front.aosoa.GenericParamId
	) bool {
		let tsa = ctx.gparam_type_set(gp_a);
		let tsb = ctx.gparam_type_set(gp_b);
		if tsa.len == 0 || tsb.len == 0 {
			return true;
		}
		for let mut i usize = 0; i < (tsa.len cast usize); i += 1 {
			let ma front.aosoa.TypeSetMemberId = .{ raw = ctx.span_get(tsa, i) };
			let ka = ctx.tsm_kind(ma);
			for let mut j usize = 0; j < (tsb.len cast usize); j += 1 {
				let mb front.aosoa.TypeSetMemberId = .{ raw = ctx.span_get(tsb, j) };
				let kb = ctx.tsm_kind(mb);
				if ka == kb {
					if ka != .Exact || exact_names_overlap(ctx.tsm_name(ma), ctx.tsm_name(mb)) {
						return true;
					}
				} else if ka == .Exact {
					let ek = classify_exact(ctx.tsm_name(ma));
					if (kb == .Sint && ek == .Sint)
						|| (kb == .Uint && ek == .Uint)
						|| (kb == .Float && ek == .Float) {
						return true;
					}
				} else if kb == .Exact {
					let ek = classify_exact(ctx.tsm_name(mb));
					if (ka == .Sint && ek == .Sint)
						|| (ka == .Uint && ek == .Uint)
						|| (ka == .Float && ek == .Float) {
						return true;
					}
				}
			}
		}
		false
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
