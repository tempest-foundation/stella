mod middle.sema.validation;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "middle/symbol.sl";
import "middle/types.sl";
import "std/mem.sl";
import "std/str.sl";

/// Enumerates `CtKind` variants for compile-time global initialization.
pub enum CtKind u8 {
	Invalid,
	Int,
	Float,
	Bool,
	Str,
	Null,
	GlobalAddr,
	Struct,
	TaggedEnum,
	Array
}

/// Compile-time value used to evaluate pure global initializers.
pub struct CtVal {
	pub kind CtKind,
	pub int_val u64,
	pub flt_val f64,
	pub bool_val bool,
	pub str_val []u8,
	pub sym ?*middle.symbol.Symbol,
	pub st_ty ?*mut middle.types.StType,
	pub fields front.aosoa.ValList<Self>,
	pub tag u8,
	pub payload ?*mut Self
}

struct CtBinding {
	name []u8,
	val CtVal
}

struct CtEnv {
	bindings front.aosoa.ValList<CtBinding>,
	returned bool,
	broke bool,
	continued bool,
	ret_val CtVal,
	mod_path ?*front.aosoa.ValList<[]u8>,
	ret_ty ?*mut middle.types.StType
}

mod ct {
	/// `scope` namespace.
	pub mod scope {
		/// Executes `lookup`.
		pub fn lookup(env ?*CtEnv, name []u8) ?*CtVal {
			if env == null {
				return null;
			}
			for let mut i usize = env.bindings.len; i > 0; {
				i -= 1;
				if std.str.eq(env.bindings.data[i].name, name) {
					return &env.bindings.data[i].val;
				}
			}
			null
		}

		/// Executes `bind_val`.
		pub fn bind_val(
			arena *mut front.aosoa.NodeArena,
			env ?*mut CtEnv,
			name []u8,
			val CtVal
		) {
			if env == null {
				return;
			}
			let b CtBinding = .{ name = name, val = val };
			let _ = env.bindings.push(arena, b);
		}
	}

	fn invalid() CtVal {
		.{
			kind = CtKind.Invalid,
			int_val = 0,
			flt_val = 0.0,
			bool_val = false,
			str_val = "",
			sym = null,
			st_ty = null,
			fields = front.aosoa.ValList<CtVal>.empty(),
			tag = 0,
			payload = null
		}
	}

	fn str(v []u8) CtVal {
		let mut r = invalid();
		r.kind = CtKind.Str;
		r.str_val = v;
		r
	}

	fn int(v u64) CtVal {
		let mut r = invalid();
		r.kind = CtKind.Int;
		r.int_val = v;
		r
	}

	fn bool(v bool) CtVal {
		let mut r = invalid();
		r.kind = CtKind.Bool;
		r.bool_val = v;
		r
	}

	fn null_val() CtVal {
		let mut r = invalid();
		r.kind = CtKind.Null;
		r
	}

	/// Compile-time evaluation helpers.
	pub mod eval {
		/// Helper `fn_call`.
		pub fn fn_call(
			sema *mut SemaContext,
			sym ?*middle.symbol.Symbol,
			args *front.aosoa.ValList<CtVal>,
			caller_mod_path ?*front.aosoa.ValList<[]u8>,
			depth i32
		) CtVal {
			if sym == null {
				return invalid();
			}
			if sym.fn_decl.is_null() || depth > 64 {
				return invalid();
			}
			let a *front.aosoa.AoSoAContext = sema.aosoa;
			let fn_d = sym.fn_decl;
			let inst ?*GenericFnInst = sema.find_fn_specialization(sym);
			let body front.aosoa.StmtId = if inst != null { inst.body } else { a.fn_body(fn_d) };
			if body.is_null() || a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXTERN) {
				return invalid();
			}
			let mut mp ?*front.aosoa.ValList<[]u8> = caller_mod_path;
			if sym.mod_path.len > 0 {
				mp = &sym.mod_path;
			}
			let mut ret_ty ?*mut middle.types.StType = null;
			let ty ?*mut middle.types.StType = sym.ty;
			if ty != null {
				let fu *mut middle.types.StType = middle.types.underlying(ty);
				if fu.kind == middle.types.TypeKind.Function {
					ret_ty = fu.return_type();
				}
			}
			let mut env CtEnv = .{
				bindings = front.aosoa.ValList<CtBinding>.empty(),
				returned = false,
				broke = false,
				continued = false,
				ret_val = invalid(),
				mod_path = mp,
				ret_ty = ret_ty
			};
			let params = a.fn_params(fn_d);
			for let mut i usize = 0; i < (params.len cast usize); i += 1 {
				let prm front.aosoa.ParamId = .{ raw = a.span_get(params, i) };
				if i < args.len {
					scope.bind_val(&sema.aosoa.arena, &env, a.param_name(prm), args.data[i]);
				} else {
					let def_e = a.param_default(prm);
					if def_e.is_null() {
						env.bindings.free_array();
						return invalid();
					}
					let mut pty ?*mut middle.types.StType = null;
					let sty ?*mut middle.types.StType = sym.ty;
					if sty != null {
						let fu *mut middle.types.StType = middle.types.underlying(sty);
						if fu.kind == .Function && i < fu.fn_params.len {
							pty = fu.fn_params.data[i];
						}
					}
					let dv = expr(sema, def_e, &env, pty, depth + 1);
					if dv.kind == CtKind.Invalid {
						env.bindings.free_array();
						return invalid();
					}
					scope.bind_val(&sema.aosoa.arena, &env, a.param_name(prm), dv);
				}
			}
			let res = stmt(sema, body, &env, ret_ty, depth + 1);
			env.bindings.free_array();
			if env.returned {
				return env.ret_val;
			}
			res
		}

		/// Helper `stmt`.
		pub fn stmt(
			sema *mut SemaContext,
			s front.aosoa.StmtId,
			env *mut CtEnv,
			expected_ty ?*mut middle.types.StType,
			depth i32
		) CtVal {
			if s.is_null() || env.returned || env.broke || env.continued || depth > 128 {
				return invalid();
			}
			let a *front.aosoa.AoSoAContext = sema.aosoa;
			if a.stmt_expands(s) {
				return stmt(sema, a.expansion(s), env, expected_ty, depth + 1);
			}
			match a.stmt_kind(s) {
				.Block => {
					let prev_len = env.bindings.len;
					let stmts = a.stmt_body(s);
					let tail = a.stmt_tail_expr(s);
					let mut result = invalid();
					for let mut i usize = 0; i < (stmts.len cast usize); i += 1 {
						let child front.aosoa.StmtId = .{ raw = a.span_get(stmts, i) };
						let kind = a.stmt_kind(child);
						if tail.is_null() && i + 1 == (stmts.len cast usize)
							&& (kind == .If || kind == .Block || kind == .Match) {
							result = stmt(sema, child, env, expected_ty, depth + 1);
						} else {
							let _ = stmt(sema, child, env, null, depth + 1);
						}
						if env.returned || env.broke || env.continued {
							env.bindings.len = prev_len;
							return if env.returned { env.ret_val } else { invalid() };
						}
					}
					if tail.is_valid() {
						result = expr(sema, tail, env, expected_ty, depth + 1);
					}
					env.bindings.len = prev_len;
					return result;
				}
				.VarDecl | .ConstDecl => {
					let vars = a.stmt_vars(s);
					for let mut i usize = 0; i < (vars.len cast usize); i += 1 {
						let v front.aosoa.VarDeclId = .{ raw = a.span_get(vars, i) };
						let vty_tr = a.var_ty(v);
						let mut vty ?*mut middle.types.StType = null;
						let inf ?*opaque = a.var_inferred_ty(v);
						let vinit = a.var_init(v);
						if inf != null {
							vty = (inf mutcast) cast *mut middle.types.StType;
						} else if vinit.is_null() && vty_tr.is_valid() {
							let prev_mp ?*front.aosoa.ValList<[]u8> = sema.current_mod_path;
							if env.mod_path != null {
								sema.current_mod_path = env.mod_path;
							}
							vty = sema.resolve_type(vty_tr);
							sema.current_mod_path = prev_mp;
						}
						let val CtVal = if vinit.is_valid() {
							expr(sema, vinit, env, vty, depth + 1)
						} else {
							zero_for_type(sema, vty, 0)
						};
						scope.bind_val(&sema.aosoa.arena, env, a.var_name(v), val);
					}
					return invalid();
				}
				.For => {
					let prev_len = env.bindings.len;
					let finits = a.stmt_for_inits(s);
					let fcond = a.stmt_for_cond(s);
					let fsteps = a.stmt_for_steps(s);
					let lbody = a.stmt_loop_body(s);
					for let mut i usize = 0; i < (finits.len cast usize); i += 1 {
						let _ = stmt(sema, .{ raw = a.span_get(finits, i) }, env, null, depth + 1);
					}
					let mut iters usize = 0;
					for iters < 1000000 {
						iters += 1;
						if fcond.is_valid() {
							let c CtVal = expr(sema, fcond, env, null, depth + 1);
							if c.kind != CtKind.Bool || !c.bool_val {
								break;
							}
						}
						let _ = stmt(sema, lbody, env, null, depth + 1);
						if env.returned {
							env.bindings.len = prev_len;
							return env.ret_val;
						}
						if env.broke {
							env.broke = false;
							break;
						}
						if env.continued {
							env.continued = false;
						}
						for let mut i usize = 0; i < (fsteps.len cast usize); i += 1 {
							let _ = expr(
								sema,
								.{ raw = a.span_get(fsteps, i) },
								env,
								null,
								depth + 1
							);
						}
					}
					env.bindings.len = prev_len;
					return invalid();
				}
				.Break => {
					env.broke = true;
					return invalid();
				}
				.Continue => {
					env.continued = true;
					return invalid();
				}
				.ExprStmt => {
					return expr(sema, a.stmt_expr(s), env, expected_ty, depth + 1);
				}
				.Return => {
					let rv = a.stmt_ret_val(s);
					let rty ?*mut middle.types.StType = env.ret_ty;
					env.ret_val = if rv.is_valid() {
						expr(sema, rv, env, rty, depth + 1)
					} else {
						invalid()
					};
					env.returned = true;
					return env.ret_val;
				}
				.Yield => {
					let rv = a.stmt_ret_val(s);
					return if rv.is_valid() {
						expr(sema, rv, env, expected_ty, depth + 1)
					} else {
						invalid()
					};
				}
				.If => {
					let c CtVal = expr(sema, a.stmt_cond(s), env, null, depth + 1);
					if c.kind != CtKind.Bool {
						return invalid();
					}
					if c.bool_val {
						return stmt(sema, a.stmt_then_block(s), env, expected_ty, depth + 1);
					}
					let eb = a.stmt_else_block(s);
					if eb.is_valid() {
						return stmt(sema, eb, env, expected_ty, depth + 1);
					}
					return invalid();
				}
				.Match => {
					let scr CtVal = expr(sema, a.stmt_scrutinee(s), env, null, depth + 1);
					if scr.kind != CtKind.TaggedEnum {
						return invalid();
					}
					let mut scr_ty ?*mut middle.types.StType = scr.st_ty;
					if scr_ty == null {
						let scr_ty_raw ?*opaque = a.expr_sema_ty(a.stmt_scrutinee(s));
						if scr_ty_raw != null {
							scr_ty = (scr_ty_raw mutcast) cast *mut middle.types.StType;
						}
					}
					if scr_ty == null {
						return invalid();
					}
					let enum_u *mut middle.types.StType = middle.types.underlying(scr_ty);
					if enum_u.kind != middle.types.TypeKind.Enum {
						return invalid();
					}
					let arms = a.stmt_arms(s);
					for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
						let arm front.aosoa.MatchArmId = .{ raw = a.span_get(arms, i) };
						let pats = a.match_arm_patterns(arm);
						let mut matched = false;
						let prev_len = env.bindings.len;
						for let mut j usize = 0; j < (pats.len cast usize); j += 1 {
							let pat front.aosoa.MatchPatternId = .{ raw = a.span_get(pats, j) };
							match a.match_pat_kind(pat) {
								.Wildcard => {
									matched = true;
									break;
								}
								.Variant => {
									let pe = a.match_pat_expr(pat);
									let vidx isize = if pe.is_valid() {
										middle.types.field_index(enum_u, a.expr_member(pe))
									} else {
										-1
									};
									if vidx >= 0 && (vidx cast u8) == scr.tag {
										matched = true;
										let binds = a.match_pat_bindings(pat);
										let sp ?*mut CtVal = scr.payload;
										if binds.len > 0 && sp != null {
											let mb front.aosoa.MatchBindingId = .{ raw = a.span_get(
												binds,
												0
											) };
											let bname []u8 = a.match_bind_name(mb);
											scope.bind_val(
												&sema.aosoa.arena,
												env,
												bname,
												*sp
											);
										}
										break;
									}
								}
								.Value => {}
							}
						}
						if matched {
							let res CtVal = stmt(
								sema,
								a.match_arm_body(arm),
								env,
								expected_ty,
								depth + 1
							);
							env.bindings.len = prev_len;
							return res;
						}
						env.bindings.len = prev_len;
					}
					return invalid();
				}
				_ => return invalid()
			}
		}

		/// Helper `lvalue`.
		pub fn lvalue(
			sema *mut SemaContext,
			e front.aosoa.ExprId,
			env ?*mut CtEnv,
			depth i32
		) ?*mut CtVal {
			if e.is_null() || env == null || depth > 128 {
				return null;
			}
			let a *front.aosoa.AoSoAContext = sema.aosoa;
			match a.expr_kind(e) {
				.Ident => {
					let path = a.expr_path(e);
					if path.len == 1 {
						let l ?*CtVal = scope.lookup(env, a.str(.{ raw = a.span_get(path, 0) }));
						if l != null {
							return l mutcast;
						}
						return null;
					}
					return null;
				}
				.Member => {
					let base ?*mut CtVal = lvalue(sema, a.expr_lhs(e), env, depth + 1);
					if base != null {
						if base.kind == CtKind.Struct {
							let bst ?*mut middle.types.StType = base.st_ty;
							if bst != null {
								let fidx = middle.types.field_index(bst, a.expr_member(e));
								if fidx >= 0 && (fidx cast usize) < base.fields.len {
									return &base.fields.data[fidx cast usize];
								}
							}
						}
					}
					return null;
				}
				.Index => {
					let base ?*mut CtVal = lvalue(sema, a.expr_lhs(e), env, depth + 1);
					let iv CtVal = expr(sema, a.expr_rhs(e), env, null, depth + 1);
					if base != null {
						if base.kind == CtKind.Array && iv.kind == CtKind.Int {
							let idx = iv.int_val cast usize;
							if idx < base.fields.len {
								return &base.fields.data[idx];
							}
						}
					}
					return null;
				}
				_ => return null
			}
		}

		/// Executes `expr`.
		pub fn expr(
			sema *mut SemaContext,
			e front.aosoa.ExprId,
			env ?*mut CtEnv,
			expected_ty ?*mut middle.types.StType,
			depth i32
		) CtVal {
			if e.is_null() || depth > 128 {
				return invalid();
			}
			let a *front.aosoa.AoSoAContext = sema.aosoa;
			let ek = a.expr_kind(e);
			let lhs = a.expr_lhs(e);
			let rhs = a.expr_rhs(e);
			match ek {
				.IntLit => return int(a.expr_int_val(e)),
				.FloatLit => {
					let mut r = invalid();
					r.kind = CtKind.Float;
					r.flt_val = a.expr_flt_val(e);
					return r;
				}
				.BoolLit => return bool(a.expr_bool_val(e)),
				.FlagRef => return bool(a.expr_flag(e, front.aosoa.expr_flag.DEFINED)),
				.CharLit => return int(a.expr_char_val(e) cast u64),
				.StringLit => {
					if a.expr_flag(e, front.aosoa.expr_flag.is_kind.CSTRING) {
						return invalid();
					}
					return str(a.expr_str_val(e));
				}
				.NullLit => return null_val(),
				.Ident => {
					let path = a.expr_path(e);
					if path.len == 1 {
						let name []u8 = a.str(.{ raw = a.span_get(path, 0) });
						let bound ?*CtVal = scope.lookup(env, name);
						if bound != null {
							return *bound;
						}
					}
					let sym ?*middle.symbol.Symbol = lookup_sym(sema, e, env);
					if sym != null {
						if sym.has_const_value {
							if sym.const_value_is_str {
								return str(sym.comptime_str_val);
							}
							if sym.const_value_is_float {
								let mut r = invalid();
								r.kind = CtKind.Float;
								r.flt_val = sym.const_flt_val;
								return r;
							}
							let ty ?*mut middle.types.StType = sym.ty;
							if ty != null && ty.kind == middle.types.TypeKind.Bool {
								return bool(sym.const_bool_val);
							}
							return int(sym.const_int_val);
						}
						if sym.kind == middle.symbol.SymKind.Const && sym.glob.is_valid() {
							let gi = a.global_init(sym.glob);
							if gi.is_valid() {
								let mut sub_mp ?*front.aosoa.ValList<[]u8> = null;
								if sym.mod_path.len > 0 {
									sub_mp = &sym.mod_path;
								} else if env != null {
									sub_mp = env.mod_path;
								}
								let mut sub_env CtEnv = .{
									bindings = front.aosoa.ValList<CtBinding>.empty(),
									returned = false,
									broke = false,
									continued = false,
									ret_val = invalid(),
									mod_path = sub_mp,
									ret_ty = null
								};
								return expr(sema, gi, &sub_env, sym.ty, depth + 1);
							}
						}
						if sym.kind == .Const && sym.local_var.is_valid() {
							let vi = a.var_init(sym.local_var);
							if vi.is_valid() {
								return expr(sema, vi, env, sym.ty, depth + 1);
							}
						}
						if sym.kind == .Fn
							&& (!sym.fn_decl.is_valid()
							|| (!a.fn_flag(sym.fn_decl, front.aosoa.decl_flag.fn_decl.CONST)
							&& !a.fn_flag(sym.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO))) {
							let mut r = invalid();
							r.kind = .GlobalAddr;
							r.sym = sym;
							r.st_ty = sym.ty;
							return r;
						}
					}
					return invalid();
				}
				.AddrOf => {
					if lhs.is_valid() && a.expr_kind(lhs) == front.aosoa.ExprKind.Ident {
						let ssym ?*opaque = a.expr_sema_sym(lhs);
						if ssym != null {
							let sym = ssym cast *middle.symbol.Symbol;
							if sym.kind == middle.symbol.SymKind.Var
								|| sym.kind == middle.symbol.SymKind.Const {
								let mut r = invalid();
								r.kind = CtKind.GlobalAddr;
								r.sym = sym;
								r.st_ty = sym.ty;
								return r;
							}
						}
					}
					return invalid();
				}
				.EnumMember => {
					let mut ety_raw ?*opaque = a.expr_sema_ty(e);
					let ety ?*mut middle.types.StType = if ety_raw != null {
						(ety_raw mutcast) cast *mut middle.types.StType
					} else {
						expected_ty
					};
					if ety != null {
						let eu *mut middle.types.StType = middle.types.underlying(ety);
						if eu.kind == middle.types.TypeKind.Enum {
							let idx = middle.types.field_index(eu, a.expr_member(e));
							if idx >= 0 {
								if eu.is_tagged_enum {
									let mut r = invalid();
									r.kind = CtKind.TaggedEnum;
									r.tag = idx cast u8;
									r.st_ty = eu;
									return r;
								}
								if (idx cast usize) < eu.enum_values.len {
									return int(eu.enum_values.data[idx cast usize]);
								}
							}
						}
					}
					return invalid();
				}
				.VariantInit => {
					let ety_raw ?*opaque = a.expr_sema_ty(e);
					let ety ?*mut middle.types.StType = if ety_raw != null {
						(ety_raw mutcast) cast *mut middle.types.StType
					} else {
						expected_ty
					};
					if ety != null {
						let eu *mut middle.types.StType = middle.types.underlying(ety);
						if eu.kind == middle.types.TypeKind.Enum && eu.is_tagged_enum {
							let idx = middle.types.field_index(eu, a.expr_member(e));
							let args = a.expr_args(e);
							if idx >= 0 {
								let mut r = invalid();
								r.kind = CtKind.TaggedEnum;
								r.tag = idx cast u8;
								r.st_ty = eu;
								if args.len > 0 {
									let pval CtVal = expr(
										sema,
										.{ raw = a.span_get(args, 0) },
										env,
										null,
										depth + 1
									);
									if pval.kind == CtKind.Invalid {
										return invalid();
									}
									let raw *mut u8 = front.aosoa.arena_mem.alloc(
										&sema.aosoa.arena,
										@of.size(CtVal)
									);
									let p *mut CtVal = raw cast *mut CtVal;
									*p = pval;
									r.payload = p;
								}
								return r;
							}
						}
					}
					return invalid();
				}
				.Cast | .Mutcast => {
					if lhs.is_valid() {
						return expr(sema, lhs, env, expected_ty, depth + 1);
					}
					return invalid();
				}
				.LenOf => {
					if a.expr_flag(e, front.aosoa.expr_flag.CONSTANT_LENGTH) {
						return int(a.expr_int_val(e));
					}
					let lsty ?*opaque = if lhs.is_valid() { a.expr_sema_ty(lhs) } else { null };
					let mut op_ty ?*mut middle.types.StType = null;
					if lsty != null {
						op_ty = (lsty mutcast) cast *mut middle.types.StType;
					} else if lhs.is_valid() && a.expr_kind(lhs) == front.aosoa.ExprKind.TypeValue {
						op_ty = sema.resolve_type(a.expr_layout_type(lhs));
					}
					if op_ty != null {
						let op_u *mut middle.types.StType = middle.types.underlying(op_ty);
						if op_u.kind == middle.types.TypeKind.Array {
							return int(op_u.array_len cast u64);
						}
					}
					return int(0);
				}
				.Sizeof | .Alignof | .Bitsof => {
					if a.expr_flag(e, front.aosoa.expr_flag.CONSTANT_LENGTH) {
						return int(a.expr_int_val(e));
					}
					return invalid();
				}
				.Unary => {
					let v = expr(sema, rhs, env, expected_ty, depth + 1);
					let uop []u8 = a.expr_unary_op(e);
					if std.str.eq(uop, "!") && v.kind == CtKind.Bool {
						return bool(!v.bool_val);
					}
					if std.str.eq(uop, "~") && v.kind == CtKind.Int {
						return int(~v.int_val);
					}
					if std.str.eq(uop, "-") && v.kind == CtKind.Int {
						return int((-(v.int_val cast i64)) cast u64);
					}
					if std.str.eq(uop, "-") && v.kind == CtKind.Float {
						let mut r = invalid();
						r.kind = CtKind.Float;
						r.flt_val = -v.flt_val;
						return r;
					}
					return invalid();
				}
				.Assign => {
					let lptr ?*mut CtVal = lvalue(sema, lhs, env, depth + 1);
					if lptr == null {
						return invalid();
					}
					let rv = expr(sema, rhs, env, lptr.st_ty, depth + 1);
					if rv.kind == CtKind.Invalid {
						return invalid();
					}
					*lptr = rv;
					return rv;
				}
				.Member => {
					let ssym ?*opaque = a.expr_sema_sym(e);
					if ssym != null {
						let sym = ssym cast *middle.symbol.Symbol;
						if sym.has_const_value {
							if sym.const_value_is_str {
								return str(sym.comptime_str_val);
							}
							if sym.const_value_is_float {
								let mut r = invalid();
								r.kind = CtKind.Float;
								r.flt_val = sym.const_flt_val;
								return r;
							}
							let ty ?*mut middle.types.StType = sym.ty;
							if ty != null && ty.kind == middle.types.TypeKind.Bool {
								return bool(sym.const_bool_val);
							}
							return int(sym.const_int_val);
						}
						if sym.kind == middle.symbol.SymKind.Const && sym.glob.is_valid() {
							let gi = a.global_init(sym.glob);
							if gi.is_valid() {
								let mut sub_mp ?*front.aosoa.ValList<[]u8> = null;
								if sym.mod_path.len > 0 {
									sub_mp = &sym.mod_path;
								} else if env != null {
									sub_mp = env.mod_path;
								}
								let mut sub_env CtEnv = .{
									bindings = front.aosoa.ValList<CtBinding>.empty(),
									returned = false,
									broke = false,
									continued = false,
									ret_val = invalid(),
									mod_path = sub_mp,
									ret_ty = null
								};
								return expr(sema, gi, &sub_env, sym.ty, depth + 1);
							}
						}
						if sym.kind == .Const && sym.local_var.is_valid() {
							let vi = a.var_init(sym.local_var);
							if vi.is_valid() {
								return expr(sema, vi, env, sym.ty, depth + 1);
							}
						}
						if sym.kind == .Fn
							&& (!sym.fn_decl.is_valid()
							|| (!a.fn_flag(sym.fn_decl, front.aosoa.decl_flag.fn_decl.CONST)
							&& !a.fn_flag(sym.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO))) {
							let mut r = invalid();
							r.kind = .GlobalAddr;
							r.sym = sym;
							r.st_ty = sym.ty;
							return r;
						}
					}
					let bv CtVal = expr(sema, lhs, env, null, depth + 1);
					let mname []u8 = a.expr_member(e);
					if bv.kind == CtKind.Array && std.str.eq(mname, "len") {
						return int(bv.fields.len cast u64);
					}
					if bv.kind == CtKind.Str && std.str.eq(mname, "len") {
						return int(bv.str_val.len cast u64);
					}
					if bv.kind == CtKind.Struct {
						let bst ?*mut middle.types.StType = bv.st_ty;
						if bst != null {
							let fidx = middle.types.field_index(bst, mname);
							if fidx >= 0 && (fidx cast usize) < bv.fields.len {
								return bv.fields.data[fidx cast usize];
							}
						}
					}
					return invalid();
				}
				.Index => {
					let bv CtVal = expr(sema, lhs, env, null, depth + 1);
					let iv CtVal = expr(sema, rhs, env, null, depth + 1);
					if bv.kind == CtKind.Array && iv.kind == CtKind.Int {
						let idx = iv.int_val cast usize;
						if idx < bv.fields.len {
							return bv.fields.data[idx];
						}
					}
					if bv.kind == CtKind.Str && iv.kind == CtKind.Int {
						let idx = iv.int_val cast usize;
						if idx < bv.str_val.len {
							return int(bv.str_val[idx] cast u64);
						}
					}
					return invalid();
				}
				.ArrayLit => {
					let aty_raw ?*opaque = a.expr_sema_ty(e);
					let aty ?*mut middle.types.StType = if aty_raw != null {
						(aty_raw mutcast) cast *mut middle.types.StType
					} else {
						expected_ty
					};
					let mut au ?*mut middle.types.StType = null;
					let mut elem_ty ?*mut middle.types.StType = null;
					if aty != null {
						let u *mut middle.types.StType = middle.types.underlying(aty);
						au = u;
						if u.kind == middle.types.TypeKind.Array {
							elem_ty = u.base_type();
						}
					}
					let mut r = invalid();
					r.kind = CtKind.Array;
					r.st_ty = au;
					let args_sp = a.expr_args(e);
					for let mut i usize = 0; i < (args_sp.len cast usize); i += 1 {
						let ev CtVal = expr(
							sema,
							.{ raw = a.span_get(args_sp, i) },
							env,
							elem_ty,
							depth + 1
						);
						if ev.kind == CtKind.Invalid {
							return invalid();
						}
						let _ = r.fields.push(&sema.aosoa.arena, ev);
					}
					return r;
				}
				.Binary => {
					let lv CtVal = expr(sema, lhs, env, null, depth + 1);
					let rv CtVal = expr(sema, rhs, env, null, depth + 1);
					if lv.kind == CtKind.Bool && rv.kind == CtKind.Bool {
						match a.expr_op(e) {
							.LogicalAnd => return bool(lv.bool_val && rv.bool_val),
							.LogicalOr => return bool(lv.bool_val || rv.bool_val),
							.Eq => return bool(lv.bool_val == rv.bool_val),
							.Ne => return bool(lv.bool_val != rv.bool_val),
							_ => return invalid()
						}
					}
					if lv.kind == CtKind.Float && rv.kind == CtKind.Float {
						let l = lv.flt_val;
						let r = rv.flt_val;
						let mut fr = invalid();
						fr.kind = CtKind.Float;
						match a.expr_op(e) {
							.Add => { fr.flt_val = l + r; return fr; }
							.Sub => { fr.flt_val = l - r; return fr; }
							.Mul => { fr.flt_val = l * r; return fr; }
							.Div => { fr.flt_val = l / r; return fr; }
							.Eq => return bool(l == r),
							.Ne => return bool(l != r),
							.Lt => return bool(l < r),
							.Le => return bool(l <= r),
							.Gt => return bool(l > r),
							.Ge => return bool(l >= r),
							_ => return invalid()
						}
					}
					if lv.kind == .Int && rv.kind == .Int {
						let l = lv.int_val;
						let r = rv.int_val;
						let op = a.expr_op(e);
						let is_cmp = op == .Lt || op == .Le || op == .Gt || op == .Ge;
						let mut op_ty ?*middle.types.StType = null;
						if is_cmp {
							let lraw = a.expr_sema_ty(lhs);
							if lraw != null {
								let lt = middle.types.underlying(
									(lraw mutcast) cast *mut middle.types.StType
								);
								if lt.kind == .SInt || lt.kind == .UInt {
									op_ty = lt;
								}
							}
							if op_ty == null {
								let rraw = a.expr_sema_ty(rhs);
								if rraw != null {
									let rt = middle.types.underlying(
										(rraw mutcast) cast *mut middle.types.StType
									);
									if rt.kind == .SInt || rt.kind == .UInt {
										op_ty = rt;
									}
								}
							}
						} else {
							let ty_raw = a.expr_sema_ty(e);
							if ty_raw != null {
								op_ty = ty_raw cast *middle.types.StType;
							} else {
								op_ty = expected_ty;
							}
						}
						let signed = op_ty != null
							&& middle.types.underlying(
								(op_ty mutcast) cast *mut middle.types.StType
							).kind == .SInt;
						match op {
							.Add => return int(l +% r),
							.Sub => return int(l -% r),
							.Mul => return int(l *% r),
							.Div => {
								if r == 0 {
									front.log.report(
										sema.diag,
										.Error,
										a.expr_loc(e),
										"division by zero in constant expression",
										.DivisionByZero
									);
									return invalid();
								}
								if signed {
									let ls = l cast i64;
									let rs = r cast i64;
									if ls == (0x8000000000000000 cast i64) && rs == -1 {
										front.log.report(
											sema.diag,
											.Error,
											a.expr_loc(e),
											"integer overflow in constant division",
											.IntegerOverflow
										);
										return invalid();
									}
									return int((ls / rs) cast u64);
								}
								return int(l / r);
							}
							.Mod => {
								if r == 0 {
									front.log.report(
										sema.diag,
										.Error,
										a.expr_loc(e),
										"modulo by zero in constant expression",
										.DivisionByZero
									);
									return invalid();
								}
								if signed {
									let ls = l cast i64;
									let rs = r cast i64;
									if ls == (0x8000000000000000 cast i64) && rs == -1 {
										front.log.report(
											sema.diag,
											.Error,
											a.expr_loc(e),
											"integer overflow in constant remainder",
											.IntegerOverflow
										);
										return invalid();
									}
									return int((ls % rs) cast u64);
								}
								return int(l % r);
							}
							.BitAnd => return int(l & r),
							.BitOr => return int(l | r),
							.BitXor => return int(l ^ r),
							.Shl => return int(l << (r & 63)),
							.Shr => {
								if signed {
									return int(((l cast i64) >> ((r & 63) cast i64)) cast u64);
								}
								return int(l >> (r & 63));
							}
							.Eq => return bool(l == r),
							.Ne => return bool(l != r),
							.Lt => return bool(if signed {
								(l cast i64) < (r cast i64)
							} else {
								l < r
							}),
							.Le => return bool(if signed {
								(l cast i64) <= (r cast i64)
							} else {
								l <= r
							}),
							.Gt => return bool(if signed {
								(l cast i64) > (r cast i64)
							} else {
								l > r
							}),
							.Ge => return bool(if signed {
								(l cast i64) >= (r cast i64)
							} else {
								l >= r
							}),
							_ => return invalid()
						}
					}
					return invalid();
				}
				.If | .Match | .Block => {
					if env == null {
						return invalid();
					}
					return stmt(sema, a.expr_block(e), env, expected_ty, depth + 1);
				}
				.StructLit => {
					let sty_raw ?*opaque = a.expr_sema_ty(e);
					let st_ty ?*mut middle.types.StType = if sty_raw != null {
						(sty_raw mutcast) cast *mut middle.types.StType
					} else {
						expected_ty
					};
					if st_ty == null {
						return invalid();
					}
					let u *mut middle.types.StType = middle.types.underlying(st_ty);
					if u.kind != middle.types.TypeKind.Struct {
						return invalid();
					}
					let mut r = invalid();
					r.kind = CtKind.Struct;
					r.st_ty = u;
					for let mut fi usize = 0; fi < u.fields.len; fi += 1 {
						let _ = r.fields.push(&sema.aosoa.arena, null_val());
					}
					let fnames = a.expr_field_names(e);
					let args = a.expr_args(e);
					let n_flds usize = if (fnames.len cast usize) < (args.len cast usize) {
						fnames.len cast usize
					} else {
						args.len cast usize
					};
					for let mut i usize = 0; i < n_flds; i += 1 {
						let fn_i []u8 = a.str(.{ raw = a.span_get(fnames, i) });
						let fidx = middle.types.field_index(u, fn_i);
						if fidx >= 0 && (fidx cast usize) < r.fields.len {
							let fv CtVal = expr(
								sema,
								.{ raw = a.span_get(args, i) },
								env,
								u.fields.data[fidx cast usize],
								depth + 1
							);
							if fv.kind == CtKind.Invalid {
								return invalid();
							}
							r.fields.data[fidx cast usize] = fv;
						}
					}
					return r;
				}
				.Call => {
					if lhs.is_null() {
						return invalid();
					}
					if a.expr_kind(lhs) == front.aosoa.ExprKind.EnumMember {
						let mut ety_raw ?*opaque = a.expr_sema_ty(e);
						if ety_raw == null {
							ety_raw = a.expr_sema_ty(lhs);
						}
						let ety ?*mut middle.types.StType = if ety_raw != null {
							(ety_raw mutcast) cast *mut middle.types.StType
						} else {
							expected_ty
						};
						if ety != null {
							let eu *mut middle.types.StType = middle.types.underlying(ety);
							if eu.kind == middle.types.TypeKind.Enum && eu.is_tagged_enum {
								let idx = middle.types.field_index(eu, a.expr_member(lhs));
								let args_sp = a.expr_args(e);
								if idx >= 0 {
									let mut r = invalid();
									r.kind = CtKind.TaggedEnum;
									r.tag = idx cast u8;
									r.st_ty = eu;
									if args_sp.len > 0 {
										let pval CtVal = expr(
											sema,
											.{ raw = a.span_get(args_sp, 0) },
											env,
											null,
											depth + 1
										);
										if pval.kind == CtKind.Invalid {
											return invalid();
										}
										let raw *mut u8 = front.aosoa.arena_mem.alloc(
											&sema.aosoa.arena,
											@of.size(CtVal)
										);
										let p *mut CtVal = raw cast *mut CtVal;
										*p = pval;
										r.payload = p;
									}
									return r;
								}
							}
						}
						return invalid();
					}
					let sym ?*middle.symbol.Symbol = lookup_sym(sema, lhs, env);
					if sym == null {
						return invalid();
					}
					let args_sp = a.expr_args(e);
					let mut arg_vals front.aosoa.ValList<CtVal> =
						front.aosoa.ValList<CtVal>.empty();
					if a.expr_kind(lhs) == front.aosoa.ExprKind.Member && sym.fn_decl.is_valid() {
						let mut prepend_recv = a.expr_flag(e, front.aosoa.expr_flag.is_call.METHOD);
						if !prepend_recv {
							let sty ?*mut middle.types.StType = sym.ty;
							let recv_e = a.expr_lhs(lhs);
							let recv_sty ?*opaque = a.expr_sema_ty(recv_e);
							if sty != null && recv_sty != null {
								let su *mut middle.types.StType = middle.types.underlying(sty);
								if su.kind == .Function && su.fn_params.len > 0 {
									let mut rty *mut middle.types.StType = middle.types.underlying(
										(recv_sty mutcast) cast *mut middle.types.StType
									);
									if rty.kind == .Pointer {
										rty = middle.types.underlying(rty.base_type());
									}
									prepend_recv = SemaContext.is_receiver_param_type(
										su.fn_params.data[0],
										rty
									);
								}
							}
						}
						if prepend_recv {
							let recv_e = a.expr_lhs(lhs);
							let rv CtVal = expr(sema, recv_e, env, null, depth + 1);
							if rv.kind == CtKind.Invalid {
								arg_vals.free_array();
								return invalid();
							}
							let _ = arg_vals.push(&sema.aosoa.arena, rv);
						}
					}
					for let mut i usize = 0; i < (args_sp.len cast usize); i += 1 {
						let av CtVal = expr(
							sema,
							.{ raw = a.span_get(args_sp, i) },
							env,
							null,
							depth + 1
						);
						if av.kind == CtKind.Invalid {
							arg_vals.free_array();
							return invalid();
						}
						let _ = arg_vals.push(&sema.aosoa.arena, av);
					}
					let res CtVal = fn_call(
						sema,
						sym,
						&arg_vals,
						if env != null { env.mod_path } else { null },
						depth + 1
					);
					arg_vals.free_array();
					return res;
				}
				_ => return invalid()
			}
		}
	}

	fn zero_for_type(
		sema *mut SemaContext,
		st_ty ?*mut middle.types.StType,
		depth i32
	) CtVal {
		if st_ty == null || depth > 16 {
			return null_val();
		}
		let u *mut middle.types.StType = middle.types.underlying(st_ty);
		match u.kind {
			.UInt | .SInt | .Enum => {
				if u.is_tagged_enum {
					let mut r = invalid();
					r.kind = CtKind.TaggedEnum;
					r.st_ty = u;
					return r;
				}
				return int(0);
			}
			.Float => {
				let mut r = invalid();
				r.kind = CtKind.Float;
				r.flt_val = 0.0;
				return r;
			}
			.Bool => return bool(false),
			.Struct => {
				let mut r = invalid();
				r.kind = CtKind.Struct;
				r.st_ty = u;
				for let mut i usize = 0; i < u.fields.len; i += 1 {
					let _ = r.fields.push(
						&sema.aosoa.arena,
						zero_for_type(sema, u.fields.data[i], depth + 1)
					);
				}
				return r;
			}
			.Array => {
				let mut r = invalid();
				r.kind = CtKind.Array;
				r.st_ty = u;
				for let mut i usize = 0; i < u.array_len; i += 1 {
					let _ = r.fields.push(
						&sema.aosoa.arena,
						zero_for_type(sema, u.base_type(), depth + 1)
					);
				}
				return r;
			}
			_ => return null_val()
		}
	}

	fn lookup_sym(
		sema *mut SemaContext,
		e front.aosoa.ExprId,
		env ?*CtEnv
	) ?*middle.symbol.Symbol {
		let a *front.aosoa.AoSoAContext = sema.aosoa;
		let ssym ?*opaque = a.expr_sema_sym(e);
		if ssym != null {
			return (ssym mutcast) cast *mut middle.symbol.Symbol;
		}
		if a.expr_kind(e) == front.aosoa.ExprKind.Ident && a.expr_path(e).len == 1 {
			let name []u8 = a.str(.{ raw = a.span_get(a.expr_path(e), 0) });
			if env != null {
				let emp ?*front.aosoa.ValList<[]u8> = env.mod_path;
				if emp != null {
					let msym ?*middle.symbol.Symbol = sema.lookup_in_mod(emp, name);
					if msym != null {
						return msym;
					}
				}
			}
			return sema.scopes.lookup(name);
		}
		null
	}

}
