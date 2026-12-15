mod middle.sema.validation;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "middle/resolver.sl";
import "middle/sema/const_eval.sl";
import "middle/sema/control_flow.sl";
import "middle/sema/generics.sl";
import "middle/symbol.sl";
import "middle/types.sl";
import "std/mem.sl";
import "std/str.sl";

impl SemaContext {
	/// Registers a non-generic method or macro from an `impl` block or trait default.
	pub fn register_impl_method(
		self *mut SemaContext,
		target_ty ?*mut middle.types.StType,
		fn_d front.aosoa.FnDeclId,
		mod_path ?*front.aosoa.ValList<[]u8>,
		is_inherent bool,
		trait_name []u8
	) ?*mut middle.symbol.Symbol {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		if fn_d.is_null() || target_ty == null || a.fn_generic_params(fn_d).len > 0 {
			return null;
		}
		let prev_self ?*mut middle.types.StType = self.current_self_ty;
		self.current_self_ty = target_ty;

		let mut ptypes front.aosoa.PtrList<middle.types.StType> =
			front.aosoa.PtrList<middle.types.StType>.empty();
		let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		if mod_path != null && mod_path.len > 0 {
			self.current_mod_path = mod_path;
		}
		let params = a.fn_params(fn_d);
		for let mut i usize = 0; i < (params.len cast usize); i += 1 {
			let pid front.aosoa.ParamId = .{ raw = a.span_get(params, i) };
			let _ = ptypes.push(&self.aosoa.arena, self.resolve_type(a.param_ty(pid)));
		}
		let ret_tr = a.fn_ret(fn_d);
		let rty *mut middle.types.StType = if ret_tr.is_valid() {
			self.resolve_type(ret_tr)
		} else {
			self.tx.unit_t
		};
		self.current_mod_path = prev_mod;
		let fty *mut middle.types.StType = self.tx.function_of(
			ptypes,
			rty,
			a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.VARIADIC),
			middle.types.AbiKind.Stella
		);
		fty.is_pure = attr.pure(self.diag, a, a.fn_attrs(fn_d), a.fn_loc(fn_d), false);
		let fn_disc attr.DiscardAttrInfo = attr.discard(null, a, a.fn_attrs(fn_d), false);
		fty.allows_discard = fn_disc.kind == attr.DiscardAttrKind.Allow;
		fty.no_discard = fn_disc.kind == attr.DiscardAttrKind.Require;
		fty.no_discard_msg = fn_disc.msg;
		ptypes.free_array();

		self.current_self_ty = prev_self;

		let fname []u8 = a.fn_name(fn_d);
		let mut mangled []u8 = "";
		if target_ty.generic_args.len == 0 {
			let mut mpath front.aosoa.ValList<[]u8> = front.aosoa.ValList<[]u8>.empty();
			if mod_path != null {
				for let mut k usize = 0; k < mod_path.len; k += 1 {
					let _ = mpath.push(&self.aosoa.arena, mod_path.data[k]);
				}
			}
			let _ = mpath.push(&self.aosoa.arena, target_ty.name);
			mangled = middle.symbol.mangle.fn_with_sig(a, &mpath, fname, fty, a.fn_attrs(fn_d));
			mpath.free_array();
		} else {
			mangled = self.mangle_method_name(mod_path, target_ty, fname);
		}
		let mut sym middle.symbol.Symbol = middle.symbol.Symbol.new(
			middle.symbol.SymKind.Fn,
			fname,
			a.fn_loc(fn_d)
		);
		sym.mangled = mangled;
		sym.ty = fty;
		sym.fn_decl = fn_d;
		sym.is_pub = a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.PUB);
		if mod_path != null {
			sym.mod_path = *mod_path;
		}

		let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(
			&self.aosoa.arena,
			@of.size(middle.symbol.Symbol)
		);
		if raw == null {
			return null;
		}
		let ptr *mut middle.symbol.Symbol = raw cast *mut middle.symbol.Symbol;
		*ptr = sym;
		let entry ImplMethodEntry = .{
			target_ty = target_ty,
			fn_decl = fn_d,
			sym = ptr,
			mod_path = if mod_path != null {
				*mod_path
			} else {
				front.aosoa.ValList<[]u8>.empty()
			},
			generic_params = front.aosoa.EMPTY_SPAN,
			in_entry_mod = !self.in_imported_mod,
			is_inherent = is_inherent,
			trait_name = trait_name,
			trait_args = front.aosoa.PtrList<middle.types.StType>.empty(),
			trait_gparams = front.aosoa.EMPTY_SPAN
		};
		if !self.impl_methods.push(&self.aosoa.arena, entry) {
			return null;
		}
		ptr
	}
}

fn is_concrete_inferred(t ?*mut middle.types.StType) bool {
	return t != null && !middle.types.is_ty.poison(t) && !middle.types.contains_inferred(t)
		&& t.kind != middle.types.TypeKind.IntLit && t.kind != middle.types.TypeKind.FloatLit;
}

/// Generic parameter inference helpers.
pub mod infer {
	pub mod param {
	/// Infers a `GenericParamKind.Const` parameter `gname` from `pat` against `actual`.
		pub fn const_arg(
		a *front.aosoa.AoSoAContext,
		gname []u8,
		pat front.aosoa.TypeRefId,
		actual ?*mut middle.types.StType,
		out_val *mut u64
	) bool {
		if pat.is_null() || actual == null {
			return false;
		}
		let u *mut middle.types.StType = middle.types.underlying(actual);
		match a.typeref_kind(pat) {
			.Array => {
				if u.kind == middle.types.TypeKind.Array {
					let len_e = a.typeref_array_len_expr(pat);
					if len_e.is_valid() && a.expr_kind(len_e) == front.aosoa.ExprKind.Ident {
						let lp = a.expr_path(len_e);
						if lp.len == 1 && std.str.eq(a.str(.{ raw = a.span_get(lp, 0) }), gname) {
							*out_val = u.array_len cast u64;
							return true;
						}
					}
					return const_arg(a, gname, a.typeref_base(pat), u.base_type(), out_val);
				}
				return false;
			}
			.Pointer => {
				if u.kind == middle.types.TypeKind.Pointer {
					return const_arg(a, gname, a.typeref_base(pat), u.base_type(), out_val);
				}
				return false;
			}
			.Slice => {
				if u.kind == middle.types.TypeKind.Slice {
					return const_arg(a, gname, a.typeref_base(pat), u.base_type(), out_val);
				}
				if u.kind == middle.types.TypeKind.Pointer {
					let ub *mut middle.types.StType = middle.types.underlying(u.base_type());
					if ub.kind == middle.types.TypeKind.Array {
						return const_arg(
						a, gname, a.typeref_base(pat), ub.base_type(), out_val
					);
					}
				}
				return false;
			}
			.Function => {
				if u.kind == middle.types.TypeKind.Function {
					let fp = a.typeref_fn_params(pat);
					let cnt usize = if (fp.len cast usize) < u.fn_params.len {
						(fp.len cast usize)
					} else {
						u.fn_params.len
					};
					for let mut i usize = 0; i < cnt; i += 1 {
						if const_arg(
							a,
							gname,
							.{ raw = a.span_get(fp, i) },
							u.fn_params.data[i],
							out_val
						) {
							return true;
						}
					}
					return const_arg(a, gname, a.typeref_fn_ret(pat), u.return_type(), out_val);
				}
				return false;
			}
			.Named => {
				let gargs = a.typeref_generic_args(pat);
				if gargs.len > 0 && u.generic_args.len > 0 {
					let cnt usize = if (gargs.len cast usize) < u.generic_args.len {
						(gargs.len cast usize)
					} else {
						u.generic_args.len
					};
					for let mut i usize = 0; i < cnt; i += 1 {
						let ga front.aosoa.GenericArgId = .{ raw = a.span_get(gargs, i) };
						if const_arg(a, gname, a.garg_ty(ga), u.generic_args.data[i], out_val) {
							return true;
						}
					}
				}
				return false;
			}
			_ => return false
		}
	}

	/// Executes `type_param` (infer type param).
		pub fn ty(
		a *front.aosoa.AoSoAContext,
		gname []u8,
		pat front.aosoa.TypeRefId,
		actual ?*mut middle.types.StType
	) ?*mut middle.types.StType {
		if pat.is_null() || actual == null {
			return null;
		}
		let u *mut middle.types.StType = middle.types.underlying(actual);
		match a.typeref_kind(pat) {
			.Named => {
				let ppath = a.typeref_path(pat);
				let pname []u8 = if ppath.len == 1 {
					a.str(.{ raw = a.span_get(ppath, 0) })
				} else {
					a.typeref_name(pat)
				};
				if std.str.eq(pname, gname) {
					return actual;
				}
				let gargs = a.typeref_generic_args(pat);
				if gargs.len > 0 && u.generic_args.len > 0 {
					let cnt usize = if (gargs.len cast usize) < u.generic_args.len {
						(gargs.len cast usize)
					} else {
						u.generic_args.len
					};
					for let mut i usize = 0; i < cnt; i += 1 {
						let ga front.aosoa.GenericArgId = .{ raw = a.span_get(gargs, i) };
						let r ?*mut middle.types.StType = ty(
							a,
							gname,
							a.garg_ty(ga),
							u.generic_args.data[i]
						);
						if r != null {
							return r;
						}
					}
				}
				return null;
			}
			.Pointer => {
				if u.kind == middle.types.TypeKind.Pointer {
					return ty(a, gname, a.typeref_base(pat), u.base_type());
				}
				return null;
			}
			.Array => {
				if u.kind == middle.types.TypeKind.Array {
					return ty(a, gname, a.typeref_base(pat), u.base_type());
				}
				return null;
			}
			.Slice => {
				if u.kind == middle.types.TypeKind.Slice {
					return ty(a, gname, a.typeref_base(pat), u.base_type());
				}
				if u.kind == middle.types.TypeKind.Pointer {
					let ub *mut middle.types.StType = middle.types.underlying(u.base_type());
					if ub.kind == middle.types.TypeKind.Array {
						return ty(a, gname, a.typeref_base(pat), ub.base_type());
					}
				}
				return null;
			}
			.Function => {
				if u.kind == middle.types.TypeKind.Function {
					let fp = a.typeref_fn_params(pat);
					let cnt usize = if (fp.len cast usize) < u.fn_params.len {
						(fp.len cast usize)
					} else {
						u.fn_params.len
					};
					let mut best ?*mut middle.types.StType = null;
					for let mut i usize = 0; i < cnt; i += 1 {
						let r ?*mut middle.types.StType = ty(
							a,
							gname,
							.{ raw = a.span_get(fp, i) },
							u.fn_params.data[i]
						);
						if r != null && (best == null
							|| (!is_concrete_inferred(best) && is_concrete_inferred(r))) {
							best = r;
						}
					}
					let rr ?*mut middle.types.StType = ty(
						a,
						gname,
						a.typeref_fn_ret(pat),
						u.return_type()
					);
					if rr != null && (best == null
						|| (!is_concrete_inferred(best) && is_concrete_inferred(rr))) {
						best = rr;
					}
					return best;
				}
				return null;
			}
			_ => return null
		}
	}
	}
}

impl SemaContext {
	/// Executes `instantiate_generic_fn` (instantiate generic fn).
	pub fn instantiate_generic_fn(
		self *mut SemaContext,
		origin_sym ?*middle.symbol.Symbol,
		arg_exprs front.aosoa.SpanU32,
		explicit_gargs front.aosoa.SpanU32,
		expected ?*mut middle.types.StType,
		call_span front.log.SourceSpan
	) ?*mut middle.symbol.Symbol {
		generic_fn_inst_core(
			self,
			origin_sym,
			arg_exprs,
			explicit_gargs,
			expected,
			call_span,
			false
		)
	}
}

fn generic_fn_inst_core(
	self *mut SemaContext,
	origin_sym ?*middle.symbol.Symbol,
	arg_exprs front.aosoa.SpanU32,
	explicit_gargs front.aosoa.SpanU32,
	expected ?*mut middle.types.StType,
	call_span front.log.SourceSpan,
	auto_ref_first bool
) ?*mut middle.symbol.Symbol {
	if origin_sym == null || origin_sym.fn_decl.is_null() {
		return null;
	}
	let a *mut front.aosoa.AoSoAContext = self.aosoa;
	let fn_d = origin_sym.fn_decl;
	let gparams = a.fn_generic_params(fn_d);
	let fn_params = a.fn_params(fn_d);
	let fn_ret_tr = a.fn_ret(fn_d);
	let fn_loc = a.fn_loc(fn_d);
	let fname []u8 = a.fn_name(fn_d);
	let gp_len = gparams.len cast usize;

	let mut resolved front.aosoa.PtrList<middle.types.StType> =
		front.aosoa.PtrList<middle.types.StType>.empty();
	let mut const_vals = front.aosoa.ValList<u64>.empty();
	let mut const_known = front.aosoa.ValList<bool>.empty();

	for let mut i usize = 0; i < gp_len; i += 1 {
		let _ = const_vals.push(&self.aosoa.arena, 0);
		let _ = const_known.push(&self.aosoa.arena, false);
	}

	let mut needs_infer = explicit_gargs.len == 0 || (explicit_gargs.len cast usize) < gp_len;
	if explicit_gargs.len > 0 {
		for let mut i usize = 0; i < (explicit_gargs.len cast usize); i += 1 {
			let ga front.aosoa.GenericArgId = .{ raw = a.span_get(explicit_gargs, i) };
			if i < gp_len
				&& a.gparam_kind(.{ raw = a.span_get(gparams, i) })
				== front.aosoa.GenericParamKind.Const {
				let mut cval u64 = 0;
				let mut known = false;
				let gval = a.garg_value(ga);
				let gty = a.garg_ty(ga);
				if gval.is_valid() {
					let cv = self.eval_const(gval);
					if cv.kind == middle.sema.const_eval.ConstKind.Int {
						cval = cv.int_val;
						known = true;
					}
				} else if gty.is_valid() && a.typeref_kind(gty) == front.aosoa.TypeRefKind.Named {
					known = self.resolve_const_typeref(gty, &cval);
				} else if gty.is_valid() && a.typeref_kind(gty)
					== front.aosoa.TypeRefKind.Inferred {
					needs_infer = true;
				}
				if known {
					const_vals.data[i] = cval;
					const_known.data[i] = true;
				} else {
					needs_infer = true;
				}
				let _ = resolved.push(&self.aosoa.arena, self.tx.usize_t);
			} else {
				let rty *mut middle.types.StType = self.resolve_type(a.garg_ty(ga));
				if middle.types.contains_inferred(rty) {
					needs_infer = true;
				}
				let _ = resolved.push(&self.aosoa.arena, rty);
			}
		}
	}
	for let mut i usize = resolved.len; i < gp_len; i += 1 {
		let _ = resolved.push(&self.aosoa.arena, self.tx.inferred_t);
		needs_infer = true;
	}

	if needs_infer {
		let mut arg_tys front.aosoa.PtrList<middle.types.StType> =
			front.aosoa.PtrList<middle.types.StType>.empty();
		for let mut i usize = 0; i < (arg_exprs.len cast usize); i += 1 {
			let _ = arg_tys.push(
				&self.aosoa.arena,
				self.check_expr(.{ raw = a.span_get(arg_exprs, i) }, null)
			);
		}
		let pcount usize = if (fn_params.len cast usize) < arg_tys.len {
			(fn_params.len cast usize)
		} else {
			arg_tys.len
		};
		if auto_ref_first && pcount > 0 {
			let p0 front.aosoa.ParamId = .{ raw = a.span_get(fn_params, 0) };
			let p0_tr = a.param_ty(p0);
			let a0_u *mut middle.types.StType = middle.types.underlying(arg_tys.data[0]);
			if a.typeref_kind(p0_tr) == front.aosoa.TypeRefKind.Pointer
				&& a0_u.kind != middle.types.TypeKind.Pointer {
				arg_tys.data[0] = self.tx.pointer_with(arg_tys.data[0], false, false, false, false);
			} else if a.typeref_kind(p0_tr) != front.aosoa.TypeRefKind.Pointer
				&& a0_u.kind == middle.types.TypeKind.Pointer {
				arg_tys.data[0] = a0_u.base_type();
			}
		}
		let valid_expected bool = expected != null && !middle.types.is_ty.poison(expected)
			&& !middle.types.contains_inferred(expected);

		for let mut gi usize = 0; gi < gp_len; gi += 1 {
			let gp front.aosoa.GenericParamId = .{ raw = a.span_get(gparams, gi) };
			let gname []u8 = a.gparam_name(gp);
			if a.gparam_kind(gp) == front.aosoa.GenericParamKind.Const {
				if !const_known.data[gi] {
					let mut cval u64 = 0;
					let mut found_c = false;
					for let mut pi usize = 0; pi < pcount; pi += 1 {
						let prm front.aosoa.ParamId = .{ raw = a.span_get(fn_params, pi) };
						if infer.param.const_arg(a, gname, a.param_ty(prm), arg_tys.data[pi], &cval) {
							found_c = true;
							break;
						}
					}
					if !found_c && valid_expected && fn_ret_tr.is_valid() {
						if infer.param.const_arg(a, gname, fn_ret_tr, expected, &cval) {
							found_c = true;
						}
					}
					if found_c {
						const_vals.data[gi] = cval;
						const_known.data[gi] = true;
						resolved.data[gi] = self.tx.usize_t;
					}
				}
				continue;
			}
			if !middle.types.contains_inferred(resolved.data[gi]) {
				continue;
			}
			let mut inferred ?*mut middle.types.StType = null;
			for let mut pi usize = 0; pi < pcount; pi += 1 {
				if pi < arg_tys.len
					&& (arg_tys.data[pi].kind == middle.types.TypeKind.IntLit
					|| arg_tys.data[pi].kind == middle.types.TypeKind.FloatLit)
					&& a.gparam_type_set(gp).len > 0 {
					continue;
				}
				let prm front.aosoa.ParamId = .{ raw = a.span_get(fn_params, pi) };
				let cand ?*mut middle.types.StType = infer.param.ty(
					a,
					gname,
					a.param_ty(prm),
					arg_tys.data[pi]
				);
				if cand != null && (inferred == null
					|| (!is_concrete_inferred(inferred) && is_concrete_inferred(cand))) {
					inferred = cand;
				}
			}
			if (!is_concrete_inferred(inferred)) && valid_expected && fn_ret_tr.is_valid() {
				let rcand ?*mut middle.types.StType = infer.param.ty(
					a,
					gname,
					fn_ret_tr,
					expected
				);
				if rcand != null && (inferred == null
					|| (!is_concrete_inferred(inferred) && is_concrete_inferred(rcand))) {
					inferred = rcand;
				}
			}
			if inferred != null && !middle.types.contains_inferred(inferred) {
				if explicit_gargs.len == 0 || gi >= (explicit_gargs.len cast usize) {
					resolved.data[gi] = inferred;
				} else {
					resolved.data[gi] = self.unify_inferred(resolved.data[gi], inferred);
				}
			}
		}
		// Pass 2: infer unresolved generic params from trait bounds on resolved params
		// (e.g., `<T u, R Rng<T>>` where only `R` appears in argument types).
		let mut progressed = true;
		for progressed {
			progressed = false;
			for let mut gi usize = 0; gi < gp_len; gi += 1 {
				let gp front.aosoa.GenericParamId = .{ raw = a.span_get(gparams, gi) };
				if a.gparam_kind(gp) == .Const
					|| !middle.types.contains_inferred(resolved.data[gi]) {
					continue;
				}
				let gname []u8 = a.gparam_name(gp);
				let mut cand_ty ?*mut middle.types.StType = null;
				let mut ambig = false;
				let mut ambig_trait []u8 = "";
				for let mut ri usize = 0; ri < gp_len && !ambig; ri += 1 {
					let rgp front.aosoa.GenericParamId = .{ raw = a.span_get(gparams, ri) };
					if a.gparam_kind(rgp) == .Const
						|| middle.types.contains_inferred(resolved.data[ri])
						|| middle.types.is_ty.poison(resolved.data[ri]) {
						continue;
					}
					let ru *mut middle.types.StType = middle.types.underlying(resolved.data[ri]);
					let rtbs = a.gparam_trait_bounds(rgp);
					for let mut bi usize = 0; bi < (rtbs.len cast usize) && !ambig; bi += 1 {
						let btr front.aosoa.TypeRefId = .{ raw = a.span_get(rtbs, bi) };
						if btr.is_null() {
							continue;
						}
						let bga = a.typeref_generic_args(btr);
						if bga.len == 0 {
							continue;
						}
						let mut pos isize = -1;
						for let mut k usize = 0; k < (bga.len cast usize); k += 1 {
							let ga front.aosoa.GenericArgId = .{ raw = a.span_get(bga, k) };
							let atr = a.garg_ty(ga);
							if atr.is_valid() && a.typeref_kind(atr) == .Named
								&& a.typeref_path(atr).len == 1 {
								let nm []u8 = a.str(.{
									raw = a.span_get(a.typeref_path(atr), 0)
								});
								if std.str.eq(nm, gname) {
									pos = k cast isize;
									break;
								}
							}
						}
						if pos < 0 {
							continue;
						}
						let bp = a.typeref_path(btr);
						if bp.len == 0 {
							continue;
						}
						let bname []u8 = a.str(.{ raw = a.span_get(bp, (bp.len - 1) cast usize) });
						if ru.kind == .TypeParam && ru.generic_param_id != 0 {
							let src_tbs = a.gparam_trait_bounds(.{ raw = ru.generic_param_id });
							for let mut sb usize = 0; sb < (src_tbs.len cast usize); sb += 1 {
								let str_tr front.aosoa.TypeRefId = .{
									raw = a.span_get(src_tbs, sb)
								};
								let sp = a.typeref_path(str_tr);
								if sp.len > 0 && std.str.eq(
									a.str(.{ raw = a.span_get(sp, (sp.len - 1) cast usize) }),
									bname
								) {
									let mut sargs = self.resolve_typeref_gargs(str_tr);
									if (pos cast usize) < sargs.len {
										let ct = sargs.data[pos cast usize];
										if middle.sema.generics.type_set_constraint.matches(
											a,
											gp,
											ct
										) {
											if cand_ty == null {
												cand_ty = ct;
											} else if !middle.types.eq(cand_ty, ct) {
												ambig = true;
												ambig_trait = bname;
											}
										}
									}
									sargs.free_array();
								}
							}
						} else {
							for let mut ti usize = 0; ti < self.trait_impls.len; ti += 1 {
								let te = self.trait_impls.data[ti];
								if std.str.eq(te.trait_name, bname)
									&& middle.types.eq(te.target_ty, ru)
									&& (pos cast usize) < te.trait_args.len {
									let ct = te.trait_args.data[pos cast usize];
									if middle.sema.generics.type_set_constraint.matches(
										a,
										gp,
										ct
									) {
										if cand_ty == null {
											cand_ty = ct;
										} else if !middle.types.eq(cand_ty, ct) {
											ambig = true;
											ambig_trait = bname;
										}
									}
								}
							}
							if ru.generic_origin_name.len > 0 {
								for let mut gii usize = 0; gii < self.generic_impls.len; gii += 1 {
									let ge = self.generic_impls.data[gii];
									let imp = ge.imp;
									if imp.is_valid() && !a.impl_is_inherent(imp)
										&& std.str.eq(a.impl_trait_name(imp), bname)
										&& self.generic_impl_matches_type(&ge, ru) {
										let igps = self.impl_eff_gparams(imp);
										let gcnt usize = if (igps.len cast usize)
											< ru.generic_args.len {
											igps.len cast usize
										} else {
											ru.generic_args.len
										};
										let prev_s = self.generic_subst.len;
										for let mut gk usize = 0; gk < gcnt; gk += 1 {
											let gpk front.aosoa.GenericParamId = .{
												raw = a.span_get(igps, gk)
											};
											let _ = self.generic_subst.push(
												&self.aosoa.arena,
												make_type_subst(
													a.gparam_name(gpk),
													ru.generic_args.data[gk]
												)
											);
										}
										let mut itargs = self.resolve_typeref_gargs(
											a.impl_trait_type(imp)
										);
										self.generic_subst.len = prev_s;
										if (pos cast usize) < itargs.len {
											let ct = itargs.data[pos cast usize];
											if middle.sema.generics.type_set_constraint.matches(
												a,
												gp,
												ct
											) {
												if cand_ty == null {
													cand_ty = ct;
												} else if !middle.types.eq(cand_ty, ct) {
													ambig = true;
													ambig_trait = bname;
												}
											}
										}
										itargs.free_array();
									}
								}
							}
						}
					}
				}
				if ambig {
					let mut mb [200]u8;
					let mut mp usize = 0;
					put.buf.str(&mb[0], &mp, 200, "ambiguous generic argument `");
					put.buf.str(&mb[0], &mp, 200, gname);
					put.buf.str(&mb[0], &mp, 200, "` inferred from trait bound `");
					put.buf.str(&mb[0], &mp, 200, ambig_trait);
					put.buf.str(&mb[0], &mp, 200, "`; specify explicitly (e.g. `");
					put.buf.str(&mb[0], &mp, 200, fname);
					put.buf.str(&mb[0], &mp, 200, "<...>(...)`)");
					front.log.report(
						self.diag,
						front.log.Level.Error,
						fn_loc,
						mb[0..mp],
						front.log.DiagCode.InvalidCall
					);
					resolved.data[gi] = self.tx.poison_t;
				} else if cand_ty != null {
					resolved.data[gi] = cand_ty;
					progressed = true;
				}
			}
		}
		for let mut gi usize = 0; gi < gp_len; gi += 1 {
			let gp front.aosoa.GenericParamId = .{ raw = a.span_get(gparams, gi) };
			if a.gparam_kind(gp) == .Const {
				continue;
			}
			if middle.types.contains_inferred(resolved.data[gi]) {
				if explicit_gargs.len > 0 && gi < (explicit_gargs.len cast usize) {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						fn_loc,
						"cannot infer generic type argument for `_`",
						front.log.DiagCode.TypeMismatch
					);
				} else if a.gparam_type_set(gp).len > 0 {
					let mut mb [160]u8;
					let mut mp usize = 0;
					put.buf.str(&mb[0], &mp, 160, "no matching public function for call to `");
					put.buf.str(&mb[0], &mp, 160, fname);
					put.buf.str(&mb[0], &mp, 160, "`");
					front.log.report(
						self.diag,
						front.log.Level.Error,
						fn_loc,
						mb[0..mp],
						front.log.DiagCode.InvalidCall
					);
				}
				resolved.data[gi] = self.tx.poison_t;
			}
		}
		arg_tys.free_array();
	}

	for let mut i usize = 0; i < gp_len; i += 1 {
		let gp front.aosoa.GenericParamId = .{ raw = a.span_get(gparams, i) };
		if a.gparam_kind(gp) == .Const && !const_known.data[i] {
			front.log.report(
				self.diag, .Error, call_span.start,
				"cannot infer constant generic argument", .InvalidCall
			);
			resolved.free_array();
			const_vals.free_array();
			const_known.free_array();
			return null;
		}
	}
	const_known.free_array();

	for let mut i usize = 0; i < self.generic_fns.len; i += 1 {
		let inst = self.generic_fns.data[i];
		let self_match = (inst.self_ty == null && self.current_self_ty == null)
			|| (inst.self_ty != null && self.current_self_ty != null
				&& middle.types.eq(inst.self_ty, self.current_self_ty));
		if self_match && inst.origin_fn.eq(fn_d) && inst.args.len == resolved.len {
			let mut all_eq = true;
			for let mut j usize = 0; j < resolved.len; j += 1 {
				if !middle.types.eq(inst.args.data[j], resolved.data[j])
					|| (j < gp_len && inst.const_args.data[j] != const_vals.data[j]) {
					all_eq = false;
					break;
				}
			}
			if all_eq {
				resolved.free_array();
				const_vals.free_array();
				return inst.sym;
			}
		}
	}

	let prev_len = self.generic_subst.len;
	let count usize = if gp_len < resolved.len {
		gp_len
	} else {
		resolved.len
	};
	for let mut i usize = 0; i < count; i += 1 {
		let gp front.aosoa.GenericParamId = .{ raw = a.span_get(gparams, i) };
		if a.gparam_kind(gp) == front.aosoa.GenericParamKind.Const {
			let ge middle.sema.generics.GenericSubstEntry = .{
				name = a.gparam_name(gp),
				is_const = true,
				ty = self.resolve_type(a.gparam_const_type(gp)),
				const_val = const_vals.data[i] cast i64,
				gp_id = 0
			};
			let _ = self.generic_subst.push(&self.aosoa.arena, ge);
			continue;
		}
		let ge middle.sema.generics.GenericSubstEntry = .{
			name = a.gparam_name(gp),
			is_const = false,
			ty = resolved.data[i],
			const_val = 0,
			gp_id = 0
		};
		let _ = self.generic_subst.push(&self.aosoa.arena, ge);
	}
	for let mut i usize = 0; i < count; i += 1 {
		let gp front.aosoa.GenericParamId = .{ raw = a.span_get(gparams, i) };
		if a.gparam_kind(gp) == front.aosoa.GenericParamKind.Const {
			continue;
		}
		let _ = middle.sema.generics.type_set_constraint.check(
			self.diag,
			a,
			gp,
			resolved.data[i],
			fn_loc
		);
		let tbs = a.gparam_trait_bounds(gp);
		let ru_chk *mut middle.types.StType = middle.types.underlying(resolved.data[i]);
		if tbs.len > 0 {
			let is_prim bool = ru_chk.kind == middle.types.TypeKind.UInt || ru_chk.kind
				== middle.types.TypeKind.SInt || ru_chk.kind == middle.types.TypeKind.Float
				|| ru_chk.kind == middle.types.TypeKind.Bool;
			let mut has_user_trait = false;
			for let mut bi usize = 0; bi < (tbs.len cast usize); bi += 1 {
				let btr front.aosoa.TypeRefId = .{ raw = a.span_get(tbs, bi) };
				if btr.is_valid() {
					let bp = a.typeref_path(btr);
					let bname []u8 = if bp.len > 0 {
						a.str(.{ raw = a.span_get(bp, (bp.len - 1) cast usize) })
					} else {
						a.typeref_name(btr)
					};
					for let mut ti usize = 0; ti < self.traits.len; ti += 1 {
						if std.str.eq(a.trait_name(self.traits.data[ti]), bname) {
							has_user_trait = true;
							break;
						}
					}
				}
			}
			if is_prim || has_user_trait {
				self.check_trait_bounds(gp, resolved.data[i], call_span);
			}
		}
	}

	let mut ptypes front.aosoa.PtrList<middle.types.StType> =
		front.aosoa.PtrList<middle.types.StType>.empty();
	let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
	if origin_sym.mod_path.len > 0 {
		self.current_mod_path = &origin_sym.mod_path;
	}
	let _ = self.scopes.enter();
	self.bind_const_parameters(prev_len, fn_loc);
	for let mut i usize = 0; i < (fn_params.len cast usize); i += 1 {
		let prm front.aosoa.ParamId = .{ raw = a.span_get(fn_params, i) };
		let _ = ptypes.push(&self.aosoa.arena, self.resolve_type(a.param_ty(prm)));
	}
	let ret_tr = a.fn_ret(fn_d);
	let rty *mut middle.types.StType = if ret_tr.is_valid() {
		self.resolve_type(ret_tr)
	} else {
		self.tx.unit_t
	};
	self.scopes.leave();
	self.current_mod_path = prev_mod;
	let fty *mut middle.types.StType = self.tx.function_of(
		ptypes,
		rty,
		a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.VARIADIC),
		middle.types.AbiKind.Stella
	);
	fty.is_pure = attr.pure(self.diag, a, a.fn_attrs(fn_d), a.fn_loc(fn_d), false);
	let fn_disc attr.DiscardAttrInfo = attr.discard(null, a, a.fn_attrs(fn_d), false);
	fty.allows_discard = fn_disc.kind == attr.DiscardAttrKind.Allow;
	fty.no_discard = fn_disc.kind == attr.DiscardAttrKind.Require;
	fty.no_discard_msg = fn_disc.msg;
	ptypes.free_array();

	let idx = self.generic_fns.len;
	let mut mangled []u8 = fname;
	let total = 4 + fname.len + 5;
	let buf ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(&self.aosoa.arena, total) cast ?[*]mut u8;
	if buf != null {
		buf[0] = 's' cast u8;
		buf[1] = 't' cast u8;
		buf[2] = 'g' cast u8;
		buf[3] = '$' cast u8;
		std.mem.copy((&buf[4]) cast [*]mut u8, fname.ptr, fname.len);
		let mut pos = 4 + fname.len;
		buf[pos] = '$' cast u8;
		pos += 1;
		for let mut d usize = 0; d < 4; d += 1 {
			let nib = ((idx >> ((3 - d) * 4)) & 0xF) cast u8;
			buf[pos] = if nib < 10 { ('0' cast u8 + nib) } else { ('a' cast u8 + (nib - 10)) };
			pos += 1;
		}
		mangled = buf[0..pos];
	}

	let mut sym middle.symbol.Symbol = middle.symbol.Symbol.new(
		middle.symbol.SymKind.Fn,
		fname,
		fn_loc
	);
	sym.mangled = mangled;
	sym.ty = fty;
	sym.fn_decl = fn_d;
	sym.is_pub = a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.PUB) || origin_sym.is_pub;
	sym.mod_path = origin_sym.mod_path;

	let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(
		&self.aosoa.arena,
		@of.size(middle.symbol.Symbol)
	);
	if raw == null {
		self.generic_subst.len = prev_len;
		return null;
	}
	let sym_ptr *mut middle.symbol.Symbol = raw cast *mut middle.symbol.Symbol;
	*sym_ptr = sym;
	let mut has_abstract_arg = middle.types.has_abstract(fty);
	if !has_abstract_arg {
		for let mut ai usize = 0; ai < resolved.len; ai += 1 {
			if middle.types.has_abstract(resolved.data[ai]) {
				has_abstract_arg = true;
				break;
			}
		}
	}
	if has_abstract_arg {
		self.generic_subst.len = prev_len;
		return sym_ptr;
	}
	let mut substitutions front.aosoa.ValList<middle.sema.generics.GenericSubstEntry> =
		front.aosoa.ValList<middle.sema.generics.GenericSubstEntry>.empty();
	for let mut ei usize = 0; ei < self.generic_subst.len; ei += 1 {
		let _ = substitutions.push(&a.arena, self.generic_subst.data[ei]);
	}
	let body = front.aosoa.clone.stmt(a, a.fn_body(fn_d));
	let inst GenericFnInst = .{
		origin_fn = fn_d,
		args = resolved,
		const_args = const_vals,
		body = body,
		sym = sym_ptr,
		mod_path = origin_sym.mod_path,
		self_ty = self.current_self_ty,
		substitutions = substitutions
	};
	let _ = self.generic_fns.push(&a.arena, inst);

	if !a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXTERN) && body.is_valid()
		&& !a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.MACRO) {
		let prev_mod2 ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		let prev_imp2 = self.in_imported_mod;
		if origin_sym.mod_path.len > 0 {
			self.current_mod_path = &origin_sym.mod_path;
		} else {
			self.current_mod_path = null;
		}
		if origin_sym.is_imported {
			self.in_imported_mod = true;
		}
		// Isolate scope lookup to root/module scopes so caller locals do not shadow module names.
		let saved_scopes = self.scopes.scopes;
		let prev_local_min = self.local_scope_min_depth;
		self.scopes.scopes = front.aosoa.PtrList<middle.symbol.Scope>.empty();
		if saved_scopes.len > 0 {
			let _ = self.scopes.scopes.push(&self.aosoa.arena, saved_scopes.data[0]);
		}
		self.local_scope_min_depth = self.scopes.scopes.len;
		let _ = self.scopes.enter();
		let prev_loop = self.checking_loop;
		self.checking_loop = front.aosoa.null_id.STMT;
		self.bind_const_parameters(prev_len, fn_loc);
		let prev_ret *mut middle.types.StType = self.current_ret_ty;
		let prev_ret_loc = self.current_ret_loc;
		let prev_in_fn = self.in_fn_scope;
		let prev_in_pure = self.in_pure_fn;
		let prev_in_const = self.in_const_fn;
		let prev_in_yield = self.in_yield_scope;
		let prev_yield ?*mut middle.types.StType = self.current_yield_ty;
		let prev_yield_inf ?*mut middle.types.StType = self.yield_inferred_ty;
		let prev_fn_gparams = self.active_fn_gparams;
		self.active_fn_gparams = a.fn_generic_params(fn_d);
		let is_cfn = a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.CONST);
		self.in_fn_scope = true;
		self.in_const_fn = is_cfn;
		self.in_pure_fn = is_cfn || fty.is_pure;
		self.in_yield_scope = false;
		self.current_yield_ty = null;
		self.yield_inferred_ty = null;
		let return_ref = a.fn_ret(fn_d);
		self.current_ret_loc = if return_ref.is_valid() {
			a.typeref_loc(return_ref)
		} else {
			a.fn_loc(fn_d)
		};
		self.current_ret_ty = rty;
		for let mut i usize = 0; i < (fn_params.len cast usize); i += 1 {
			let prm front.aosoa.ParamId = .{ raw = a.span_get(fn_params, i) };
			let mut psym middle.symbol.Symbol = middle.symbol.Symbol.new(
				middle.symbol.SymKind.Param,
				a.param_name(prm),
				a.param_loc(prm)
			);
			psym.ty = fty.fn_params.data[i];
			psym.is_mutable = a.param_flag(prm, front.aosoa.attr_flag.param.MUTABLE);
			let _ = self.scopes.define(psym);
		}
		let saved_lits = self.inferred_lit_syms.len;
		let saved_lit_exprs = self.inferred_lit_exprs.len;
		let saved_lit_edges = self.inferred_lit_edges.len;
		let saved_deferred = self.deferred_macro_calls.len;
		let _ = self.check_block_value(body, rty);
		let prev_flushing = self.flushing_deferred_macros;
		self.flushing_deferred_macros = true;
		for let mut di usize = saved_deferred; di < self.deferred_macro_calls.len; di += 1 {
			let dm = self.deferred_macro_calls.data[di];
			let prev_dm_self ?*mut middle.types.StType = self.current_self_ty;
			if dm.self_ty != null {
				self.current_self_ty = dm.self_ty;
			}
			self.check_macro_expansion(dm.sym, dm.fn_type, dm.call, dm.raw_args);
			self.current_self_ty = prev_dm_self;
		}
		self.flushing_deferred_macros = prev_flushing;
		self.deferred_macro_calls.len = saved_deferred;
		self.inferred_lit_syms.len = saved_lits;
		self.inferred_lit_exprs.len = saved_lit_exprs;
		self.inferred_lit_edges.len = saved_lit_edges;
		self.checking_loop = prev_loop;
		self.current_ret_ty = prev_ret;
		self.current_ret_loc = prev_ret_loc;
		self.in_fn_scope = prev_in_fn;
		self.in_pure_fn = prev_in_pure;
		self.in_const_fn = prev_in_const;
		self.in_yield_scope = prev_in_yield;
		self.current_yield_ty = prev_yield;
		self.yield_inferred_ty = prev_yield_inf;
		self.active_fn_gparams = prev_fn_gparams;
		self.scopes.leave();
		self.scopes.scopes.free_array();
		self.scopes.scopes = saved_scopes;
		self.local_scope_min_depth = prev_local_min;
		self.in_imported_mod = prev_imp2;
		self.current_mod_path = prev_mod2;
	}

	self.generic_subst.len = prev_len;
	sym_ptr
}

impl SemaContext {
	/// Returns the checked specialization associated with a resolved function symbol.
	pub fn find_fn_specialization(
		self *Self,
		sym *middle.symbol.Symbol
	) ?*GenericFnInst {
		if sym.fn_decl.is_null() || self.aosoa.fn_generic_params(sym.fn_decl).len == 0 {
			return null;
		}
		for let mut i usize = 0; i < self.generic_fns.len; i += 1 {
			let inst *GenericFnInst = &self.generic_fns.data[i];
			if (inst.sym cast *middle.symbol.Symbol) == sym {
				return inst;
			}
		}
		null
	}

	/// Returns the `Self` type for an `impl`/`trait` macro symbol, or null for free macros.
	pub fn find_macro_self_ty(
		self *Self,
		sym *middle.symbol.Symbol
	) ?*mut middle.types.StType {
		for let mut i usize = 0; i < self.impl_methods.len; i += 1 {
			let entry = self.impl_methods.data[i];
			if (entry.sym cast *middle.symbol.Symbol) == sym {
				return entry.target_ty;
			}
		}
		let inst ?*GenericFnInst = self.find_fn_specialization(sym);
		if inst != null {
			return inst.self_ty;
		}
		null
	}

	/// Makes the resolved substitutions available for a macro body.
	pub fn push_macro_substitutions(self *mut Self, sym *middle.symbol.Symbol) {
		let a *front.aosoa.AoSoAContext = self.aosoa;
		for let mut i usize = 0; i < self.impl_methods.len; i += 1 {
			let entry = self.impl_methods.data[i];
			if (entry.sym cast *middle.symbol.Symbol) == sym {
				let gparams = entry.generic_params;
				let count usize = if (gparams.len cast usize) < entry.target_ty.generic_args.len {
					gparams.len cast usize
				} else {
					entry.target_ty.generic_args.len
				};
				for let mut k usize = 0; k < count; k += 1 {
					let gp front.aosoa.GenericParamId = .{ raw = a.span_get(gparams, k) };
					let _ = self.generic_subst.push(
						&self.aosoa.arena,
						make_type_subst(a.gparam_name(gp), entry.target_ty.generic_args.data[k])
					);
				}
				let tgps = entry.trait_gparams;
				let tcnt usize = if (tgps.len cast usize) < entry.trait_args.len {
					tgps.len cast usize
				} else {
					entry.trait_args.len
				};
				for let mut k usize = 0; k < tcnt; k += 1 {
					let gp front.aosoa.GenericParamId = .{ raw = a.span_get(tgps, k) };
					let _ = self.generic_subst.push(
						&self.aosoa.arena,
						make_type_subst(a.gparam_name(gp), entry.trait_args.data[k])
					);
				}
				break;
			}
		}
		let inst ?*GenericFnInst = self.find_fn_specialization(sym);
		if inst != null {
			for let mut i usize = 0; i < inst.substitutions.len; i += 1 {
				let _ = self.generic_subst.push(&self.aosoa.arena, inst.substitutions.data[i]);
			}
		}
	}

	fn bind_const_parameters(self *mut Self, first usize, loc front.log.SourceLoc) {
		for let mut i usize = first; i < self.generic_subst.len; i += 1 {
			let entry = self.generic_subst.data[i];
			if entry.is_const {
				let mut sym middle.symbol.Symbol =
					middle.symbol.Symbol.new(.Const, entry.name, loc);
				sym.ty = entry.ty;
				sym.is_mutable = false;
				sym.has_const_value = entry.gp_id == 0;
				sym.is_expansion_binding = true;
				sym.const_int_val = entry.const_val cast u64;
				sym.const_bool_val = entry.const_val != 0;
				let _ = self.scopes.define(sym);
			}
		}
	}

	/// Pushes rigid definition-time `TypeParam` and abstract `Const` substitutions for `gparams`.
	pub fn push_abstract_generic_params(self *mut Self, gparams front.aosoa.SpanU32) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		for let mut i usize = 0; i < (gparams.len cast usize); i += 1 {
			let gp front.aosoa.GenericParamId = .{ raw = a.span_get(gparams, i) };
			let gname []u8 = a.gparam_name(gp);
			if a.gparam_kind(gp) == front.aosoa.GenericParamKind.Const {
				let cty *mut middle.types.StType = self.resolve_type(a.gparam_const_type(gp));
				let ge middle.sema.generics.GenericSubstEntry = .{
					name = gname,
					is_const = true,
					ty = cty,
					const_val = 0,
					gp_id = gp.raw
				};
				let _ = self.generic_subst.push(&self.aosoa.arena, ge);
			} else {
				let tp *mut middle.types.StType = self.tx.type_param(gname, gp.raw);
				let ge middle.sema.generics.GenericSubstEntry = .{
					name = gname,
					is_const = false,
					ty = tp,
					const_val = 0,
					gp_id = gp.raw
				};
				let _ = self.generic_subst.push(&self.aosoa.arena, ge);
			}
		}
	}
}

impl SemaContext {
	/// Executes `instantiate_mapper_for_arg`.
	pub fn instantiate_mapper_for_arg(
		self *mut SemaContext,
		msym ?*middle.symbol.Symbol,
		arg front.aosoa.ExprId
	) {
		if msym == null || arg.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let st_ptr ?*opaque = a.expr_sema_ty(arg);
		let aty *mut middle.types.StType = if st_ptr != null {
			(st_ptr mutcast) cast *mut middle.types.StType
		} else {
			self.tx.unit_t
		};
		for let mut qi usize = 0; qi < self.imported_syms.len; qi += 1 {
			let qs = self.imported_syms.data[qi];
			if qs.sym.fn_decl.is_null()
				|| a.fn_generic_params(qs.sym.fn_decl).len > 0
				|| !std.str.eq(qs.sym.simple, msym.simple) {
				continue;
			}
			if !SemaContext.mod_paths_equal(&qs.mod_path, &msym.mod_path) {
				continue;
			}
			let qty ?*mut middle.types.StType = qs.sym.ty;
			if qty != null {
				let cqu *mut middle.types.StType = middle.types.underlying(qty);
				if cqu.kind == middle.types.TypeKind.Function && cqu.fn_params.len == 1
					&& middle.types.is_ty.assignable(cqu.fn_params.data[0], aty) {
					return;
				}
			}
		}
		let mut one [1]u32;
		one[0] = arg.raw;
		let one_sp = a.push_u32_span(one[0..1]);
		for let mut qi usize = 0; qi < self.imported_syms.len; qi += 1 {
			let qs = self.imported_syms.data[qi];
			if qs.sym.fn_decl.is_null()
				|| a.fn_generic_params(qs.sym.fn_decl).len != 1
				|| !std.str.eq(qs.sym.simple, msym.simple) {
				continue;
			}
			if !SemaContext.mod_paths_equal(&qs.mod_path, &msym.mod_path) {
				continue;
			}
			let gp front.aosoa.GenericParamId = .{
				raw = a.span_get(a.fn_generic_params(qs.sym.fn_decl), 0)
			};
			if middle.sema.generics.type_set_constraint.matches(a, gp, aty) {
				let _ = self.instantiate_generic_fn(
					qs.sym,
					one_sp,
					front.aosoa.EMPTY_SPAN,
					null,
					a.expr_span(arg)
				);
				break;
			}
		}
	}

	/// Walks an expression in a macro body to instantiate variadic splice mappers.
	pub fn instantiate_variadic_mappers_expr(
		self *mut SemaContext,
		me front.aosoa.ExprId,
		call_e front.aosoa.ExprId,
		fixed_argc usize
	) {
		if me.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let ek = a.expr_kind(me);
		if ek == front.aosoa.ExprKind.Call {
			let margs = a.expr_args(me);
			let mlhs = a.expr_lhs(me);
			if margs.len == 1 {
				let a0 front.aosoa.ExprId = .{ raw = a.span_get(margs, 0) };
				let symbol ?*opaque = if mlhs.is_valid() { a.expr_sema_sym(mlhs) } else { null };
				if a0.is_valid() && a.expr_kind(a0) == front.aosoa.ExprKind.VariadicSplice
					&& symbol != null {
					let msym = symbol cast *middle.symbol.Symbol;
					let cargs = a.expr_args(call_e);
					for let mut i usize = fixed_argc; i < (cargs.len cast usize); i += 1 {
						self.instantiate_mapper_for_arg(msym, .{ raw = a.span_get(cargs, i) });
					}
					return;
				}
			}
			self.instantiate_variadic_mappers_expr(mlhs, call_e, fixed_argc);
			for let mut i usize = 0; i < (margs.len cast usize); i += 1 {
				self.instantiate_variadic_mappers_expr(
					.{ raw = a.span_get(margs, i) },
					call_e,
					fixed_argc
				);
			}
			return;
		}
		match ek {
			.Unary => {
				self.instantiate_variadic_mappers_expr(a.expr_rhs(me), call_e, fixed_argc);
			}
			.Binary | .Assign | .Index | .Slice => {
				self.instantiate_variadic_mappers_expr(a.expr_lhs(me), call_e, fixed_argc);
				self.instantiate_variadic_mappers_expr(a.expr_rhs(me), call_e, fixed_argc);
				if ek == .Index || ek == .Slice {
					self.instantiate_variadic_mappers_expr(
						a.expr_index_low(me),
						call_e,
						fixed_argc
					);
				}
			}
			.AddrOf | .Deref | .Cast | .Mutcast | .Member => {
				self.instantiate_variadic_mappers_expr(a.expr_lhs(me), call_e, fixed_argc);
			}
			.StructLit | .ArrayLit | .VariantInit => {
				if ek != .ArrayLit {
					self.instantiate_variadic_mappers_expr(a.expr_lhs(me), call_e, fixed_argc);
				}
				let margs = a.expr_args(me);
				for let mut i usize = 0; i < (margs.len cast usize); i += 1 {
					self.instantiate_variadic_mappers_expr(
						.{ raw = a.span_get(margs, i) },
						call_e,
						fixed_argc
					);
				}
			}
			.Block => {
				self.instantiate_variadic_mappers_stmt(a.expr_block(me), call_e, fixed_argc);
			}
			.If => {
				self.instantiate_variadic_mappers_expr(a.expr_lhs(me), call_e, fixed_argc);
				self.instantiate_variadic_mappers_stmt(a.expr_block(me), call_e, fixed_argc);
				self.instantiate_variadic_mappers_expr(a.expr_rhs(me), call_e, fixed_argc);
			}
			.Match => {
				self.instantiate_variadic_mappers_expr(a.expr_lhs(me), call_e, fixed_argc);
				self.instantiate_variadic_mappers_stmt(a.expr_block(me), call_e, fixed_argc);
			}
			_ => {}
		}
	}

	/// Walks a statement in a macro body to instantiate variadic splice mappers.
	pub fn instantiate_variadic_mappers_stmt(
		self *mut SemaContext,
		ms front.aosoa.StmtId,
		call_e front.aosoa.ExprId,
		fixed_argc usize
	) {
		if ms.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let kind = a.stmt_kind(ms);
		if a.stmt_expands(ms) {
			self.instantiate_variadic_mappers_stmt(a.expansion(ms), call_e, fixed_argc);
			return;
		}
		match kind {
			.Block => {
				let body = a.stmt_body(ms);
				for let mut i usize = 0; i < (body.len cast usize); i += 1 {
					self.instantiate_variadic_mappers_stmt(
						.{ raw = a.span_get(body, i) },
						call_e,
						fixed_argc
					);
				}
				self.instantiate_variadic_mappers_expr(a.stmt_tail_expr(ms), call_e, fixed_argc);
			}
			.ExprStmt => self.instantiate_variadic_mappers_expr(
				a.stmt_expr(ms),
				call_e,
				fixed_argc
			),
			.Return | .Yield => self.instantiate_variadic_mappers_expr(
				a.stmt_ret_val(ms),
				call_e,
				fixed_argc
			),
			.If => {
				self.instantiate_variadic_mappers_expr(a.stmt_cond(ms), call_e, fixed_argc);
				self.instantiate_variadic_mappers_stmt(a.stmt_then_block(ms), call_e, fixed_argc);
				self.instantiate_variadic_mappers_stmt(a.stmt_else_block(ms), call_e, fixed_argc);
			}
			.For => {
				self.instantiate_variadic_mappers_stmt(a.stmt_loop_body(ms), call_e, fixed_argc);
			}
			_ => {}
		}
	}

	/// Executes `recheck_fn_body` (recheck fn body).
	pub fn recheck_fn_body(
		self *mut SemaContext,
		fn_decl front.aosoa.FnDeclId,
		fn_ty ?*mut middle.types.StType
	) {
		if fn_decl.is_null() || fn_ty == null {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let body = a.fn_body(fn_decl);
		if body.is_null() {
			return;
		}
		let _ = self.scopes.enter();
		let prev_ret *mut middle.types.StType = self.current_ret_ty;
		let prev_ret_loc = self.current_ret_loc;
		let prev_in_fn = self.in_fn_scope;
		let prev_in_pure = self.in_pure_fn;
		let prev_in_const = self.in_const_fn;
		let prev_in_yield = self.in_yield_scope;
		let prev_yield ?*mut middle.types.StType = self.current_yield_ty;
		let prev_yield_inf ?*mut middle.types.StType = self.yield_inferred_ty;
		let prev_imp = self.in_imported_mod;
		let prev_fn_gparams = self.active_fn_gparams;
		self.active_fn_gparams = a.fn_generic_params(fn_decl);
		let is_cfn = a.fn_flag(fn_decl, front.aosoa.decl_flag.fn_decl.CONST);
		self.in_fn_scope = true;
		self.in_const_fn = is_cfn;
		self.in_pure_fn = is_cfn || fn_ty.is_pure;
		self.in_yield_scope = false;
		self.current_yield_ty = null;
		self.yield_inferred_ty = null;
		let return_ref = a.fn_ret(fn_decl);
		self.current_ret_loc = if return_ref.is_valid() {
			a.typeref_loc(return_ref)
		} else {
			a.fn_loc(fn_decl)
		};
		self.current_ret_ty = fn_ty.return_type();
		self.in_imported_mod = true;
		let fn_params = a.fn_params(fn_decl);
		for let mut i usize = 0; i < (fn_params.len cast usize); i += 1 {
			let prm front.aosoa.ParamId = .{ raw = a.span_get(fn_params, i) };
			let mut psym middle.symbol.Symbol = middle.symbol.Symbol.new(
				middle.symbol.SymKind.Param,
				a.param_name(prm),
				a.param_loc(prm)
			);
			psym.ty = if i < fn_ty.fn_params.len {
				fn_ty.fn_params.data[i]
			} else {
				self.tx.unit_t
			};
			psym.is_mutable = a.param_flag(prm, front.aosoa.attr_flag.param.MUTABLE);
			let _ = self.scopes.define(psym);
		}
		let saved_lits = self.inferred_lit_syms.len;
		let saved_lit_exprs = self.inferred_lit_exprs.len;
		let saved_lit_edges = self.inferred_lit_edges.len;
		let saved_deferred = self.deferred_macro_calls.len;
		let fn_ret *mut middle.types.StType = fn_ty.return_type();
		if !middle.types.is_ty.unit(fn_ret) {
			let _ = self.check_block_value(body, fn_ret);
		} else {
			self.check_stmt(body);
		}
		let prev_flushing = self.flushing_deferred_macros;
		self.flushing_deferred_macros = true;
		for let mut di usize = saved_deferred; di < self.deferred_macro_calls.len; di += 1 {
			let dm = self.deferred_macro_calls.data[di];
			let prev_dm_self ?*mut middle.types.StType = self.current_self_ty;
			if dm.self_ty != null {
				self.current_self_ty = dm.self_ty;
			}
			self.check_macro_expansion(dm.sym, dm.fn_type, dm.call, dm.raw_args);
			self.current_self_ty = prev_dm_self;
		}
		self.flushing_deferred_macros = prev_flushing;
		self.deferred_macro_calls.len = saved_deferred;
		self.inferred_lit_syms.len = saved_lits;
		self.inferred_lit_exprs.len = saved_lit_exprs;
		self.inferred_lit_edges.len = saved_lit_edges;
		self.in_imported_mod = prev_imp;
		self.current_ret_ty = prev_ret;
		self.current_ret_loc = prev_ret_loc;
		self.in_fn_scope = prev_in_fn;
		self.in_pure_fn = prev_in_pure;
		self.in_const_fn = prev_in_const;
		self.in_yield_scope = prev_in_yield;
		self.current_yield_ty = prev_yield;
		self.yield_inferred_ty = prev_yield_inf;
		self.active_fn_gparams = prev_fn_gparams;
		self.scopes.leave();
	}
}

/// Type-set overload matching for definition-time generic calls.
pub mod type_set_overload {
	mod param {
		pub fn first_constrained(
		a *front.aosoa.AoSoAContext,
		t ?*mut middle.types.StType
	) ?*mut middle.types.StType {
		if t == null {
			return null;
		}
		let u *mut middle.types.StType = middle.types.underlying(t);
		match u.kind {
			.TypeParam => {
				if u.generic_param_id != 0 {
					let gp front.aosoa.GenericParamId = .{ raw = u.generic_param_id };
					if a.gparam_type_set(gp).len > 0 {
						return u;
					}
				}
				return null;
			}
			.Pointer | .Slice | .Array => return param.first_constrained(a, u.base_type()),
			_ => return null
		}
	}

		pub fn subst(
		tx *mut middle.types.TypeContext,
		t *mut middle.types.StType,
		tp *mut middle.types.StType,
		repl *mut middle.types.StType
	) *mut middle.types.StType {
		let u *mut middle.types.StType = middle.types.underlying(t);
		if u.kind == .TypeParam && u.generic_param_id == tp.generic_param_id {
			return repl;
		}
		match u.kind {
			.Pointer => {
				let b = param.subst(tx, u.base_type(), tp, repl);
				return tx.pointer_with(b, u.is_mutable, u.is_volatile, u.is_many, u.is_nullable);
			}
			.Slice => {
				let b = param.subst(tx, u.base_type(), tp, repl);
				return tx.slice(b, u.is_mutable, u.is_volatile);
			}
			.Array => {
				let b = param.subst(tx, u.base_type(), tp, repl);
				return if u.array_len_param != 0 {
					tx.const_param_array(b, u.array_len_param, u.name)
				} else {
					tx.array_of(b, u.array_len)
				};
			}
			_ => return t
		}
	}

	}

	fn expand_members(
		ctx *mut SemaContext,
		gp front.aosoa.GenericParamId,
		out *mut front.aosoa.PtrList<middle.types.StType>
	) bool {
		let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
		let ts = a.gparam_type_set(gp);
		if ts.len == 0 {
			return false;
		}
		for let mut i usize = 0; i < (ts.len cast usize); i += 1 {
			let m front.aosoa.TypeSetMemberId = .{ raw = a.span_get(ts, i) };
			match a.tsm_kind(m) {
				.Sint | .Uint => return false,
				.Float => {
					let _ = out.push(&a.arena, ctx.tx.float_ty(16));
					let _ = out.push(&a.arena, ctx.tx.float_ty(32));
					let _ = out.push(&a.arena, ctx.tx.float_ty(64));
					let _ = out.push(&a.arena, ctx.tx.float_ty(128));
				}
				.Exact => {
					let n []u8 = a.tsm_name(m);
					let prim ?*mut middle.types.StType = middle.types.prim_from_name(&ctx.tx, n);
					if prim != null {
						let _ = out.push(&a.arena, prim);
					} else {
						let sym ?*mut middle.symbol.Symbol = ctx.scopes.lookup(n);
						let mut resolved_exact = false;
						if sym != null {
							let sty ?*mut middle.types.StType = sym.ty;
							if sty != null {
								let _ = out.push(&a.arena, sty);
								resolved_exact = true;
							}
						}
						if !resolved_exact {
							return false;
						}
					}
				}
			}
		}
		out.len > 0
	}

	/// Matches `arg_tys` against overloaded `candidates` across every member of a type set.
	pub fn match_call(
		ctx *mut SemaContext,
		candidates *front.aosoa.PtrList<middle.symbol.Symbol>,
		arg_tys *front.aosoa.PtrList<middle.types.StType>,
		fname []u8
	) ?*mut middle.symbol.Symbol {
		let a *mut front.aosoa.AoSoAContext = ctx.aosoa;
		let mut tp ?*mut middle.types.StType = null;
		for let mut ai usize = 0; ai < arg_tys.len; ai += 1 {
			tp = param.first_constrained(a, arg_tys.data[ai]);
			if tp != null {
				break;
			}
		}
		if tp == null {
			return null;
		}
		let mut members = front.aosoa.PtrList<middle.types.StType>.empty();
		if !expand_members(ctx, .{ raw = tp.generic_param_id }, &members) {
			members.free_array();
			return null;
		}
		let mut common_ret ?*mut middle.types.StType = null;
		let mut ret_is_tp = false;
		let mut all_pure = true;
		for let mut mi usize = 0; mi < members.len; mi += 1 {
			let m = members.data[mi];
			let mut matched_ret ?*mut middle.types.StType = null;
			let mut matched_pure = false;
			for let mut ci usize = 0; ci < candidates.len; ci += 1 {
				let csym *mut middle.symbol.Symbol = candidates.data[ci];
				let cty *mut middle.types.StType = middle.types.underlying(
					ctx.symbol_type(csym)
				);
				if cty.kind != .Function || cty.fn_params.len != arg_tys.len {
					continue;
				}
				let mut ok = true;
				for let mut pi usize = 0; pi < arg_tys.len; pi += 1 {
					let c_arg = param.subst(&ctx.tx, arg_tys.data[pi], tp, m);
					if !middle.types.is_ty.assignable(cty.fn_params.data[pi], c_arg) {
						ok = false;
						break;
					}
				}
				if ok {
					matched_ret = cty.return_type();
					matched_pure = cty.is_pure;
					break;
				}
			}
			if matched_ret == null {
				members.free_array();
				return null;
			}
			if !matched_pure {
				all_pure = false;
			}
			if mi == 0 {
				if middle.types.eq(matched_ret, m) {
					ret_is_tp = true;
				} else {
					common_ret = matched_ret;
				}
			} else if ret_is_tp {
				if !middle.types.eq(matched_ret, m) {
					members.free_array();
					return null;
				}
			} else if !middle.types.eq(matched_ret, common_ret) {
				members.free_array();
				return null;
			}
		}
		members.free_array();
		let ret_ty *mut middle.types.StType = if ret_is_tp {
			tp
		} else if common_ret != null {
			common_ret
		} else {
			return null;
		};
		let fty *mut middle.types.StType = ctx.tx.function_of(
			*arg_tys,
			ret_ty,
			false,
			middle.types.AbiKind.Stella
		);
		fty.is_pure = all_pure;
		let mut syn = middle.symbol.Symbol.new(.Fn, fname, front.log.SourceLoc.empty());
		syn.ty = fty;
		let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(
			&a.arena,
			@of.size(middle.symbol.Symbol)
		);
		if raw == null {
			return null;
		}
		let ptr = raw cast *mut middle.symbol.Symbol;
		*ptr = syn;
		ptr
	}
}
