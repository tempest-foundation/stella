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

fn report_trait_result(
	self *SemaContext,
	req front.aosoa.FnDeclId,
	found front.aosoa.FnDeclId,
	required usize,
	provided usize,
	eret *mut middle.types.StType,
	gret *mut middle.types.StType
) {
	let a *front.aosoa.AoSoAContext = self.aosoa;
	let f_loc = a.fn_loc(found);
	if required != provided {
		let mut message [96]u8;
		let mut size usize = 0;
		put.buf.str(&message[0], &size, 96, "trait method expects ");
		put.buf.u64(&message[0], &size, 96, required cast u64);
		put.buf.str(&message[0], &size, 96, " parameters but implementation declares ");
		put.buf.u64(&message[0], &size, 96, provided cast u64);
		front.log.report.note(
			self.diag,
			.Error,
			f_loc,
			message[0..size],
			.TraitSignatureMismatch,
			"trait method declared here",
			a.fn_loc(req)
		);
	}
	if !middle.types.eq(eret, gret) {
		let expected_ret = a.fn_ret(req);
		let actual_ret = a.fn_ret(found);
		let label front.log.SourceLoc = if expected_ret.is_valid() {
			a.typeref_loc(expected_ret)
		} else {
			a.fn_loc(req)
		};
		let here front.log.SourceLoc = if actual_ret.is_valid() {
			a.typeref_loc(actual_ret)
		} else {
			f_loc
		};
		let message []u8 = type_mismatch_message(
			self,
			"trait method return type mismatch",
			eret,
			gret
		);
		front.log.report.note(
			self.diag,
			.Error,
			here,
			message,
			.TraitSignatureMismatch,
			"trait return type required here",
			label
		);
	}
}

impl SemaContext {
	/// Executes `register_top_decl_in_mod`.
	pub fn register_top_decl_in_mod(
		self *mut SemaContext,
		td front.aosoa.TopDeclId,
		mod_path ?*front.aosoa.ValList<[]u8>,
		is_imported bool
	) {
		if td.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let p = a.top_payload(td);
		let mut added_sym ?*mut middle.symbol.Symbol = null;
		match a.top_kind(td) {
			.Struct => {
				let st front.aosoa.StructDeclId = .{ raw = p };
				let sname []u8 = a.struct_name(st);
				let sloc = a.struct_loc(st);
				let spub = a.struct_flag(st, front.aosoa.decl_flag.agg.PUB);
				let ty *mut middle.types.StType = self.tx.struct_of(sname, spub);
				if mod_path != null && mod_path.len > 0 {
					ty.mangled_name = middle.symbol.mangle.symbol_name(
						a, mod_path, sname, front.aosoa.EMPTY_SPAN
					);
				}
				ty.is_foreign = self.in_imported_mod;
				if !self.in_imported_mod {
					validate.attrs(self.diag, a, a.struct_attrs(st), validate.AttrTarget.Struct);
				}
				ty.explicit_align = attr.align(a, a.struct_attrs(st));
				let st_disc attr.DiscardAttrInfo = attr.discard(
					self.diag,
					a,
					a.struct_attrs(st),
					!self.in_imported_mod
				);
				if st_disc.kind == attr.DiscardAttrKind.Require {
					ty.no_discard = true;
					ty.no_discard_msg = st_disc.msg;
				}
				ty.is_opaque = a.struct_flag(st, front.aosoa.decl_flag.agg.OPAQUE);
				let mut sym middle.symbol.Symbol = middle.symbol.Symbol.new(
					middle.symbol.SymKind.Struct,
					sname,
					sloc
				);
				sym.ty = ty;
				sym.st = st;
				sym.is_pub = spub;
				sym.is_imported = is_imported;
				if is_imported {
					if sym.is_pub && (mod_path == null || mod_path.len == 0)
						&& self.scopes.lookup_current(sym.simple) == null {
						added_sym = self.scopes.define(sym);
					} else {
						let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(
							&self.aosoa.arena,
							@of.size(middle.symbol.Symbol)
						);
						if raw != null {
							let ptr *mut middle.symbol.Symbol = raw cast *mut middle.symbol.Symbol;
							*ptr = sym;
							added_sym = ptr;
						}
					}
				} else if self.scopes.define_or_replace_imported(sym) == null {
					report.duplicate(self, &sym, "duplicate struct declaration");
				}
			}
			.Union => {
				let un front.aosoa.UnionDeclId = .{ raw = p };
				let uname []u8 = a.union_name(un);
				let uloc = a.union_loc(un);
				let upub = a.union_flag(un, front.aosoa.decl_flag.agg.PUB);
				let ty *mut middle.types.StType = self.tx.union_of(uname, upub);
				if mod_path != null && mod_path.len > 0 {
					ty.mangled_name = middle.symbol.mangle.symbol_name(
						a, mod_path, uname, front.aosoa.EMPTY_SPAN
					);
				}
				ty.is_foreign = self.in_imported_mod;
				if !self.in_imported_mod {
					validate.attrs(self.diag, a, a.union_attrs(un), validate.AttrTarget.Union);
				}
				ty.explicit_align = attr.align(a, a.union_attrs(un));
				let un_disc attr.DiscardAttrInfo = attr.discard(
					self.diag,
					a,
					a.union_attrs(un),
					!self.in_imported_mod
				);
				if un_disc.kind == attr.DiscardAttrKind.Require {
					ty.no_discard = true;
					ty.no_discard_msg = un_disc.msg;
				}
				let mut sym middle.symbol.Symbol = middle.symbol.Symbol.new(
					middle.symbol.SymKind.Union,
					uname,
					uloc
				);
				sym.ty = ty;
				sym.un = un;
				sym.is_pub = upub;
				sym.is_imported = is_imported;
				if is_imported {
					if sym.is_pub && (mod_path == null || mod_path.len == 0)
						&& self.scopes.lookup_current(sym.simple) == null {
						added_sym = self.scopes.define(sym);
					} else {
						let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(
							&self.aosoa.arena,
							@of.size(middle.symbol.Symbol)
						);
						if raw != null {
							let ptr *mut middle.symbol.Symbol = raw cast *mut middle.symbol.Symbol;
							*ptr = sym;
							added_sym = ptr;
						}
					}
				} else if self.scopes.define_or_replace_imported(sym) == null {
					report.duplicate(self, &sym, "duplicate union declaration");
				}
			}
			.Enum => {
				let en front.aosoa.EnumDeclId = .{ raw = p };
				let ename []u8 = a.enum_name(en);
				let eloc = a.enum_loc(en);
				let epub = a.enum_is_pub(en);
				let btr = a.enum_backing(en);
				let backing *mut middle.types.StType = if btr.is_valid() {
					self.resolve_type(btr)
				} else {
					self.tx.uint(32)
				};
				let ty *mut middle.types.StType = self.tx.enum_of(ename, backing, epub);
				if mod_path != null && mod_path.len > 0 {
					ty.mangled_name = middle.symbol.mangle.symbol_name(
						a, mod_path, ename, front.aosoa.EMPTY_SPAN
					);
				}
				if !is_imported {
					validate.attrs(self.diag, a, a.enum_attrs(en), validate.AttrTarget.Enum);
				}
				ty.explicit_align = attr.align(a, a.enum_attrs(en));
				let en_disc attr.DiscardAttrInfo = attr.discard(
					self.diag,
					a,
					a.enum_attrs(en),
					!is_imported
				);
				if en_disc.kind == attr.DiscardAttrKind.Require {
					ty.no_discard = true;
					ty.no_discard_msg = en_disc.msg;
				}
				if a.enum_generic_params(en).len > 0 {
					let mems = a.enum_members(en);
					for let mut i usize = 0; i < (mems.len cast usize); i += 1 {
						let m front.aosoa.EnumMemberId = .{ raw = a.span_get(mems, i) };
						let _ = ty.field_names.push(&self.aosoa.arena, a.enum_member_name(m));
						let _ = ty.enum_values.push(&self.aosoa.arena, i cast u64);
					}
				}
				let mut sym middle.symbol.Symbol = middle.symbol.Symbol.new(
					middle.symbol.SymKind.Enum,
					ename,
					eloc
				);
				sym.ty = ty;
				sym.en = en;
				sym.is_pub = epub;
				sym.is_imported = is_imported;
				if is_imported {
					if sym.is_pub && (mod_path == null || mod_path.len == 0)
						&& self.scopes.lookup_current(sym.simple) == null {
						added_sym = self.scopes.define(sym);
					} else {
						let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(
							&self.aosoa.arena,
							@of.size(middle.symbol.Symbol)
						);
						if raw != null {
							let ptr *mut middle.symbol.Symbol = raw cast *mut middle.symbol.Symbol;
							*ptr = sym;
							added_sym = ptr;
						}
					}
				} else if self.scopes.define_or_replace_imported(sym) == null {
					report.duplicate(self, &sym, "duplicate enum declaration");
				}
			}
			.TypeBinding => {
				let tb front.aosoa.TypeBindingDeclId = .{ raw = p };
				let tname []u8 = a.tb_name(tb);
				let tloc = a.tb_loc(tb);
				let tpub = a.tb_is_pub(tb);
				let ty *mut middle.types.StType = self.tx.type_binding_of(
					tname,
					self.tx.poison_t,
					tpub
				);
				if !is_imported {
					validate.attrs(self.diag, a, a.tb_attrs(tb), validate.AttrTarget.TypeBinding);
				}
				let tb_disc attr.DiscardAttrInfo = attr.discard(
					self.diag,
					a,
					a.tb_attrs(tb),
					!is_imported
				);
				if tb_disc.kind == attr.DiscardAttrKind.Require {
					ty.no_discard = true;
					ty.no_discard_msg = tb_disc.msg;
				}
				let mut sym middle.symbol.Symbol = middle.symbol.Symbol.new(
					middle.symbol.SymKind.TypeBinding,
					tname,
					tloc
				);
				sym.ty = ty;
				sym.tb = tb;
				sym.is_pub = tpub;
				if is_imported {
					if sym.is_pub && (mod_path == null || mod_path.len == 0)
						&& self.scopes.lookup_current(sym.simple) == null {
						added_sym = self.scopes.define(sym);
					} else {
						let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(
							&self.aosoa.arena,
							@of.size(middle.symbol.Symbol)
						);
						if raw != null {
							let ptr *mut middle.symbol.Symbol = raw cast *mut middle.symbol.Symbol;
							*ptr = sym;
							added_sym = ptr;
						}
					}
				} else if self.scopes.define_or_replace_imported(sym) == null {
					report.duplicate(self, &sym, "duplicate type binding");
				}
			}
			.Fn => {
				let fn_d front.aosoa.FnDeclId = .{ raw = p };
				let fname []u8 = a.fn_name(fn_d);
				let floc = a.fn_loc(fn_d);
				let fattrs = a.fn_attrs(fn_d);
				let is_var = a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.VARIADIC);
				let is_mac = a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.MACRO);
				let is_ext = a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXTERN);
				let is_pub = a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.PUB);
				let fn_abi middle.types.AbiKind = attr.abi(
					self.diag,
					a,
					fattrs,
					floc,
					!is_imported
				);
				let fn_disc attr.DiscardAttrInfo = attr.discard(
					self.diag,
					a,
					fattrs,
					!is_imported
				);
				if !is_imported {
					let fn_target = if is_mac {
						validate.AttrTarget.Macro
					} else if is_ext {
						validate.AttrTarget.ExternFunction
					} else {
						validate.AttrTarget.Function
					};
					validate.attrs(self.diag, a, fattrs, fn_target);
					let fparams = a.fn_params(fn_d);
					for let mut pi usize = 0; pi < (fparams.len cast usize); pi += 1 {
						let pid front.aosoa.ParamId = .{ raw = a.span_get(fparams, pi) };
						validate.attrs(
							self.diag,
							a,
							a.param_attrs(pid),
							validate.AttrTarget.Param
						);
					}
					validate.fn_attr.sanitize(self.diag, a, fattrs);
					let _ = validate.fn_attr.naked(self.diag, a, fn_d, true);
				}
				if is_var && !is_mac && fn_abi != middle.types.AbiKind.C {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						floc,
						"variadic functions (...) are only supported with $fn.abi(c)",
						front.log.DiagCode.InvalidAttribute
					);
				}
				let gparams = a.fn_generic_params(fn_d);
				if a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXPORT)
					&& (is_mac || gparams.len > 0) {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						floc,
						"`export` is not supported on generic functions or macros",
						front.log.DiagCode.InvalidAttribute
					);
				}
				let params = a.fn_params(fn_d);
				let mut fty ?*mut middle.types.StType = null;
				if gparams.len == 0 {
					let mut ptypes front.aosoa.PtrList<middle.types.StType> =
						front.aosoa.PtrList<middle.types.StType>.empty();
					for let mut i usize = 0; i < (params.len cast usize); i += 1 {
						let pid front.aosoa.ParamId = .{ raw = a.span_get(params, i) };
						let pt *mut middle.types.StType = self.resolve_type(a.param_ty(pid));
						let pu *mut middle.types.StType = middle.types.underlying(pt);
						if pu.is_opaque || pu.kind == middle.types.TypeKind.Opaque {
							front.log.report(
						self.diag,
								front.log.Level.Error,
								a.param_loc(pid),
								"parameter must have a complete, non-opaque storage type",
								front.log.DiagCode.TypeMismatch
							);
						}
						let _ = ptypes.push(&self.aosoa.arena, pt);
					}
					let ret_tr = a.fn_ret(fn_d);
					let rty *mut middle.types.StType = if ret_tr.is_valid() {
						self.resolve_type(ret_tr)
					} else {
						self.tx.unit_t
					};
					if middle.types.underlying(rty).kind == middle.types.TypeKind.Opaque {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							if ret_tr.is_valid() { a.typeref_loc(ret_tr) } else { floc },
							"return type cannot be incomplete `opaque`",
							front.log.DiagCode.TypeMismatch
						);
					}
					let fn_type *mut middle.types.StType = self.tx.function_of(
						ptypes,
						rty,
						is_var,
						fn_abi
					);
					fn_type.is_pure = attr.pure(self.diag, a, fattrs, floc, !is_imported);
					fn_type.allows_discard = fn_disc.kind == attr.DiscardAttrKind.Allow;
					fn_type.no_discard = fn_disc.kind == attr.DiscardAttrKind.Require;
					fn_type.no_discard_msg = fn_disc.msg;
					fty = fn_type;
					ptypes.free_array();
				}
				for let mut gi usize = 0; gi < (gparams.len cast usize); gi += 1 {
					let gp front.aosoa.GenericParamId = .{ raw = a.span_get(gparams, gi) };
					let tbs = a.gparam_trait_bounds(gp);
					for let mut bi usize = 0; bi < (tbs.len cast usize); bi += 1 {
						let btr front.aosoa.TypeRefId = .{ raw = a.span_get(tbs, bi) };
						if btr.is_valid() {
							let bp = a.typeref_path(btr);
							if bp.len >= 2 {
								let bp0 []u8 = a.str(.{ raw = a.span_get(bp, 0) });
								for let mut si usize = 0; si < self.imported_syms.len; si += 1 {
									if self.imported_syms.data[si].mod_path.len > 0
										&& std.str.eq(
											self.imported_syms.data[si].mod_path.data[0],
											bp0
										) {
										self.imported_syms.data[si].sym.used = true;
									}
								}
							}
						}
					}
				}
				let mut sym middle.symbol.Symbol = middle.symbol.Symbol.new(
					middle.symbol.SymKind.Fn,
					fname,
					floc
				);
				let mangled []u8 = if is_ext {
					middle.symbol.mangle.extern_name(a, fname, fattrs)
				} else {
					middle.symbol.mangle.fn_with_sig(a, mod_path, fname, fty, fattrs)
				};
				sym.mangled = mangled;
				sym.ty = fty;
				sym.fn_decl = fn_d;
				sym.is_pub = is_pub;
				sym.is_imported = is_imported;
				if is_imported {
					if sym.is_pub && (mod_path == null || mod_path.len == 0)
						&& self.scopes.lookup_current(sym.simple) == null {
						added_sym = self.scopes.define(sym);
					} else {
						let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(
							&self.aosoa.arena,
							@of.size(middle.symbol.Symbol)
						);
						if raw != null {
							let ptr *mut middle.symbol.Symbol = raw cast *mut middle.symbol.Symbol;
							*ptr = sym;
							added_sym = ptr;
						}
					}
				} else if self.scopes.define_or_replace_imported(sym) == null {
					let existing ?*middle.symbol.Symbol = self.scopes.lookup_current(fname);
					let mut diff_sig = false;
					if existing != null && existing.kind == middle.symbol.SymKind.Fn
						&& fty != null {
						let other_ty ?*mut middle.types.StType = existing.ty;
						if other_ty != null {
							let eu *mut middle.types.StType = middle.types.underlying(
								other_ty
							);
							let fu *mut middle.types.StType = middle.types.underlying(fty);
							if eu.kind == middle.types.TypeKind.Function
								&& fu.kind == middle.types.TypeKind.Function {
								if eu.fn_params.len != fu.fn_params.len {
									diff_sig = true;
								} else {
									for let mut pi usize = 0; pi < eu.fn_params.len; pi += 1 {
										if !middle.types.eq(
											eu.fn_params.data[pi],
											fu.fn_params.data[pi]
										) {
											diff_sig = true;
											break;
										}
									}
								}
							}
						}
					}
					if existing != null && existing.kind == middle.symbol.SymKind.Fn
						&& (diff_sig || gparams.len > 0
						|| (existing.fn_decl.is_valid()
						&& a.fn_generic_params(existing.fn_decl).len > 0)) {
						let mut dup_gen = false;
						if gparams.len > 0 && existing.fn_decl.is_valid()
							&& a.fn_generic_params(existing.fn_decl).len == gparams.len
							&& a.fn_params(existing.fn_decl).len == params.len {
							let egps = a.fn_generic_params(existing.fn_decl);
							dup_gen = true;
							for let mut gi usize = 0; gi < (gparams.len cast usize); gi += 1 {
								let g1 front.aosoa.GenericParamId = .{ raw = a.span_get(
									gparams,
									gi
								) };
								let g2 front.aosoa.GenericParamId = .{ raw = a.span_get(egps, gi) };
								if a.gparam_kind(g1) != a.gparam_kind(g2) {
									dup_gen = false;
									break;
								}
								let ts1 = a.gparam_type_set(g1);
								let ts2 = a.gparam_type_set(g2);
								if ts1.len != ts2.len {
									dup_gen = false;
									break;
								}
								for let mut ti usize = 0; ti < (ts1.len cast usize); ti += 1 {
									let m1 front.aosoa.TypeSetMemberId = .{
										raw = a.span_get(ts1, ti)
									};
									let mut matched = false;
									for let mut tj usize = 0; tj < (ts2.len cast usize); tj += 1 {
										let m2 front.aosoa.TypeSetMemberId = .{
											raw = a.span_get(ts2, tj)
										};
										if a.tsm_kind(m1) == a.tsm_kind(m2)
											&& (a.tsm_kind(m1) != .Exact
											|| std.str.eq(a.tsm_name(m1), a.tsm_name(m2))) {
											matched = true;
											break;
										}
									}
									if !matched {
										dup_gen = false;
										break;
									}
								}
								if !dup_gen {
									break;
								}
								if a.gparam_trait_bounds(g1).len != a.gparam_trait_bounds(g2).len {
									dup_gen = false;
									break;
								}
							}
						}
						if dup_gen {
							front.log.report.note(
						self.diag,
								front.log.Level.Error,
								floc,
								"duplicate overload for generic function",
								front.log.DiagCode.DuplicateDeclaration,
								"previous declaration is here",
								existing.loc
							);
						} else {
							let _ = self.scopes.define_overload(sym);
						}
					} else {
						let mut mb [160]u8;
						let mut mp usize = 0;
						put.buf.str(&mb[0], &mp, 160, "redefinition of function `");
						put.buf.str(&mb[0], &mp, 160, fname);
						put.buf.str(&mb[0], &mp, 160, "` with identical parameter types");
						let mut nb [160]u8;
						let mut np usize = 0;
						put.buf.str(&nb[0], &np, 160, "previous definition of '");
						put.buf.str(&nb[0], &np, 160, fname);
						put.buf.str(&nb[0], &np, 160, "' was here");
						front.log.report.note(
							self.diag,
							front.log.Level.Error,
							floc,
							mb[0..mp],
							front.log.DiagCode.DuplicateDeclaration,
							nb[0..np],
							if existing != null {
								existing.loc
							} else {
								front.log.SourceLoc.empty()
							}
						);
					}
				}
			}
			.Var | .Const => {
				let gd front.aosoa.GlobalDeclId = .{ raw = p };
				let gname []u8 = a.global_name(gd);
				let gloc = a.global_loc(gd);
				let gty_tr = a.global_ty(gd);
				let ginit = a.global_init(gd);
				let gattrs = a.global_attrs(gd);
				if !is_imported {
					validate.attrs(self.diag, a, gattrs, validate.AttrTarget.Global);
				}
				let is_c = a.global_flag(gd, front.aosoa.decl_flag.global.CONST);
				let is_p = a.global_flag(gd, front.aosoa.decl_flag.global.PUB);
				let is_e = a.global_flag(gd, front.aosoa.decl_flag.global.EXTERN);
				let is_m = a.global_flag(gd, front.aosoa.decl_flag.global.MUTABLE);

				let mut gty *mut middle.types.StType = self.resolve_type(gty_tr);
				if gty_tr.is_valid() && a.typeref_kind(gty_tr) == front.aosoa.TypeRefKind.Array
					&& a.typeref_flag(gty_tr, front.aosoa.typeref_flag.ARRAY_LEN_INFERRED)
					&& ginit.is_valid() {
					let elem *mut middle.types.StType = self.resolve_type(a.typeref_base(gty_tr));
					let ik = a.expr_kind(ginit);
					if ik == front.aosoa.ExprKind.ArrayLit {
						gty = self.tx.array_of(elem, a.expr_args(ginit).len cast usize);
					} else if ik == front.aosoa.ExprKind.StringLit {
						let slen usize = a.expr_str_val(ginit).len
							+ (if a.expr_flag(
								ginit,
								front.aosoa.expr_flag.is_kind.CSTRING
							) {
								1
							} else {
								0
							});
						gty = self.tx.array_of(elem, slen);
					} else if ik == front.aosoa.ExprKind.SrcEmbed
						|| ik == front.aosoa.ExprKind.Stringify {
						let _ = self.check_expr(ginit, null);
						gty = self.tx.array_of(elem, a.expr_str_val(ginit).len);
					}
				}
				let mut sym middle.symbol.Symbol = middle.symbol.Symbol.new(
					if is_c { middle.symbol.SymKind.Const } else { middle.symbol.SymKind.Var },
					gname,
					gloc
				);
				sym.mangled = if is_e {
					middle.symbol.mangle.extern_name(a, gname, gattrs)
				} else {
					middle.symbol.mangle.symbol_name(a, mod_path, gname, gattrs)
				};
				if !is_p && !is_e {
					sym.mangled = middle.symbol.mangle.private_global(
						&self.aosoa.arena,
						sym.mangled,
						gloc.file
					);
				}
				sym.ty = gty;
				sym.glob = gd;
				sym.is_pub = is_p;
				sym.is_imported = is_imported;
				sym.is_mutable = is_m;
				if is_c && ginit.is_valid() {
					if a.expr_kind(ginit) == front.aosoa.ExprKind.Stringify
						&& a.expr_str_val(ginit).len == 0 {
						let _ = self.check_expr(ginit, gty);
					}
					let cv = self.eval_const(ginit, gty);
					if cv.kind != middle.sema.const_eval.ConstKind.Invalid {
						sym.has_const_value = true;
						sym.const_value_is_float = cv.kind
							== middle.sema.const_eval.ConstKind.Float;
						sym.const_value_is_str = cv.kind
							== middle.sema.const_eval.ConstKind.Str;
						sym.const_int_val = cv.int_val;
						sym.const_flt_val = cv.flt_val;
						sym.const_bool_val = cv.bool_val;
						sym.comptime_str_val = cv.str_val;
					}
				}
				if is_imported {
					if sym.is_pub && (mod_path == null || mod_path.len == 0)
						&& self.scopes.lookup_current(sym.simple) == null {
						added_sym = self.scopes.define(sym);
					} else {
						let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(
							&self.aosoa.arena,
							@of.size(middle.symbol.Symbol)
						);
						if raw != null {
							let ptr *mut middle.symbol.Symbol = raw cast *mut middle.symbol.Symbol;
							*ptr = sym;
							added_sym = ptr;
						}
					}
				} else if self.scopes.define_or_replace_imported(sym) == null {
					report.duplicate(self, &sym, "duplicate global declaration");
				}
			}
			.Trait => {
				let tr front.aosoa.TraitDeclId = .{ raw = p };
				if tr.is_valid() {
					if !is_imported {
						validate.attrs(
							self.diag,
							a,
							a.trait_attrs(tr),
							validate.AttrTarget.Trait
						);
						let tmethods = a.trait_methods(tr);
						for let mut i usize = 0; i < (tmethods.len cast usize); i += 1 {
							let md front.aosoa.FnDeclId = .{ raw = a.span_get(tmethods, i) };
							let mattrs = a.fn_attrs(md);
							validate.attrs(self.diag, a, mattrs, validate.AttrTarget.Method);
							let _ = attr.abi(self.diag, a, mattrs, a.fn_loc(md), true);
							let _ = attr.pure(self.diag, a, mattrs, a.fn_loc(md), true);
							let _ = attr.discard(self.diag, a, mattrs, true);
							validate.fn_attr.sanitize(self.diag, a, mattrs);
							let _ = validate.fn_attr.naked(self.diag, a, md, true);
							let mparams = a.fn_params(md);
							for let mut pi usize = 0; pi < (mparams.len cast usize); pi += 1 {
								let pid front.aosoa.ParamId = .{ raw = a.span_get(mparams, pi) };
								validate.attrs(
									self.diag,
									a,
									a.param_attrs(pid),
									validate.AttrTarget.Param
								);
							}
						}
					}
					if is_imported {
						let _ = self.foreign_traits.push(&self.aosoa.arena, a.trait_name(tr));
					}
					let _ = self.traits.push(&self.aosoa.arena, tr);
					let t_mp TraitModEntry = .{
						mod_path = if mod_path != null {
							*mod_path
						} else {
							front.aosoa.ValList<[]u8>.empty()
						}
					};
					let _ = self.trait_mod_paths.push(&self.aosoa.arena, t_mp);
				}
			}
			.Impl => {
				let imp front.aosoa.ImplDeclId = .{ raw = p };
				if imp.is_valid() {
					if !is_imported {
						validate.attrs(
							self.diag,
							a,
							a.impl_attrs(imp),
							validate.AttrTarget.Impl
						);
						let imethods_chk = a.impl_methods(imp);
						for let mut i usize = 0; i < (imethods_chk.len cast usize); i += 1 {
							let md front.aosoa.FnDeclId = .{ raw = a.span_get(imethods_chk, i) };
							let mattrs = a.fn_attrs(md);
							validate.attrs(self.diag, a, mattrs, validate.AttrTarget.Method);
							let _ = attr.abi(self.diag, a, mattrs, a.fn_loc(md), true);
							let _ = attr.pure(self.diag, a, mattrs, a.fn_loc(md), true);
							validate.fn_attr.sanitize(self.diag, a, mattrs);
							let mparams = a.fn_params(md);
							for let mut pi usize = 0; pi < (mparams.len cast usize); pi += 1 {
								let pid front.aosoa.ParamId = .{ raw = a.span_get(mparams, pi) };
								validate.attrs(
									self.diag,
									a,
									a.param_attrs(pid),
									validate.AttrTarget.Param
								);
							}
						}
						let iconsts_chk = a.impl_consts(imp);
						for let mut i usize = 0; i < (iconsts_chk.len cast usize); i += 1 {
							let gd front.aosoa.GlobalDeclId = .{ raw = a.span_get(iconsts_chk, i) };
							validate.attrs(
								self.diag,
								a,
								a.global_attrs(gd),
								validate.AttrTarget.Global
							);
						}
					}
					let igps = a.impl_generic_params(imp);
					let itt = a.impl_target_type(imp);
					let mut is_gen_imp = igps.len > 0;
					if !is_gen_imp && itt.is_valid() && a.typeref_generic_args(itt).len > 0 {
						let it_ga = a.typeref_generic_args(itt);
						for let mut ga usize = 0; ga < (it_ga.len cast usize); ga += 1 {
							let gaid front.aosoa.GenericArgId = .{ raw = a.span_get(it_ga, ga) };
							let arg_tr = a.garg_ty(gaid);
							if arg_tr.is_valid()
								&& a.typeref_kind(arg_tr) == front.aosoa.TypeRefKind.Named {
								let ap = a.typeref_path(arg_tr);
								if ap.len == 1 {
									let n0 []u8 = a.str(.{ raw = a.span_get(ap, 0) });
									if middle.types.prim_from_name(&self.tx, n0) == null
										&& self.scopes.lookup(n0) == null {
										is_gen_imp = true;
										break;
									}
								}
							}
						}
					}
					if is_gen_imp {
						let ge GenericImplEntry = .{
							imp = imp,
							mod_path = if mod_path != null {
								*mod_path
							} else {
								front.aosoa.ValList<[]u8>.empty()
							},
							is_imported = is_imported
						};
						if !a.impl_is_inherent(imp) && a.impl_trait_name(imp).len > 0 {
							let gtname []u8 = a.impl_trait_name(imp);
							let gtdecl = self.find_trait_decl(gtname);
							if gtdecl.is_valid() {
								let exp_tgp = a.trait_generic_params(gtdecl).len;
								let gt_tr = a.impl_trait_type(imp);
								let got_tga = if gt_tr.is_valid() {
									a.typeref_generic_args(gt_tr).len
								} else {
									0
								};
								if got_tga != exp_tgp {
									let mut mb [200]u8;
									let mut mp usize = 0;
									put.buf.str(&mb[0], &mp, 200, "trait `");
									put.buf.str(&mb[0], &mp, 200, gtname);
									put.buf.str(&mb[0], &mp, 200, "` expects ");
									put.buf.u64(&mb[0], &mp, 200, exp_tgp cast u64);
									put.buf.str(&mb[0], &mp, 200, " generic argument(s), got ");
									put.buf.u64(&mb[0], &mp, 200, got_tga cast u64);
									front.log.report(
										self.diag,
										front.log.Level.Error,
										a.impl_loc(imp),
										mb[0..mp],
										.InvalidCall
									);
								}
							}
							let mut has_ov = false;
							for let mut gi usize = 0; gi < self.generic_impls.len; gi += 1 {
								if self.generic_impls_overlap(&self.generic_impls.data[gi], &ge) {
									has_ov = true;
									break;
								}
							}
							if !has_ov {
								for let mut ti usize = 0; ti < self.trait_impls.len; ti += 1 {
									let te = self.trait_impls.data[ti];
									if std.str.eq(te.trait_name, gtname)
										&& self.generic_impl_overlaps_concrete(
											&ge,
											te.target_ty,
											&te.trait_args
										) {
										has_ov = true;
										break;
									}
								}
							}
							if has_ov {
								let mut mb [200]u8;
								let mut mp usize = 0;
								put.buf.str(
									&mb[0],
									&mp,
									200,
									"overlapping implementation of trait `"
								);
								put.buf.str(&mb[0], &mp, 200, gtname);
								put.buf.str(&mb[0], &mp, 200, "`");
								front.log.report(
									self.diag,
									front.log.Level.Error,
									a.impl_loc(imp),
									mb[0..mp],
									.DuplicateImpl
								);
							}
						}
						let _ = self.generic_impls.push(&self.aosoa.arena, ge);
					} else if itt.is_valid() {
						let target_ty *mut middle.types.StType = self.resolve_type(itt);
						let iloc = a.impl_loc(imp);
						let is_inh = a.impl_is_inherent(imp);
						let tname []u8 = a.impl_trait_name(imp);
						if !middle.types.is_ty.poison(target_ty) {
							let tu_chk *mut middle.types.StType = middle.types.underlying(
								target_ty
							);
							if !self.in_imported_mod && tu_chk.is_foreign {
								let mut tb [64]u8;
								let tstr []u8 = middle.types.format(target_ty, &tb[0], 64);
								if is_inh {
									let mut mb [200]u8;
									let mut mp usize = 0;
									put.buf.str(
										&mb[0],
										&mp,
										200,
										"cannot define inherent implementation for foreign type `"
									);
									put.buf.str(&mb[0], &mp, 200, tstr);
									put.buf.str(&mb[0], &mp, 200, "`");
									front.log.report(
										self.diag,
										front.log.Level.Error,
										iloc,
										mb[0..mp],
										.OrphanRule
									);
								} else if tname.len > 0 {
									let mut is_ft = false;
									let fti_len = self.foreign_traits.len;
									for let mut fti usize = 0; fti < fti_len; fti += 1 {
										if std.str.eq(self.foreign_traits.data[fti], tname) {
											is_ft = true;
											break;
										}
									}
									if is_ft {
										let mut mb [200]u8;
										let mut mp usize = 0;
										put.buf.str(
											&mb[0],
											&mp,
											200,
											"cannot implement foreign trait `"
										);
										put.buf.str(&mb[0], &mp, 200, tname);
										put.buf.str(&mb[0], &mp, 200, "` for foreign type `");
										put.buf.str(&mb[0], &mp, 200, tstr);
										put.buf.str(&mb[0], &mp, 200, "`");
										front.log.report(
											self.diag,
											front.log.Level.Error,
											iloc,
											mb[0..mp],
											.OrphanRule
										);
									}
								}
							}
							let imethods = a.impl_methods(imp);
							let is_generic_impl_blk bool = a.impl_generic_params(imp).len > 0
								|| target_ty.generic_args.len > 0;
							for let mut emi usize = 0; emi < (imethods.len cast usize); emi += 1 {
								let emd front.aosoa.FnDeclId = .{ raw = a.span_get(imethods, emi) };
								if emd.is_valid()
									&& a.fn_flag(emd, front.aosoa.decl_flag.fn_decl.EXPORT)
									&& (is_generic_impl_blk || a.fn_generic_params(emd).len > 0) {
									front.log.report(
										self.diag,
										front.log.Level.Error,
										a.fn_loc(emd),
										"`export` is not supported on generic impl methods",
										front.log.DiagCode.InvalidAttribute
									);
								}
							}
							let mut imp_trait_args =
								front.aosoa.PtrList<middle.types.StType>.empty();
							let mut imp_trait_gps = front.aosoa.EMPTY_SPAN;
							let prev_tr_subst = self.generic_subst.len;
							if !is_inh && tname.len > 0 {
								let tu *mut middle.types.StType = middle.types.underlying(
									target_ty
								);
								let tdecl = self.find_trait_decl(tname);
								imp_trait_args = self.resolve_typeref_gargs(
									a.impl_trait_type(imp)
								);
								if tdecl.is_valid() {
									imp_trait_gps = a.trait_generic_params(tdecl);
									if imp_trait_args.len != (imp_trait_gps.len cast usize) {
										let mut mb [200]u8;
										let mut mp usize = 0;
										put.buf.str(&mb[0], &mp, 200, "trait `");
										put.buf.str(&mb[0], &mp, 200, tname);
										put.buf.str(&mb[0], &mp, 200, "` expects ");
										put.buf.u64(
											&mb[0],
											&mp,
											200,
											imp_trait_gps.len cast u64
										);
										put.buf.str(
											&mb[0],
											&mp,
											200,
											" generic argument(s), got "
										);
										put.buf.u64(
											&mb[0],
											&mp,
											200,
											imp_trait_args.len cast u64
										);
										front.log.report(
											self.diag,
											front.log.Level.Error,
											iloc,
											mb[0..mp],
											.InvalidCall
										);
									} else {
										for let mut k usize = 0; k < imp_trait_args.len; k += 1 {
											let tgp front.aosoa.GenericParamId = .{
												raw = a.span_get(imp_trait_gps, k)
											};
											let _ = middle.sema.generics.type_set_constraint.check(
												self.diag,
												a,
												tgp,
												imp_trait_args.data[k],
												iloc
											);
											self.check_trait_bounds(
												tgp,
												imp_trait_args.data[k],
												front.log.SourceSpan.from_loc(iloc)
											);
										}
									}
									self.push_trait_subst(tdecl, &imp_trait_args);
								}
								let mut dup_found = false;
								for let mut ti usize = 0; ti < self.trait_impls.len; ti += 1 {
									if std.str.eq(self.trait_impls.data[ti].trait_name, tname)
										&& middle.types.eq(
											self.trait_impls.data[ti].target_ty,
											tu
										)
										&& SemaContext.type_lists_eq(
											&self.trait_impls.data[ti].trait_args,
											&imp_trait_args
										) {
										dup_found = true;
										break;
									}
								}
								if !dup_found {
									for let mut gi usize = 0; gi < self.generic_impls.len;
										gi += 1 {
										let ge = self.generic_impls.data[gi];
										if !a.impl_is_inherent(ge.imp)
											&& std.str.eq(a.impl_trait_name(ge.imp), tname)
											&& self.generic_impl_overlaps_concrete(
												&ge,
												tu,
												&imp_trait_args
											) {
											dup_found = true;
											break;
										}
									}
								}
								if dup_found {
									let mut tb [64]u8;
									let tstr []u8 = middle.types.format(
										target_ty,
										&tb[0],
										64
									);
									let mut mb [200]u8;
									let mut mp usize = 0;
									put.buf.str(
										&mb[0],
										&mp,
										200,
										"overlapping implementation of trait `"
									);
									put.buf.str(&mb[0], &mp, 200, tname);
									put.buf.str(&mb[0], &mp, 200, "` for type `");
									put.buf.str(&mb[0], &mp, 200, tstr);
									put.buf.str(&mb[0], &mp, 200, "`");
									front.log.report(
										self.diag,
										front.log.Level.Error,
										iloc,
										mb[0..mp],
										.DuplicateImpl
									);
								}
								if tdecl.is_valid() {
									let prev_self_t ?*mut middle.types.StType =
										self.current_self_ty;
									self.current_self_ty = target_ty;
									let tmethods = a.trait_methods(tdecl);
									let tm_len = (tmethods.len cast usize);
									for let mut tm usize = 0; tm < tm_len; tm += 1 {
										let req front.aosoa.FnDeclId = .{ raw = a.span_get(
											tmethods,
											tm
										) };
										let rname []u8 = a.fn_name(req);
										let req_is_macro = a.fn_flag(
											req,
											front.aosoa.decl_flag.fn_decl.MACRO
										);
										let mut found front.aosoa.FnDeclId =
											front.aosoa.null_id.decl.FN;
										let im_len = (imethods.len cast usize);
										for let mut im usize = 0; im < im_len; im += 1 {
											let cand front.aosoa.FnDeclId = .{ raw = a.span_get(
												imethods,
												im
											) };
											if std.str.eq(a.fn_name(cand), rname)
												&& a.fn_flag(
													cand,
													front.aosoa.decl_flag.fn_decl.MACRO
												) == req_is_macro {
												found = cand;
												break;
											}
										}
										if req_is_macro {
											if found.is_valid() {
												let mut mb [200]u8;
												let mut mp usize = 0;
												put.buf.str(
													&mb[0],
													&mp,
													200,
													"cannot override trait macro `"
												);
												put.buf.str(&mb[0], &mp, 200, rname);
												put.buf.str(&mb[0], &mp, 200, "` of trait `");
												put.buf.str(&mb[0], &mp, 200, tname);
												put.buf.str(&mb[0], &mp, 200, "`");
												front.log.report.note(
													self.diag,
													front.log.Level.Error,
													a.fn_loc(found),
													mb[0..mp],
													.TraitUnknownMethod,
													"trait macro declared here",
													a.fn_loc(req)
												);
											}
											continue;
										}
										if found.is_null() {
											if a.fn_body(req).is_null() {
												let mut mb [200]u8;
												let mut mp usize = 0;
												put.buf.str(
													&mb[0],
													&mp,
													200,
													"missing implementation for trait method `"
												);
												put.buf.str(&mb[0], &mp, 200, rname);
												put.buf.str(&mb[0], &mp, 200, "` of trait `");
												put.buf.str(&mb[0], &mp, 200, tname);
												put.buf.str(&mb[0], &mp, 200, "`");
												front.log.report.note(
												self.diag,
													front.log.Level.Error,
													iloc,
													mb[0..mp],
													.TraitMissingMethod,
													"required method declared here",
													a.fn_loc(req)
												);
											}
										} else {
											let prev_gsubst = self.generic_subst.len;
											let rgps = a.fn_generic_params(req);
											let fgps = a.fn_generic_params(found);
											for let mut gi usize = 0; gi < (rgps.len cast usize);
												gi += 1 {
												let rgp front.aosoa.GenericParamId = .{
													raw = a.span_get(rgps, gi)
												};
												let gty = self.tx.type_param(
													a.gparam_name(rgp),
													rgp.raw
												);
												let _ = self.generic_subst.push(
													&self.aosoa.arena,
													.{
														name = a.gparam_name(rgp),
														is_const = a.gparam_kind(rgp) == .Const,
														ty = gty,
														const_val = 0,
														gp_id = rgp.raw
													}
												);
												if gi < (fgps.len cast usize) {
													let fgp front.aosoa.GenericParamId = .{
														raw = a.span_get(fgps, gi)
													};
													if !std.str.eq(
														a.gparam_name(fgp),
														a.gparam_name(rgp)
													) {
														let _ = self.generic_subst.push(
															&self.aosoa.arena,
															.{
																name = a.gparam_name(fgp),
																is_const = a.gparam_kind(fgp)
																	== .Const,
																ty = gty,
																const_val = 0,
																gp_id = rgp.raw
															}
														);
													}
												}
											}
											let rprms = a.fn_params(req);
											let fprms = a.fn_params(found);
											let pcnt usize =
												if (rprms.len cast usize) < (fprms.len cast usize) {
												(rprms.len cast usize)
											} else {
												(fprms.len cast usize)
											};
											let f_name []u8 = a.fn_name(found);
											for let mut pi usize = 0; pi < pcnt; pi += 1 {
												let rp front.aosoa.ParamId = .{ raw = a.span_get(
													rprms,
													pi
												) };
												let fp front.aosoa.ParamId = .{ raw = a.span_get(
													fprms,
													pi
												) };
												if a.param_default(fp).is_valid() {
													front.log.report.note(
													self.diag,
														front.log.Level.Error,
														a.param_loc(fp),
														"trait implementation method cannot declare default parameter values",
														.TraitSignatureMismatch,
														"trait method declared here",
														a.param_loc(rp)
													);
												} else if a.param_default(rp).is_valid() {
													a.set_param_default(fp, a.param_default(rp));
												}
												let ety *mut middle.types.StType =
													self.resolve_type(a.param_ty(rp));
												let gty *mut middle.types.StType =
													self.resolve_type(a.param_ty(fp));
												if !middle.types.eq(ety, gty) {
													let mut eb [64]u8;
													let mut gb [64]u8;
													let estr []u8 = middle.types.format(
														ety,
														&eb[0],
														64
													);
													let gstr []u8 = middle.types.format(
														gty,
														&gb[0],
														64
													);
													let mut mb [220]u8;
													let mut mp usize = 0;
													put.buf.str(&mb[0], &mp, 220, "parameter ");
													put.buf.u64(
														&mb[0],
														&mp,
														220,
														(pi + 1) cast u64
													);
													put.buf.str(&mb[0], &mp, 220, " of method `");
													put.buf.str(&mb[0], &mp, 220, f_name);
													put.buf.str(
														&mb[0],
														&mp,
														220,
														"` has mismatched type: expected `"
													);
													put.buf.str(&mb[0], &mp, 220, estr);
													put.buf.str(&mb[0], &mp, 220, "`, got `");
													put.buf.str(&mb[0], &mp, 220, gstr);
													put.buf.str(&mb[0], &mp, 220, "`");
													front.log.report.note(
												self.diag,
														front.log.Level.Error,
														a.typeref_loc(a.param_ty(fp)),
														mb[0..mp],
														.TraitSignatureMismatch,
														"trait parameter type required here",
														a.typeref_loc(a.param_ty(rp))
													);
												}
											}
											let eret *mut middle.types.StType =
												self.resolve_type(a.fn_ret(req));
											let gret *mut middle.types.StType =
												self.resolve_type(a.fn_ret(found));
											report_trait_result(
												self,
												req,
												found,
												rprms.len cast usize,
												fprms.len cast usize,
												eret,
												gret
											);
											self.generic_subst.len = prev_gsubst;
										}
									}
									let im_len = (imethods.len cast usize);
									for let mut im usize = 0; im < im_len; im += 1 {
										let imd front.aosoa.FnDeclId = .{ raw = a.span_get(
											imethods,
											im
										) };
										let imd_name []u8 = a.fn_name(imd);
										let imd_is_macro = a.fn_flag(
											imd,
											front.aosoa.decl_flag.fn_decl.MACRO
										);
										let mut in_tr = false;
										let tm_len = (tmethods.len cast usize);
										for let mut tm usize = 0; tm < tm_len; tm += 1 {
											let tmd front.aosoa.FnDeclId = .{ raw = a.span_get(
												tmethods,
												tm
											) };
											if std.str.eq(a.fn_name(tmd), imd_name)
												&& a.fn_flag(
													tmd,
													front.aosoa.decl_flag.fn_decl.MACRO
												) == imd_is_macro {
												in_tr = true;
												break;
											}
										}
										if !in_tr {
											let mut mb [200]u8;
											let mut mp usize = 0;
											put.buf.str(&mb[0], &mp, 200, "method `");
											put.buf.str(&mb[0], &mp, 200, imd_name);
											put.buf.str(
												&mb[0],
												&mp,
												200,
												"` is not declared in trait `"
											);
											put.buf.str(&mb[0], &mp, 200, tname);
											put.buf.str(&mb[0], &mp, 200, "`");
											front.log.report(
												self.diag,
												front.log.Level.Error,
												a.fn_loc(imd),
												mb[0..mp],
												.TraitUnknownMethod
											);
										}
									}
									self.current_self_ty = prev_self_t;
								}
								let te TraitImplEntry = .{
									trait_name = tname,
									target_ty = tu,
									trait_args = imp_trait_args
								};
								let _ = self.trait_impls.push(&self.aosoa.arena, te);
							}
							for let mut i usize = 0; i < (imethods.len cast usize); i += 1 {
								let md front.aosoa.FnDeclId = .{ raw = a.span_get(imethods, i) };
								let _ = attr.discard(self.diag, a, a.fn_attrs(md), !is_imported);
								let _ = validate.fn_attr.naked(self.diag, a, md, !is_imported);
								if a.fn_generic_params(md).len > 0 {
									let gme GenericMethodEntry = .{
										target_ty = target_ty,
										fn_decl = md,
										mod_path = if mod_path != null {
											*mod_path
										} else {
											front.aosoa.ValList<[]u8>.empty()
										},
										is_imported = is_imported,
										is_pub = a.fn_flag(md, front.aosoa.decl_flag.fn_decl.PUB)
											|| (!is_inh && tname.len > 0),
										is_inherent = is_inh,
										trait_name = if is_inh { "" } else { tname },
										trait_args = imp_trait_args
									};
									let _ = self.generic_methods.push(&self.aosoa.arena, gme);
									continue;
								}
								let msym ?*mut middle.symbol.Symbol = self.register_impl_method(
									target_ty,
									md,
									mod_path,
									is_inh,
									if is_inh { "" } else { tname }
								);
								if msym != null && !is_inh && tname.len > 0 {
									self.impl_methods.data[self.impl_methods.len - 1].trait_args =
										imp_trait_args;
									self.impl_methods.data[self.impl_methods.len - 1].trait_gparams
										= imp_trait_gps;
									let mut mpath front.aosoa.ValList<[]u8> =
										front.aosoa.ValList<[]u8>.empty();
									if mod_path != null {
										for let mut k usize = 0; k < mod_path.len; k += 1 {
											let _ = mpath.push(&self.aosoa.arena, mod_path.data[k]);
										}
									}
									let _ = mpath.push(&self.aosoa.arena, tname);
									for let mut k usize = 0; k < imp_trait_args.len; k += 1 {
										let _ = mpath.push(
											&self.aosoa.arena,
											middle.types.format.in_arena(
												imp_trait_args.data[k],
												&self.aosoa.arena
											)
										);
									}
									let _ = mpath.push(&self.aosoa.arena, target_ty.name);
									msym.mangled = middle.symbol.mangle.fn_with_sig(
										a,
										&mpath,
										a.fn_name(md),
										msym.ty,
										a.fn_attrs(md)
									);
									mpath.free_array();
								}
							}
							if !is_inh && tname.len > 0 {
								for let mut ti usize = 0; ti < self.traits.len; ti += 1 {
									let tdecl = self.traits.data[ti];
									if std.str.eq(a.trait_name(tdecl), tname) {
										let tmethods = a.trait_methods(tdecl);
										let tm_len = (tmethods.len cast usize);
										for let mut tm usize = 0; tm < tm_len; tm += 1 {
											let req front.aosoa.FnDeclId = .{ raw = a.span_get(
												tmethods,
												tm
											) };
											if a.fn_body(req).is_null() {
												continue;
											}
											let rname []u8 = a.fn_name(req);
											let req_is_macro = a.fn_flag(
												req,
												front.aosoa.decl_flag.fn_decl.MACRO
											);
											let mut found = false;
											let im_len = (imethods.len cast usize);
											for let mut im usize = 0; im < im_len; im += 1 {
												let cand front.aosoa.FnDeclId = .{ raw = a.span_get(
													imethods,
													im
												) };
												if std.str.eq(a.fn_name(cand), rname)
													&& a.fn_flag(
														cand,
														front.aosoa.decl_flag.fn_decl.MACRO
													) == req_is_macro {
													found = true;
													break;
												}
											}
											if !found {
												if a.fn_generic_params(req).len > 0 {
													let gme GenericMethodEntry = .{
														target_ty = target_ty,
														fn_decl = req,
														mod_path = if mod_path != null {
															*mod_path
														} else {
															front.aosoa.ValList<[]u8>.empty()
														},
														is_imported = is_imported,
														is_pub = true,
														is_inherent = false,
														trait_name = tname,
														trait_args = imp_trait_args
													};
													let _ = self.generic_methods.push(
														&self.aosoa.arena,
														gme
													);
													continue;
												}
												let msym ?*mut middle.symbol.Symbol =
													self.register_impl_method(
														target_ty,
														req,
														mod_path,
														false,
														tname
													);
												if msym != null {
													msym.is_pub = true;
													self.impl_methods.data[
														self.impl_methods.len - 1
													].trait_args = imp_trait_args;
													self.impl_methods.data[
														self.impl_methods.len - 1
													].trait_gparams = imp_trait_gps;
													let old_m []u8 = msym.mangled;
													let mut total usize = tname.len + 1 + old_m.len;
													for let mut k usize = 0;
														k < imp_trait_args.len; k += 1 {
														let fmt []u8 = middle.types.format.in_arena(
															imp_trait_args.data[k],
															&self.aosoa.arena
														);
														total += fmt.len + 1;
													}
													let mbuf ?[*]mut u8 =
														front.aosoa.arena_mem.try_alloc(
															&self.aosoa.arena,
															total
														) cast ?[*]mut u8;
													if mbuf != null {
														let mut pos usize = 0;
														std.mem.copy(mbuf, tname.ptr, tname.len);
														pos += tname.len;
														mbuf[pos] = '$' cast u8;
														pos += 1;
														for let mut k usize = 0;
															k < imp_trait_args.len; k += 1 {
															let fmt []u8 =
																middle.types.format.in_arena(
																	imp_trait_args.data[k],
																	&self.aosoa.arena
																);
															std.mem.copy(
																(&mbuf[pos]) cast [*]mut u8,
																fmt.ptr,
																fmt.len
															);
															pos += fmt.len;
															mbuf[pos] = '$' cast u8;
															pos += 1;
														}
														std.mem.copy(
															(&mbuf[pos]) cast [*]mut u8,
															old_m.ptr,
															old_m.len
														);
														msym.mangled = mbuf[0..total];
													}
												}
											}
										}
										break;
									}
								}
							}
							self.generic_subst.len = prev_tr_subst;
							let iconsts = a.impl_consts(imp);
							for let mut ci usize = 0; ci < (iconsts.len cast usize); ci += 1 {
								let gd front.aosoa.GlobalDeclId = .{ raw = a.span_get(
									iconsts,
									ci
								) };
								if gd.is_null() {
									continue;
								}
								let cty *mut middle.types.StType =
									self.resolve_type(a.global_ty(gd));
								let mut csym middle.symbol.Symbol = middle.symbol.Symbol.new(
									middle.symbol.SymKind.Const,
									a.global_name(gd),
									a.global_loc(gd)
								);
								csym.ty = cty;
								csym.glob = gd;
								csym.is_pub = a.global_flag(gd, front.aosoa.decl_flag.global.PUB);
								let ginit = a.global_init(gd);
								if ginit.is_valid() {
									let cv = self.eval_const(ginit, cty);
									if cv.kind != middle.sema.const_eval.ConstKind.Invalid {
										csym.has_const_value = true;
										csym.const_value_is_float = cv.kind
											== middle.sema.const_eval.ConstKind.Float;
										csym.const_value_is_str = cv.kind
											== middle.sema.const_eval.ConstKind.Str;
										csym.const_int_val = cv.int_val;
										csym.const_flt_val = cv.flt_val;
										csym.const_bool_val = cv.bool_val;
										csym.comptime_str_val = cv.str_val;
									} else if !is_imported
										&& a.impl_generic_params(imp).len == 0
										&& !middle.types.is_ty.poison(cty) {
										front.log.report(
											self.diag,
											front.log.Level.Error,
											a.expr_loc(ginit),
											"const initializer is not a compile-time constant",
											front.log.DiagCode.InvalidConstant
										);
									}
								}
								let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(
									&self.aosoa.arena,
									@of.size(middle.symbol.Symbol)
								);
								if raw != null {
									let ptr *mut middle.symbol.Symbol = raw
										cast *mut middle.symbol.Symbol;
									*ptr = csym;
									let ice ImplConstEntry = .{
										target_ty = middle.types.underlying(target_ty),
										name = a.global_name(gd),
										sym = ptr
									};
									let _ = self.impl_consts.push(&self.aosoa.arena, ice);
								}
							}
						}
					}
				}
			}
			.Import => {
				if !is_imported {
					let imp front.aosoa.ImportDeclId = .{ raw = p };
					validate.attrs(
						self.diag,
						a,
						a.import_attrs(imp),
						validate.AttrTarget.Import
					);
				}
			}
			_ => {}
		}
		if is_imported && added_sym != null && mod_path != null {
			added_sym.mod_path = *mod_path;
			let qs QualifiedSym = .{ mod_path = *mod_path, sym = added_sym };
			self.add_imported_sym(qs);
		}
	}

	/// Executes `register_top_decl` (register top decl).
	pub fn register_top_decl(self *mut SemaContext, td front.aosoa.TopDeclId) {
		self.register_top_decl_in_mod(td, null, false);
	}

	/// Resolves the target type of a `TypeBinding` declaration and checks for alias cycles.
	pub fn populate_type_binding(self *mut SemaContext, td front.aosoa.TopDeclId) {
		if td.is_null() {
			return;
		}
		let a *front.aosoa.AoSoAContext = self.aosoa;
		if a.top_kind(td) != front.aosoa.TopKind.TypeBinding {
			return;
		}
		let p = a.top_payload(td);
		if p == 0 {
			return;
		}
		let tb front.aosoa.TypeBindingDeclId = .{ raw = p };
		let tname []u8 = a.tb_name(tb);
		let mut sym ?*middle.symbol.Symbol =
			self.lookup_in_mod(self.current_mod_path, tname);
		if sym == null {
			sym = self.scopes.lookup(tname);
		}
		if sym == null {
			return;
		}
		let ty ?*mut middle.types.StType = sym.ty;
		if ty == null {
			return;
		}
		let target *mut middle.types.StType = self.resolve_type(a.tb_target(tb));
		let mut cur *mut middle.types.StType = target;
		let mut guard i32 = 0;
		for cur.kind == middle.types.TypeKind.TypeBinding && guard < 64 {
			if cur == ty {
				front.log.report(
					self.diag,
					front.log.Level.Error,
					a.tb_loc(tb),
					"cyclic type binding",
					front.log.DiagCode.TypeBindingCycle
				);
				ty.base = self.tx.poison_t;
				return;
			}
			cur = cur.base_type();
			guard += 1;
		}
		ty.base = target;
	}

	/// Executes `populate_type_fields` (populate type fields).
	pub fn populate_type_fields(self *mut SemaContext, td front.aosoa.TopDeclId) {
		if td.is_null() {
			return;
		}
		let a *front.aosoa.AoSoAContext = self.aosoa;
		let tk = a.top_kind(td);
		let p = a.top_payload(td);
		if p == 0 {
			return;
		}
		if tk == front.aosoa.TopKind.Struct {
			let st front.aosoa.StructDeclId = .{ raw = p };
			if a.struct_generic_params(st).len == 0 {
				let sname []u8 = a.struct_name(st);
				let mut sym ?*middle.symbol.Symbol =
					self.lookup_in_mod(self.current_mod_path, sname);
				if sym == null {
					sym = self.scopes.lookup(sname);
				}
				if sym == null {
					return;
				}
				let ty ?*mut middle.types.StType = sym.ty;
				if ty != null {
					let prev_self ?*mut middle.types.StType = self.current_self_ty;
					self.current_self_ty = ty;
					let fcnt = a.struct_field_count(st);
					for let mut i usize = 0; i < (fcnt cast usize); i += 1 {
						let _ = ty.field_names.push(&self.aosoa.arena, a.struct_field_name(st, i));
						let _ = ty.fields.push(
							&self.aosoa.arena,
							self.resolve_type(a.struct_field_type(st, i))
						);
						let _ = ty.field_is_pub.push(
							&self.aosoa.arena,
							a.struct_field_is_pub(st, i)
						);
					}
					self.current_self_ty = prev_self;
					attr.apply_repr(self.diag, a, a.struct_attrs(st), ty);
				}
			}
		} else if tk == front.aosoa.TopKind.Union {
			let un front.aosoa.UnionDeclId = .{ raw = p };
			if a.union_generic_params(un).len == 0 {
				let uname []u8 = a.union_name(un);
				let mut sym ?*middle.symbol.Symbol =
					self.lookup_in_mod(self.current_mod_path, uname);
				if sym == null {
					sym = self.scopes.lookup(uname);
				}
				if sym == null {
					return;
				}
				let ty ?*mut middle.types.StType = sym.ty;
				if ty != null {
					let prev_self ?*mut middle.types.StType = self.current_self_ty;
					self.current_self_ty = ty;
					let fcnt = a.union_field_count(un);
					for let mut i usize = 0; i < (fcnt cast usize); i += 1 {
						let _ = ty.field_names.push(&self.aosoa.arena, a.union_field_name(un, i));
						let _ = ty.fields.push(
							&self.aosoa.arena,
							self.resolve_type(a.union_field_type(un, i))
						);
						let _ = ty.field_is_pub.push(
							&self.aosoa.arena,
							a.union_field_is_pub(un, i)
						);
					}
					self.current_self_ty = prev_self;
				}
			}
		} else if tk == front.aosoa.TopKind.Enum {
			let en front.aosoa.EnumDeclId = .{ raw = p };
			if a.enum_generic_params(en).len == 0 {
				let ename []u8 = a.enum_name(en);
				let mut sym ?*middle.symbol.Symbol =
					self.lookup_in_mod(self.current_mod_path, ename);
				if sym == null {
					sym = self.scopes.lookup(ename);
				}
				if sym == null {
					return;
				}
				let ty ?*mut middle.types.StType = sym.ty;
				if ty != null && ty.field_names.len == 0 {
					self.populate_enum_type(en, ty);
				}
			}
		}
	}
}
