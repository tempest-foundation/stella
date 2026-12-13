mod middle.sema.const_eval;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "middle/sema/bounds/domains.sl";
import "middle/symbol.sl";
import "middle/types.sl";
import "std/str.sl";

/// Enumerates `ConstKind` variants.
pub enum ConstKind u8 {
	Invalid,
	Int,
	Float,
	Bool,
	Str,
	Type,
	Null,
	Sym
}

/// Represents the `ConstVal` data structure.
pub struct ConstVal {
	/// Stores the `kind` field (kind).
	pub kind ConstKind,
	/// Stores the `int_val` field (int val).
	pub int_val u64,
	/// Stores the `flt_val` field (flt val).
	pub flt_val f64,
	/// Stores the `bool_val` field (bool val).
	pub bool_val bool,
	/// Stores the `str_val` field (str val).
	pub str_val []u8,
	/// Stores the `type_val` field (type val).
	pub type_val ?*mut middle.types.StType
}

/// Constant value constructors.
pub mod make_const {
	/// Executes `invalid_const` (invalid const).
	pub fn invalid() ConstVal {
		.{
			kind = ConstKind.Invalid,
			int_val = 0,
			flt_val = 0.0,
			bool_val = false,
			str_val = "",
			type_val = null
		}
	}

	pub fn integer(v u64) ConstVal {
		.{
			kind = ConstKind.Int,
			int_val = v,
			flt_val = 0.0,
			bool_val = false,
			str_val = "",
			type_val = null
		}
	}

	pub fn floating(v f64) ConstVal {
		.{
			kind = ConstKind.Float,
			int_val = 0,
			flt_val = v,
			bool_val = false,
			str_val = "",
			type_val = null
		}
	}

	pub fn boolean(v bool) ConstVal {
		.{
			kind = ConstKind.Bool,
			int_val = if v { 1 } else { 0 },
			flt_val = 0.0,
			bool_val = v,
			str_val = "",
			type_val = null
		}
	}

	pub fn string(v []u8) ConstVal {
		.{
			kind = ConstKind.Str,
			int_val = 0,
			flt_val = 0.0,
			bool_val = false,
			str_val = v,
			type_val = null
		}
	}

	pub fn ty(t ?*mut middle.types.StType) ConstVal {
		.{
			kind = ConstKind.Type,
			int_val = 0,
			flt_val = 0.0,
			bool_val = false,
			str_val = "",
			type_val = t
		}
	}

	pub fn null_value() ConstVal {
		.{
			kind = ConstKind.Null,
			int_val = 0,
			flt_val = 0.0,
			bool_val = false,
			str_val = "",
			type_val = null
		}
	}

	pub fn sym() ConstVal {
		.{
			kind = ConstKind.Sym,
			int_val = 0,
			flt_val = 0.0,
			bool_val = false,
			str_val = "",
			type_val = null
		}
	}
}

mod const_val {
	fn is_concrete_int(ty ?*middle.types.StType) bool {
		if ty == null {
			return false;
		}
		let u = middle.types.underlying((ty mutcast) cast *mut middle.types.StType);
		u.kind == .UInt || u.kind == .SInt
	}

	fn infer_int_type_depth(
		env *ConstEvalEnv,
		e front.aosoa.ExprId,
		depth i32
	) ?*middle.types.StType {
		if e.is_null() || depth > 16 {
			return null;
		}
		let ctx = env.ctx;
		let sema_ty = ctx.expr_sema_ty(e);
		if sema_ty != null {
			let st = sema_ty cast *middle.types.StType;
			if is_concrete_int(st) {
				return st;
			}
		}
		match ctx.expr_kind(e) {
			.Ident | .Member => {
				let sym = lookup_const_sym(env, e);
				if sym != null && is_concrete_int(sym.ty) {
					return sym.ty;
				}
			}
			.Sizeof | .Alignof | .Bitsof | .Offsetof | .LenOf => {
				let tx = env.tx;
				if tx != null {
					return tx.usize_t;
				}
			}
			.Binary => {
				let lt = infer_int_type_depth(env, ctx.expr_lhs(e), depth + 1);
				if lt != null {
					return lt;
				}
				return infer_int_type_depth(env, ctx.expr_rhs(e), depth + 1);
			}
			.Unary => return infer_int_type_depth(env, ctx.expr_rhs(e), depth + 1),
			_ => {}
		}
		null
	}

	/// Resolves `e`'s integer type for const eval, falling back to `expected_ty` or `i64`.
	pub fn int_type(
		env *ConstEvalEnv,
		e front.aosoa.ExprId,
		use_expected bool
	) ?*middle.types.StType {
		let inferred = infer_int_type_depth(env, e, 0);
		if inferred != null {
			return inferred;
		}
		if use_expected && is_concrete_int(env.expected_ty) {
			return env.expected_ty;
		}
		let sema_ty = env.ctx.expr_sema_ty(e);
		if sema_ty != null {
			return sema_ty cast *middle.types.StType;
		}
		let tx = env.tx;
		if tx != null {
			return tx.sint(64);
		}
		null
	}

	pub fn from_sym(
		env *ConstEvalEnv,
		sym ?*middle.symbol.Symbol,
		depth i32
	) ConstVal {
		if sym == null {
			return make_const.invalid();
		}
		if sym.has_const_value {
			if sym.const_value_is_str {
				return make_const.string(sym.comptime_str_val);
			}
			if sym.const_value_is_float {
				return make_const.floating(sym.const_flt_val);
			}
			let ty ?*middle.types.StType = sym.ty;
			if ty != null && ty.kind == middle.types.TypeKind.Bool {
				return make_const.boolean(sym.const_bool_val);
			}
			return make_const.integer(sym.const_int_val);
		}
		if sym.kind == middle.symbol.SymKind.Const && sym.glob.is_valid()
			&& env.ctx.global_init(sym.glob).is_valid() {
			return eval.expr_depth(
				env,
				env.ctx.global_init(sym.glob),
				depth + 1
			);
		}
		make_const.invalid()
	}
}

struct ConstEvalEnv {
	diag *mut front.log.DiagState,
	ctx *front.aosoa.AoSoAContext,
	scopes ?*mut middle.symbol.ScopeStack,
	tx ?*mut middle.types.TypeContext,
	expected_ty ?*middle.types.StType,
	lookup_ctx ?*opaque,
	lookup_fn fn(*opaque, front.aosoa.ExprId) ?*middle.symbol.Symbol
}

fn noop_lookup(_ *opaque, _ front.aosoa.ExprId) ?*middle.symbol.Symbol {
	null
}

fn lookup_const_sym(env *ConstEvalEnv, e front.aosoa.ExprId) ?*middle.symbol.Symbol {
	let sema ?*opaque = env.ctx.expr_sema_sym(e);
	if sema != null {
		return sema cast *middle.symbol.Symbol;
	}
	if env.lookup_ctx != null {
		return env.lookup_fn(env.lookup_ctx, e);
	}
	null
}

/// Constant expression evaluation helpers.
pub mod eval {
	/// Helper `const_block`.
	pub fn block(
		env *ConstEvalEnv,
		s front.aosoa.StmtId,
		depth i32
	) ConstVal {
		let diag *mut front.log.DiagState = env.diag;
		let ctx *front.aosoa.AoSoAContext = env.ctx;
		let scopes ?*mut middle.symbol.ScopeStack = env.scopes;
		let tx ?*mut middle.types.TypeContext = env.tx;
		if s.is_null() || depth > 32 {
			return make_const.invalid();
		}
		let kind = ctx.stmt_kind(s);
		if kind == .If && ctx.stmt_expands(s) {
			let cond = expr_depth(env, ctx.stmt_cond(s), depth + 1);
			if cond.kind != .Bool {
				return make_const.invalid();
			}
			let selected front.aosoa.StmtId = if cond.bool_val {
				ctx.stmt_then_block(s)
			} else {
				ctx.stmt_else_block(s)
			};
			return block(env, selected, depth + 1);
		}
		if kind != .Block {
			return make_const.invalid();
		}
		if scopes != null {
			let _ = scopes.enter();
		}
		defer {
			if scopes != null {
				scopes.leave();
			}
		}
		let tail = ctx.stmt_tail_expr(s);
		let body = ctx.stmt_body(s);
		for let mut i usize = 0; i < (body.len cast usize); i += 1 {
			let child front.aosoa.StmtId = .{ raw = ctx.span_get(body, i) };
			let child_kind = ctx.stmt_kind(child);
			if tail.is_null() && i + 1 == (body.len cast usize)
				&& (child_kind == .Block || child_kind == .If) {
				return block(env, child, depth + 1);
			}
			if (child_kind != .VarDecl
				&& child_kind != .ConstDecl) || scopes == null || tx == null {
				return make_const.invalid();
			}
			let vars = ctx.stmt_vars(child);
			for let mut j usize = 0; j < (vars.len cast usize); j += 1 {
				let var front.aosoa.VarDeclId = .{ raw = ctx.span_get(vars, j) };
				let init = ctx.var_init(var);
				let value = expr_depth(env, init, depth + 1);
				if value.kind == .Invalid {
					return value;
				}
				let mut sym middle.symbol.Symbol =
					middle.symbol.Symbol.new(.Const, ctx.var_name(var), ctx.var_loc(var));
				sym.ty = if value.kind == .Bool {
					tx.bool_t
				} else if value.kind == .Str {
					tx.slice(tx.uint(8), false, false)
				} else {
					tx.isize_t
				};
				sym.has_const_value = true;
				sym.const_int_val = value.int_val;
				sym.const_bool_val = value.bool_val;
				sym.const_flt_val = value.flt_val;
				sym.const_value_is_float = value.kind == .Float;
				sym.const_value_is_str = value.kind == .Str;
				sym.comptime_str_val = value.str_val;
				if scopes.define(sym) == null {
					return make_const.invalid();
				}
			}
		}
		expr_depth(env, tail, depth + 1)
	}

	/// Helper `const_expr_depth`.
	pub fn expr_depth(
		env *ConstEvalEnv,
		e front.aosoa.ExprId,
		depth i32
	) ConstVal {
		let diag *mut front.log.DiagState = env.diag;
		let ctx *front.aosoa.AoSoAContext = env.ctx;
		let scopes ?*mut middle.symbol.ScopeStack = env.scopes;
		let tx ?*mut middle.types.TypeContext = env.tx;
		if e.is_null() {
			return make_const.invalid();
		}
		if depth > 32 {
			front.log.report(
				diag,
				front.log.Level.Error,
				ctx.expr_loc(e),
				"circular dependency in constant definition",
				front.log.DiagCode.InvalidConstant
			);
			return make_const.invalid();
		}
		match ctx.expr_kind(e) {
			.If | .Block => {
				let stmt = ctx.expr_block(e);
				if stmt.is_valid() && ctx.stmt_flag(stmt, front.aosoa.stmt_flag.EXPAND) {
					return block(env, stmt, depth + 1);
				}
				return make_const.invalid();
			}
			.TypeValue | .FnRet => {
				let s ?*opaque = ctx.expr_sema_sym(e);
				if s != null {
					return make_const.ty((s mutcast) cast *mut middle.types.StType);
				}
				return make_const.invalid();
			}
			.ModDecl => {
				if ctx.expr_sema_sym(e) != null {
					return make_const.sym();
				}
				return make_const.null_value();
			}
			.NullLit => {
				return make_const.null_value();
			}
			.LenOf | .Sizeof | .Alignof | .Bitsof => {
				if !ctx.expr_flag(e, front.aosoa.expr_flag.CONSTANT_LENGTH) {
					return make_const.invalid();
				}
				return make_const.integer(ctx.expr_int_val(e));
			}
			.IntLit => {
				return make_const.integer(ctx.expr_int_val(e));
			}
			.FloatLit => {
				return make_const.floating(ctx.expr_flt_val(e));
			}
			.FlagRef => {
				return make_const.boolean(ctx.expr_flag(e, front.aosoa.expr_flag.DEFINED));
			}
			.BoolLit => {
				return make_const.boolean(ctx.expr_bool_val(e));
			}
			.CharLit => {
				return make_const.integer(ctx.expr_char_val(e) cast u64);
			}
			.StringLit => {
				if ctx.expr_flag(e, front.aosoa.expr_flag.is_kind.CSTRING) {
					return make_const.invalid();
				}
				return make_const.string(ctx.expr_str_val(e));
			}
			.SrcFile => {
				let s []u8 = ctx.expr_str_val(e);
				return make_const.string(if s.len > 0 { s } else { ctx.expr_loc(e).file });
			}
			.SrcFn | .Stringify => {
				return make_const.string(ctx.expr_str_val(e));
			}
			.SrcLine => {
				let v u64 = ctx.expr_int_val(e);
				let line i32 = ctx.expr_loc(e).line;
				return make_const.integer(
					if v != 0 { v } else if line > 0 { line cast u64 } else { 0 }
				);
			}
			.SrcColumn => {
				let v u64 = ctx.expr_int_val(e);
				let col i32 = ctx.expr_loc(e).column;
				return make_const.integer(
					if v != 0 { v } else if col > 0 { col cast u64 } else { 0 }
				);
			}
			.Ident => {
				let path = ctx.expr_path(e);
				let mut sym ?*middle.symbol.Symbol = null;
				if path.len == 1 && scopes != null {
					sym = scopes.lookup(ctx.str(.{ raw = ctx.span_get(path, 0) }));
				}
				if sym == null {
					sym = lookup_const_sym(env, e);
				}
				return const_val.from_sym(env, sym, depth);
			}
			.Member => {
				let qsym ?*middle.symbol.Symbol = lookup_const_sym(env, e);
				if qsym != null {
					let cv = const_val.from_sym(env, qsym, depth);
					if cv.kind != ConstKind.Invalid {
						return cv;
					}
				}
				let lhs = ctx.expr_lhs(e);
				if lhs.is_valid() {
					if std.str.eq(ctx.expr_member(e), "len") {
						let lv = expr_depth(env, lhs, depth + 1);
						if lv.kind == ConstKind.Str {
							return make_const.integer(lv.str_val.len cast u64);
						}
					}
					let mut sym ?*middle.symbol.Symbol = null;
					if ctx.expr_kind(lhs) == front.aosoa.ExprKind.Ident {
						let path = ctx.expr_path(lhs);
						if path.len == 1 && scopes != null {
							sym = scopes.lookup(
								ctx.str(.{ raw = ctx.span_get(path, 0) })
							);
						}
					}
					if sym == null {
						sym = lookup_const_sym(env, lhs);
					}
					if sym != null {
						let ty ?*mut middle.types.StType = sym.ty;
						if ty == null {
							return make_const.invalid();
						}
						let u *mut middle.types.StType = middle.types.underlying(ty);
						if u.kind == middle.types.TypeKind.Enum {
							let midx = middle.types.field_index(u, ctx.expr_member(e));
							if midx >= 0 && (midx cast usize) < u.enum_values.len {
								return make_const.integer(u.enum_values.data[midx cast usize]);
							}
						}
					}
				}
				return make_const.invalid();
			}
			.Unary => {
				let v = expr_depth(env, ctx.expr_rhs(e), depth + 1);
				if v.kind == ConstKind.Invalid {
					return v;
				}
				let uop []u8 = ctx.expr_unary_op(e);
				if std.str.eq(uop, "-") {
					if v.kind == ConstKind.Int {
						let ty ?*middle.types.StType = const_val.int_type(env, e, true);
						let signed = middle.sema.bounds.domains.type_info.is_signed(ty);
						if signed && ty != null {
							let tmin middle.sema.bounds.domains.BigInt =
								middle.sema.bounds.domains.bi.type_bound.min(ty);
							let iv middle.sema.bounds.domains.BigInt =
								middle.sema.bounds.domains.bi.i64_ops.of(
								v.int_val cast i64
							);
							if middle.sema.bounds.domains.bi.eq(iv, tmin) {
								front.log.report(
				diag,
									front.log.Level.Error,
									ctx.expr_loc(e),
									"integer overflow in constant unary negation",
									front.log.DiagCode.IntegerOverflow
								);
								return make_const.invalid();
							}
						}
						let zero u64 = 0;
						return make_const.integer(zero -% v.int_val);
					}
					if v.kind == ConstKind.Float {
						return make_const.floating(-v.flt_val);
					}
				} else if std.str.eq(uop, "!") && v.kind == ConstKind.Bool {
					return make_const.boolean(!v.bool_val);
				} else if std.str.eq(uop, "~") && v.kind == ConstKind.Int {
					return make_const.integer(~v.int_val);
				}
				return make_const.invalid();
			}
			.Binary => {
				let lv = expr_depth(env, ctx.expr_lhs(e), depth + 1);
				if lv.kind == .Bool {
					let op = ctx.expr_op(e);
					if (op == .LogicalAnd && !lv.bool_val) || (op == .LogicalOr && lv.bool_val) {
						return lv;
					}
				}
				let rv = expr_depth(env, ctx.expr_rhs(e), depth + 1);
				if lv.kind == ConstKind.Invalid || rv.kind == ConstKind.Invalid {
					return make_const.invalid();
				}
				let eop = ctx.expr_op(e);
				let eov = ctx.expr_op_variant(e);
				let eloc = ctx.expr_loc(e);
				if lv.kind == ConstKind.Int && rv.kind == ConstKind.Int {
					let a = lv.int_val;
					let b = rv.int_val;
					let is_cmp = eop == .Lt || eop == .Le || eop == .Gt || eop == .Ge;
					let ty = const_val.int_type(env, e, !is_cmp);
					let signed = middle.sema.bounds.domains.type_info.is_signed(ty);
					let w i32 = if ty != null {
						middle.sema.bounds.domains.type_info.int_width(ty)
					} else {
						64
					};
					let eff_w i32 = if w > 0 { w } else { 64 };
					let ia middle.sema.bounds.domains.BigInt = if signed {
						middle.sema.bounds.domains.bi.i64_ops.of(a cast i64)
					} else {
						middle.sema.bounds.domains.bi.u64_ops.of(a)
					};
					let ib middle.sema.bounds.domains.BigInt = if signed {
						middle.sema.bounds.domains.bi.i64_ops.of(b cast i64)
					} else {
						middle.sema.bounds.domains.bi.u64_ops.of(b)
					};
					let tmin middle.sema.bounds.domains.BigInt =
						middle.sema.bounds.domains.bi.type_bound.min(ty);
					let tmax middle.sema.bounds.domains.BigInt =
						middle.sema.bounds.domains.bi.type_bound.max(ty);
					match eop {
						.Add => {
							if eov == front.token.OpVariant.Wrap {
								return make_const.integer(a +% b);
							}
							let sum middle.sema.bounds.domains.BigInt =
								middle.sema.bounds.domains.bi.add(ia, ib);
							if eov == front.token.OpVariant.Sat {
								let sat_iv middle.sema.bounds.domains.Interval =
									middle.sema.bounds.domains.interval.sat(
										middle.sema.bounds.domains.interval.constant(sum),
										ty
									);
								return make_const.integer(middle.sema.bounds.domains.bi.u64_ops.into(sat_iv.min));
							}
							if middle.sema.bounds.domains.bi.lt(sum, tmin)
								|| middle.sema.bounds.domains.bi.gt(sum, tmax) {
								front.log.report(
				diag,
									front.log.Level.Error,
									eloc,
									"integer overflow in constant addition",
									front.log.DiagCode.IntegerOverflow
								);
								return make_const.invalid();
							}
							return make_const.integer(a +% b);
						}
						.Sub => {
							if eov == front.token.OpVariant.Wrap {
								return make_const.integer(a -% b);
							}
							let diff middle.sema.bounds.domains.BigInt =
								middle.sema.bounds.domains.bi.sub(ia, ib);
							if eov == front.token.OpVariant.Sat {
								let sat_iv middle.sema.bounds.domains.Interval =
									middle.sema.bounds.domains.interval.sat(
										middle.sema.bounds.domains.interval.constant(diff),
										ty
									);
								return make_const.integer(middle.sema.bounds.domains.bi.u64_ops.into(sat_iv.min));
							}
							if middle.sema.bounds.domains.bi.lt(diff, tmin)
								|| middle.sema.bounds.domains.bi.gt(diff, tmax) {
								front.log.report(
				diag,
									front.log.Level.Error,
									eloc,
									"integer overflow in constant subtraction",
									front.log.DiagCode.IntegerOverflow
								);
								return make_const.invalid();
							}
							return make_const.integer(a -% b);
						}
						.Mul => {
							if eov == front.token.OpVariant.Wrap {
								return make_const.integer(a *% b);
							}
							let prod middle.sema.bounds.domains.BigInt =
								middle.sema.bounds.domains.bi.mul(ia, ib);
							if eov == front.token.OpVariant.Sat {
								let sat_iv middle.sema.bounds.domains.Interval =
									middle.sema.bounds.domains.interval.sat(
										middle.sema.bounds.domains.interval.constant(prod),
										ty
									);
								return make_const.integer(middle.sema.bounds.domains.bi.u64_ops.into(sat_iv.min));
							}
							if middle.sema.bounds.domains.bi.lt(prod, tmin)
								|| middle.sema.bounds.domains.bi.gt(prod, tmax) {
								front.log.report(
				diag,
									front.log.Level.Error,
									eloc,
									"integer overflow in constant multiplication",
									front.log.DiagCode.IntegerOverflow
								);
								return make_const.invalid();
							}
							return make_const.integer(a *% b);
						}
						.Div => {
							if b == 0 {
								front.log.report(
				diag,
									front.log.Level.Error,
									eloc,
									"division by zero in constant expression",
									front.log.DiagCode.DivisionByZero
								);
								return make_const.invalid();
							}
							if signed && middle.sema.bounds.domains.bi.eq(ia, tmin)
								&& middle.sema.bounds.domains.bi.eq(
									ib,
									middle.sema.bounds.domains.bi.neg_one()
								) {
								front.log.report(
				diag,
									front.log.Level.Error,
									eloc,
									"integer overflow in constant division",
									front.log.DiagCode.IntegerOverflow
								);
								return make_const.invalid();
							}
							let q middle.sema.bounds.domains.BigInt =
								middle.sema.bounds.domains.bi.trunc.div(ia, ib);
							return make_const.integer(middle.sema.bounds.domains.bi.u64_ops.into(q));
						}
						.Mod => {
							if b == 0 {
								front.log.report(
				diag,
									front.log.Level.Error,
									eloc,
									"modulo by zero in constant expression",
									front.log.DiagCode.DivisionByZero
								);
								return make_const.invalid();
							}
							if signed && middle.sema.bounds.domains.bi.eq(ia, tmin)
								&& middle.sema.bounds.domains.bi.eq(
									ib,
									middle.sema.bounds.domains.bi.neg_one()
								) {
								front.log.report(
				diag,
									front.log.Level.Error,
									eloc,
									"integer overflow in constant remainder",
									front.log.DiagCode.IntegerOverflow
								);
								return make_const.invalid();
							}
							let r middle.sema.bounds.domains.BigInt =
								middle.sema.bounds.domains.bi.trunc.rem(ia, ib);
							return make_const.integer(middle.sema.bounds.domains.bi.u64_ops.into(r));
						}
						.BitAnd => {
							return make_const.integer(a & b);
						}
						.BitOr => {
							return make_const.integer(a | b);
						}
						.BitXor => {
							return make_const.integer(a ^ b);
						}
						.Shl => {
							if middle.sema.bounds.domains.bi.is_neg(ib) || b >= (eff_w cast u64) {
								front.log.report(
				diag,
									front.log.Level.Error,
									eloc,
									"shift count out of bounds in constant expression",
									front.log.DiagCode.OutOfBounds
								);
								return make_const.invalid();
							}
							return make_const.integer(a << b);
						}
						.Shr => {
							if middle.sema.bounds.domains.bi.is_neg(ib) || b >= (eff_w cast u64) {
								front.log.report(
				diag,
									front.log.Level.Error,
									eloc,
									"shift count out of bounds in constant expression",
									front.log.DiagCode.OutOfBounds
								);
								return make_const.invalid();
							}
							return make_const.integer(if signed {
								((a cast i64) >> (b cast i64)) cast u64
							} else {
								a >> b
							});
						}
						.Eq => {
							return make_const.boolean(a == b);
						}
						.Ne => {
							return make_const.boolean(a != b);
						}
						.Lt => {
							return make_const.boolean(middle.sema.bounds.domains.bi.lt(ia, ib));
						}
						.Le => {
							return make_const.boolean(!middle.sema.bounds.domains.bi.lt(ib, ia));
						}
						.Gt => {
							return make_const.boolean(middle.sema.bounds.domains.bi.lt(ib, ia));
						}
						.Ge => {
							return make_const.boolean(!middle.sema.bounds.domains.bi.lt(ia, ib));
						}
						_ => return make_const.invalid()
					}
				}
				if lv.kind == ConstKind.Bool && rv.kind == ConstKind.Bool {
					match eop {
						.LogicalAnd => {
							return make_const.boolean(lv.bool_val && rv.bool_val);
						}
						.LogicalOr => {
							return make_const.boolean(lv.bool_val || rv.bool_val);
						}
						.Eq => {
							return make_const.boolean(lv.bool_val == rv.bool_val);
						}
						.Ne => {
							return make_const.boolean(lv.bool_val != rv.bool_val);
						}
						_ => return make_const.invalid()
					}
				}
				if lv.kind == ConstKind.Type && rv.kind == ConstKind.Type {
					match eop {
						.Eq => return make_const.boolean(middle.types.eq(lv.type_val, rv.type_val)),
						.Ne => return make_const.boolean(!middle.types.eq(lv.type_val, rv.type_val)),
						_ => return make_const.invalid()
					}
				}
				if (lv.kind == ConstKind.Null || lv.kind == ConstKind.Sym)
					&& (rv.kind == ConstKind.Null || rv.kind == ConstKind.Sym) {
					match eop {
						.Eq => return make_const.boolean(lv.kind == rv.kind),
						.Ne => return make_const.boolean(lv.kind != rv.kind),
						_ => return make_const.invalid()
					}
				}
				return make_const.invalid();
			}
			.Index => {
				if ctx.expr_index_low(e).is_valid() {
					return make_const.invalid();
				}
				let lhs_e = ctx.expr_lhs(e);
				if lhs_e.is_valid() && ctx.expr_kind(lhs_e) == front.aosoa.ExprKind.FnParams {
					let fn_sym ?*opaque = ctx.expr_sema_sym(lhs_e);
					if fn_sym == null {
						return make_const.invalid();
					}
					let fu *mut middle.types.StType =
						(fn_sym mutcast) cast *mut middle.types.StType;
					let rv = expr_depth(env, ctx.expr_rhs(e), depth + 1);
					if rv.kind != ConstKind.Int {
						return make_const.invalid();
					}
					if rv.int_val >= (fu.fn_params.len cast u64) {
						front.log.report(
							diag,
							front.log.Level.Error,
							ctx.expr_loc(e),
							"parameter index out of bounds",
							front.log.DiagCode.OutOfBounds
						);
						return make_const.invalid();
					}
					return make_const.ty(fu.fn_params.data[rv.int_val cast usize]);
				}
				let lv = expr_depth(env, ctx.expr_lhs(e), depth + 1);
				if lv.kind != ConstKind.Str {
					return make_const.invalid();
				}
				let rv = expr_depth(env, ctx.expr_rhs(e), depth + 1);
				if rv.kind != ConstKind.Int {
					return make_const.invalid();
				}
				let idx = rv.int_val;
				if idx >= (lv.str_val.len cast u64) {
					front.log.report(
						diag,
						front.log.Level.Error,
						ctx.expr_loc(e),
						"constant index out of bounds",
						front.log.DiagCode.OutOfBounds
					);
					return make_const.invalid();
				}
				return make_const.integer(lv.str_val.ptr[idx cast usize] cast u64);
			}
			.Slice => {
				let lv = expr_depth(env, ctx.expr_lhs(e), depth + 1);
				if lv.kind != ConstKind.Str {
					return make_const.invalid();
				}
				let rhs = ctx.expr_rhs(e);
				let idx_low = ctx.expr_index_low(e);
				let mut low u64 = 0;
				if rhs.is_valid() {
					let cv_l = expr_depth(env, rhs, depth + 1);
					if cv_l.kind != ConstKind.Int {
						return make_const.invalid();
					}
					low = cv_l.int_val;
				}
				let mut high = lv.str_val.len cast u64;
				if idx_low.is_valid() {
					let cv_h = expr_depth(env, idx_low, depth + 1);
					if cv_h.kind != ConstKind.Int {
						return make_const.invalid();
					}
					high = cv_h.int_val;
				}
				if low > high || high > (lv.str_val.len cast u64) {
					front.log.report(
						diag,
						front.log.Level.Error,
						ctx.expr_loc(e),
						"constant slice bounds out of bounds",
						front.log.DiagCode.OutOfBounds
					);
					return make_const.invalid();
				}
				return make_const.string(lv.str_val[(low cast usize)..(high cast usize)]);
			}
			.Cast | .Mutcast => {
				let v = expr_depth(env, ctx.expr_lhs(e), depth + 1);
				if v.kind == ConstKind.Invalid {
					return v;
				}
				return v;
			}
			_ => return make_const.invalid()
		}
	}

	/// Evaluates `e` as a compile-time constant using an optional symbol resolver.
	pub fn expr(
		diag *mut front.log.DiagState,
		ctx *front.aosoa.AoSoAContext,
		e front.aosoa.ExprId,
		scopes ?*mut middle.symbol.ScopeStack,
		tx ?*mut middle.types.TypeContext,
		lookup_ctx ?*opaque = null,
		lookup_fn fn(*opaque, front.aosoa.ExprId) ?*middle.symbol.Symbol = noop_lookup,
		expected_ty ?*middle.types.StType = null
	) ConstVal {
		let env ConstEvalEnv = .{
			diag = diag,
			ctx = ctx,
			scopes = scopes,
			tx = tx,
			expected_ty = expected_ty,
			lookup_ctx = lookup_ctx,
			lookup_fn = lookup_fn
		};
		expr_depth(&env, e, 0)
	}
}
