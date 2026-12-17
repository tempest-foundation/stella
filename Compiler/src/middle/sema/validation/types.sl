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
	fn resolve_self_type(self *mut SemaContext, loc front.log.SourceLoc) *mut middle.types.StType {
		let ty ?*mut middle.types.StType = self.current_self_ty;
		if ty != null {
			return ty;
		}
		front.log.report(
			self.diag,
			front.log.Level.Error,
			loc,
			"`Self` is only allowed within type definitions, trait definitions, and impl blocks",
			.InvalidSelf
		);
		self.tx.self_t
	}

	/// Executes `resolve_type`.
	pub fn resolve_type(
		self *mut SemaContext,
		tr front.aosoa.TypeRefId
	) *mut middle.types.StType {
		if tr.is_null() {
			return self.tx.unit_t;
		}
		let loc = self.aosoa.typeref_loc(tr);
		match self.aosoa.typeref_kind(tr) {
			.Inferred => return self.tx.inferred_t,
			.Opaque => return self.tx.opaque_t,
			.Never => return self.tx.never_t,
			.SelfType => return self.resolve_self_type(loc),
			.Pointer => {
				let base *mut middle.types.StType = self.resolve_type(self.aosoa.typeref_base(tr));
				let is_mut = self.aosoa.typeref_flag(tr, front.aosoa.typeref_flag.MUTABLE);
				let is_vol = self.aosoa.typeref_flag(tr, front.aosoa.typeref_flag.VOLATILE);
				let is_many = self.aosoa.typeref_flag(tr, front.aosoa.typeref_flag.MANY);
				let is_nullable bool = self.aosoa.typeref_flag(
					tr,
					front.aosoa.typeref_flag.NULLABLE
				);
				return self.tx.pointer_with(base, is_mut, is_vol, is_many, is_nullable);
			}
			.Slice => {
				let elem *mut middle.types.StType = self.resolve_type(self.aosoa.typeref_base(tr));
				if middle.types.underlying(elem).kind == middle.types.TypeKind.Opaque {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						loc,
						"incomplete `opaque` type cannot be used as a slice element type",
						front.log.DiagCode.TypeMismatch
					);
				}
				return self.tx.slice(
					elem,
					self.aosoa.typeref_flag(tr, front.aosoa.typeref_flag.MUTABLE),
					self.aosoa.typeref_flag(tr, front.aosoa.typeref_flag.VOLATILE)
				);
			}
			.Array => {
				let elem *mut middle.types.StType = self.resolve_type(self.aosoa.typeref_base(tr));
				if middle.types.underlying(elem).kind == middle.types.TypeKind.Opaque {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						loc,
						"incomplete `opaque` type cannot be used as an array element type",
						front.log.DiagCode.TypeMismatch
					);
				}
				let mut len = self.aosoa.typeref_array_len(tr);
				let mut len_param u32 = 0;
				let mut len_param_name []u8 = "";
				let len_expr = self.aosoa.typeref_array_len_expr(tr);
				if len_expr.is_valid() {
					let mut found_gconst = false;
					if self.aosoa.expr_kind(len_expr) == front.aosoa.ExprKind.Ident {
						let ep = self.aosoa.expr_path(len_expr);
						if ep.len == 1 {
							let ename []u8 = self.aosoa.str(.{ raw = self.aosoa.span_get(ep, 0) });
							for let mut si usize = self.generic_subst.len; si > 0; {
								si -= 1;
								if self.generic_subst.data[si].is_const
									&& std.str.eq(self.generic_subst.data[si].name, ename) {
									if self.generic_subst.data[si].gp_id != 0 {
										len_param = self.generic_subst.data[si].gp_id;
										len_param_name = ename;
									} else {
										len = self.generic_subst.data[si].const_val cast usize;
									}
									found_gconst = true;
									break;
								}
							}
						}
					}
					if !found_gconst {
						let mut cv = self.eval_const(len_expr);
						if cv.kind != .Int {
							let _ = self.check_expr(len_expr, self.tx.usize_t);
							cv = self.eval_const(len_expr);
						}
						let arr_err []u8 =
							"array length is not a valid non-negative compile-time constant";
						if cv.kind == .Int {
							if (cv.int_val cast i64) < 0 {
								front.log.report(
									self.diag,
									.Error,
									loc,
									arr_err,
									.InvalidConstant
								);
							} else {
								len = cv.int_val cast usize;
							}
						} else if self.in_generic_def && self.expr_depends_on_generic(len_expr) {
							len = 0;
						} else if !self.aosoa.typeref_flag(
							tr,
							front.aosoa.typeref_flag.ARRAY_LEN_INFERRED
						) && self.aosoa.expr_kind(len_expr) != .IntLit {
							front.log.report(
								self.diag,
								.Error,
								loc,
								arr_err,
								.InvalidConstant
							);
						}
					}
				}
				if len_param != 0 {
					return self.tx.const_param_array(elem, len_param, len_param_name);
				}
				return self.tx.array_of(elem, len);
			}
			.Tuple => {
				let mut elems front.aosoa.PtrList<middle.types.StType> =
					front.aosoa.PtrList<middle.types.StType>.empty();
				let telems = self.aosoa.typeref_tuple_elems(tr);
				for let mut i usize = 0; i < (telems.len cast usize); i += 1 {
					let etr front.aosoa.TypeRefId = .{ raw = self.aosoa.span_get(telems, i) };
					let ety *mut middle.types.StType = self.resolve_type(etr);
					if middle.types.underlying(ety).kind == middle.types.TypeKind.Opaque {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							self.aosoa.typeref_loc(etr),
							"incomplete `opaque` type cannot be used as a tuple element type",
							front.log.DiagCode.TypeMismatch
						);
					}
					let _ = elems.push(&self.aosoa.arena, ety);
				}
				let tt *mut middle.types.StType = self.tx.tuple_of(elems);
				elems.free_array();
				return tt;
			}
			.Function => {
				let mut params front.aosoa.PtrList<middle.types.StType> =
					front.aosoa.PtrList<middle.types.StType>.empty();
				let fparams = self.aosoa.typeref_fn_params(tr);
				for let mut i usize = 0; i < (fparams.len cast usize); i += 1 {
					let pty *mut middle.types.StType = self.resolve_type(
						.{ raw = self.aosoa.span_get(fparams, i) }
					);
					if middle.types.underlying(pty).kind == middle.types.TypeKind.Opaque {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							loc,
							"incomplete `opaque` type cannot be used directly as a parameter type",
							front.log.DiagCode.TypeMismatch
						);
					}
					let _ = params.push(&self.aosoa.arena, pty);
				}
				let ret *mut middle.types.StType = self.resolve_type(self.aosoa.typeref_fn_ret(tr));
				if middle.types.underlying(ret).kind == middle.types.TypeKind.Opaque {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						loc,
						"incomplete `opaque` type cannot be used directly as a return type",
						front.log.DiagCode.TypeMismatch
					);
				}
				let fn_attrs = self.aosoa.typeref_fn_attrs(tr);
				validate.attrs(self.diag, self.aosoa, fn_attrs, validate.AttrTarget.FunctionType);
				let fabi middle.types.AbiKind = attr.abi(
					self.diag,
					self.aosoa,
					fn_attrs,
					loc,
					true
				);
				let ft *mut middle.types.StType = self.tx.function_of(
					params,
					ret,
					self.aosoa.typeref_flag(tr, front.aosoa.typeref_flag.FN_VARIADIC),
					fabi
				);
				ft.is_pure = attr.pure(
					self.diag,
					self.aosoa,
					self.aosoa.typeref_fn_attrs(tr),
					loc,
					true
				);
				let ft_disc attr.DiscardAttrInfo = attr.discard(
					self.diag,
					self.aosoa,
					self.aosoa.typeref_fn_attrs(tr),
					true
				);
				ft.allows_discard = ft_disc.kind == attr.DiscardAttrKind.Allow;
				ft.no_discard = ft_disc.kind == attr.DiscardAttrKind.Require;
				ft.no_discard_msg = ft_disc.msg;
				params.free_array();
				return ft;
			}
			.TypeOf => {
				let te = self.aosoa.typeref_typeof_expr(tr);
				if te.is_valid() {
					return self.check_expr(te, null);
				}
				return self.tx.poison_t;
			}
			.SizedPrim => {
				let pk = self.aosoa.typeref_base(tr).raw;
				let we = self.aosoa.typeref_typeof_expr(tr);
				if we.is_valid() {
					let wty *mut middle.types.StType = self.check_expr(we, self.tx.usize_t);
					if middle.types.is_ty.poison(wty) {
						return self.tx.poison_t;
					}
					let cv = self.eval_const(we);
					if cv.kind == middle.sema.const_eval.ConstKind.Int {
						let w = cv.int_val;
						let valid_w bool = if pk == 2 {
							w == 16 || w == 32 || w == 64 || w == 128
						} else {
							w > 0 && w <= (0x7FFFFFFF cast u64)
						};
						if !valid_w {
							front.log.report(
								self.diag,
								front.log.Level.Error,
								loc,
								"invalid bit width in sized primitive type",
								front.log.DiagCode.TypeMismatch
							);
							return self.tx.poison_t;
						}
						if pk == 0 {
							return self.tx.uint(w cast i32);
						}
						if pk == 1 {
							return self.tx.sint(w cast i32);
						}
						return self.tx.float_ty(w cast i32);
					}
					if self.in_generic_def && self.expr_depends_on_generic(we) {
						if pk == 0 {
							return self.tx.uint(0);
						}
						if pk == 1 {
							return self.tx.sint(0);
						}
						return self.tx.float_ty(0);
					}
					front.log.report(
						self.diag,
						front.log.Level.Error,
						loc,
						"bit width in sized primitive type must be a compile-time constant",
						front.log.DiagCode.TypeMismatch
					);
				}
				return self.tx.poison_t;
			}
			.Named => {
				let path = self.aosoa.typeref_path(tr);
				let gargs = self.aosoa.typeref_generic_args(tr);
				if path.len <= 1 {
					let name []u8 = if path.len == 1 {
						self.aosoa.str(.{ raw = self.aosoa.span_get(path, 0) })
					} else {
						self.aosoa.typeref_name(tr)
					};
					let subst_ty ?*mut middle.types.StType =
						middle.sema.generics.lookup_generic_subst(&self.generic_subst, name);
					if subst_ty != null {
						return subst_ty;
					}
					let prim ?*mut middle.types.StType = middle.types.prim_from_name(
						&self.tx,
						name
					);
					if prim != null {
						return prim;
					}
					let cmp ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
					if cmp != null {
						let msym ?*mut middle.symbol.Symbol = self.lookup_in_mod_or_parents(
							cmp,
							name
						);
						if msym != null {
							msym.used = true;
							if gargs.len > 0 {
								return self.instantiate_generic_type(msym, gargs, loc);
							}
							let ty ?*mut middle.types.StType = msym.ty;
							if ty != null {
								return ty;
							}
						}
					}
					let sym ?*mut middle.symbol.Symbol = self.scopes.lookup(name);
					if sym != null {
						sym.used = true;
						if gargs.len > 0 {
							return self.instantiate_generic_type(sym, gargs, loc);
						}
						let ty ?*mut middle.types.StType = sym.ty;
						if ty != null {
							return ty;
						}
					}
					for let mut mi usize = 0; mi < self.mod_names.len; mi += 1 {
						if std.str.eq(self.mod_names.data[mi], name) {
							let mut mmb [160]u8;
							let mut mmp usize = 0;
							put.buf.str(&mmb[0], &mmp, 160, "`");
							put.buf.str(&mmb[0], &mmp, 160, name);
							put.buf.str(&mmb[0], &mmp, 160, "` is a module, not a type");
							front.log.report(
				self.diag,
								front.log.Level.Error,
								loc,
								mmb[0..mmp],
								front.log.DiagCode.UndefinedType
							);
							return self.tx.poison_t;
						}
					}
					let mut mb [160]u8;
					let mut mp usize = 0;
					let p1 []u8 = "unknown type `";
					std.mem.copy((&mb[mp]) cast [*]mut u8, p1.ptr, p1.len);
					mp += p1.len;
					let nlen usize = if name.len < 120 { name.len } else { 120 };
					if nlen > 0 {
						std.mem.copy((&mb[mp]) cast [*]mut u8, name.ptr, nlen);
						mp += nlen;
					}
					mb[mp] = '`' cast u8;
					mp += 1;
					front.log.report(
				self.diag,
						front.log.Level.Error,
						loc,
						mb[0..mp],
						front.log.DiagCode.UndefinedType
					);
					return self.tx.poison_t;
				}
				let qsym ?*mut middle.symbol.Symbol = self.lookup_qualified_span(path, path.len);
				if qsym != null {
					if gargs.len > 0 {
						return self.instantiate_generic_type(qsym, gargs, loc);
					}
					let ty ?*mut middle.types.StType = qsym.ty;
					if ty != null {
						return ty;
					}
				}
				let last []u8 = self.aosoa.str(
					.{ raw = self.aosoa.span_get(path, (path.len - 1) cast usize) }
				);
				let sym ?*middle.symbol.Symbol = self.scopes.lookup(last);
				if sym != null {
					if gargs.len > 0 {
						return self.instantiate_generic_type(sym, gargs, loc);
					}
					let ty ?*mut middle.types.StType = sym.ty;
					if ty != null {
						return ty;
					}
				}
				let mut mb2 [160]u8;
				let mut mp2 usize = 0;
				let p1b []u8 = "unknown type `";
				std.mem.copy((&mb2[mp2]) cast [*]mut u8, p1b.ptr, p1b.len);
				mp2 += p1b.len;
				let nlen2 usize = if last.len < 120 { last.len } else { 120 };
				if nlen2 > 0 {
					std.mem.copy((&mb2[mp2]) cast [*]mut u8, last.ptr, nlen2);
					mp2 += nlen2;
				}
				mb2[mp2] = '`' cast u8;
				mp2 += 1;
				front.log.report(
				self.diag,
					front.log.Level.Error,
					loc,
					mb2[0..mp2],
					front.log.DiagCode.UndefinedType
				);
				return self.tx.poison_t;
			}
		}
		self.tx.poison_t
	}

	/// Unifies any `_` (`Inferred`) placeholders in `pat` against `actual`.
	pub fn unify_inferred(
		self *mut SemaContext,
		pat *mut middle.types.StType,
		actual *mut middle.types.StType
	) *mut middle.types.StType {
		if !middle.types.contains_inferred(pat) {
			return pat;
		}
		if middle.types.is_ty.poison(actual) {
			return pat;
		}
		let pu *mut middle.types.StType = middle.types.underlying(pat);
		let au *mut middle.types.StType = middle.types.underlying(actual);
		if pu.kind == middle.types.TypeKind.Inferred {
			if au.kind == middle.types.TypeKind.Inferred
				|| au.kind == middle.types.TypeKind.IntLit
				|| au.kind == middle.types.TypeKind.FloatLit {
				return pat;
			}
			return actual;
		}
		if pu.kind == middle.types.TypeKind.Pointer && au.kind == middle.types.TypeKind.Pointer
			&& pu.is_many == au.is_many {
			let b *mut middle.types.StType = self.unify_inferred(pu.base_type(), au.base_type());
			return self.tx.pointer_with(
				b,
				pu.is_mutable,
				pu.is_volatile,
				pu.is_many,
				pu.is_nullable
			);
		}
		if pu.kind == middle.types.TypeKind.Slice && au.kind == middle.types.TypeKind.Slice {
			let b *mut middle.types.StType = self.unify_inferred(pu.base_type(), au.base_type());
			return self.tx.slice(b, pu.is_mutable, pu.is_volatile);
		}
		if pu.kind == middle.types.TypeKind.Array && au.kind == middle.types.TypeKind.Array
			&& pu.array_len == au.array_len {
			let b *mut middle.types.StType = self.unify_inferred(pu.base_type(), au.base_type());
			return self.tx.array_of(b, pu.array_len);
		}
		if (pu.kind == middle.types.TypeKind.Struct || pu.kind == middle.types.TypeKind.Union
			|| pu.kind == middle.types.TypeKind.Enum) && pu.kind == au.kind
			&& pu.generic_args.len > 0 && pu.generic_args.len == au.generic_args.len
			&& std.str.eq(pu.name, au.name) && !middle.types.contains_inferred(au) {
			let mut all_match = true;
			for let mut i usize = 0; i < pu.generic_args.len; i += 1 {
				let u *mut middle.types.StType = self.unify_inferred(
					pu.generic_args.data[i],
					au.generic_args.data[i]
				);
				if middle.types.contains_inferred(u)
					|| !middle.types.eq(u, au.generic_args.data[i]) {
					all_match = false;
					break;
				}
			}
			if all_match {
				return actual;
			}
		}
		pat
	}
}
