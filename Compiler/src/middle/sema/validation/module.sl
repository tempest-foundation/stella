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

/// Executes `span_to_str_list`.
pub fn span_to_str_list(
	ctx *mut front.aosoa.AoSoAContext,
	sp front.aosoa.SpanU32
) front.aosoa.ValList<[]u8> {
	let mut out front.aosoa.ValList<[]u8> = front.aosoa.ValList<[]u8>.empty();
	for let mut i usize = 0; i < (sp.len cast usize); i += 1 {
		let _ = out.push(&ctx.arena, ctx.str(.{ raw = ctx.span_get(sp, i) }));
	}
	out
}

impl SemaContext {
	fn validate_bodyless_fn(
		self *mut SemaContext,
		fn_d front.aosoa.FnDeclId,
		in_generic_impl bool
	) {
		if fn_d.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		if a.fn_body(fn_d).is_valid() || a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXTERN)
			|| a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.MACRO) {
			return;
		}
		if in_generic_impl || a.fn_generic_params(fn_d).len > 0 {
			front.log.report(
				self.diag,
				front.log.Level.Error,
				a.fn_loc(fn_d),
				"generic functions must have a body",
				front.log.DiagCode.InvalidDeclaration
			);
		} else if !a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXPORT) {
			front.log.report(
				self.diag,
				front.log.Level.Error,
				a.fn_loc(fn_d),
				"only `extern` or `export` functions may omit a body",
				front.log.DiagCode.InvalidDeclaration
			);
		}
	}

	/// Executes `check_fn_body`.
	pub fn check_fn_body(self *mut SemaContext, fn_d front.aosoa.FnDeclId) {
		if fn_d.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let body = a.fn_body(fn_d);
		let prev_subst = self.generic_subst.len;
		let prev_in_gdef = self.in_generic_def;
		let fn_gps = a.fn_generic_params(fn_d);
		if fn_gps.len > 0 {
			self.push_abstract_generic_params(fn_gps);
			self.in_generic_def = true;
		}
		let prev_local_min = self.local_scope_min_depth;
		self.local_scope_min_depth = self.scopes.scopes.len;
		let _ = self.scopes.enter();
		if fn_gps.len > 0 {
			self.bind_const_parameters(prev_subst, a.fn_loc(fn_d));
		}
		let prev_ret *mut middle.types.StType = self.current_ret_ty;
		let prev_ret_loc = self.current_ret_loc;
		let prev_in_fn = self.in_fn_scope;
		let prev_in_pure = self.in_pure_fn;
		let prev_in_const = self.in_const_fn;
		let prev_in_yield = self.in_yield_scope;
		let prev_yield ?*mut middle.types.StType = self.current_yield_ty;
		let prev_yield_inf ?*mut middle.types.StType = self.yield_inferred_ty;
		let prev_mt = self.current_fn_must_tail;
		let prev_abi = self.current_fn_abi;
		let prev_fn_name = self.current_fn_name;
		let prev_deferred = self.saw_deferred_expansion;
		self.in_fn_scope = true;
		self.current_fn_name = a.fn_name(fn_d);
		self.saw_deferred_expansion = false;
		self.in_yield_scope = false;
		self.current_yield_ty = null;
		self.yield_inferred_ty = null;
		let ret_tr = a.fn_ret(fn_d);
		let fn_loc = a.fn_loc(fn_d);
		let fn_attrs = a.fn_attrs(fn_d);
		let is_cfn = a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.CONST);
		self.in_const_fn = is_cfn;
		self.in_pure_fn = is_cfn || attr.pure(self.diag, a, fn_attrs, fn_loc, false);
		self.current_ret_loc = if ret_tr.is_valid() { a.typeref_loc(ret_tr) } else { fn_loc };
		self.current_ret_ty = if ret_tr.is_valid() {
			self.resolve_type(ret_tr)
		} else {
			self.tx.unit_t
		};
		self.current_fn_abi = attr.abi(self.diag, a, fn_attrs, fn_loc, false);
		self.current_fn_must_tail = attr.has(a, fn_attrs, "fn.tail");
		let is_naked bool = attr.has(a, fn_attrs, "fn.naked");
		if is_naked && body.is_valid() && !self.in_imported_mod {
			validate.naked_fn_body(self.diag, a, body);
		}
		if self.current_fn_abi == middle.types.AbiKind.C {
			if is_ty.stella_repr_aggregate(self.current_ret_ty) {
				front.log.report(
					self.diag,
					front.log.Level.Error,
					fn_loc,
					"type is not FFI-safe in $fn.abi(c) function",
					front.log.DiagCode.InvalidAttribute
				);
			}
		}
		let params = a.fn_params(fn_d);
		for let mut i usize = 0; i < (params.len cast usize); i += 1 {
			let pid front.aosoa.ParamId = .{ raw = a.span_get(params, i) };
			let pname []u8 = a.param_name(pid);
			let ploc = a.param_loc(pid);
			let mut psym middle.symbol.Symbol = middle.symbol.Symbol.new(
				middle.symbol.SymKind.Param,
				pname,
				ploc
			);
			let param_ty *mut middle.types.StType = self.resolve_type(a.param_ty(pid));
			psym.ty = param_ty;
			if self.current_fn_abi == middle.types.AbiKind.C
				&& is_ty.stella_repr_aggregate(param_ty) {
				front.log.report(
					self.diag,
					front.log.Level.Error,
					ploc,
					"parameter type is not FFI-safe in $fn.abi(c) function",
					front.log.DiagCode.InvalidAttribute
				);
			}
			psym.is_mutable = a.param_flag(pid, front.aosoa.attr_flag.param.MUTABLE);
			let def_e = a.param_default(pid);
			if def_e.is_valid() {
				let def_ty *mut middle.types.StType = self.check_expr(def_e, param_ty);
				if !middle.types.is_ty.poison(param_ty)
					&& !middle.types.is_ty.poison(def_ty)
					&& !middle.types.is_ty.assignable(param_ty, def_ty) {
					report.mismatch.ty(
						self,
						a.expr_span(def_e),
						"default parameter value",
						param_ty,
						def_ty,
						"parameter declared here",
						ploc
					);
				}
			}
			if !std.str.eq(pname, "_") {
				let _ = self.scopes.define(psym);
			}
		}
		if body.is_null()
			|| a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXTERN)
			|| a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.MACRO) {
			self.scopes.leave();
			self.local_scope_min_depth = prev_local_min;
			self.current_ret_ty = prev_ret;
			self.current_ret_loc = prev_ret_loc;
			self.in_fn_scope = prev_in_fn;
			self.in_pure_fn = prev_in_pure;
			self.in_const_fn = prev_in_const;
			self.in_yield_scope = prev_in_yield;
			self.current_yield_ty = prev_yield;
			self.yield_inferred_ty = prev_yield_inf;
			self.current_fn_must_tail = prev_mt;
			self.current_fn_abi = prev_abi;
			self.current_fn_name = prev_fn_name;
			self.generic_subst.len = prev_subst;
			self.in_generic_def = prev_in_gdef;
			if body.is_null() {
				self.validate_bodyless_fn(fn_d, false);
			}
			return;
		}
		let saved_lits = self.inferred_lit_syms.len;
		let saved_lit_exprs = self.inferred_lit_exprs.len;
		let saved_lit_edges = self.inferred_lit_edges.len;
		let saved_deferred = self.deferred_macro_calls.len;
		let body_ty *mut middle.types.StType = self.check_block_value(
			body,
			self.current_ret_ty
		);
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
		for let mut li usize = saved_lits; li < self.inferred_lit_syms.len; li += 1 {
			let lsym *mut middle.symbol.Symbol = self.inferred_lit_syms.data[li];
			let ty ?*mut middle.types.StType = lsym.ty;
			if ty != null && (ty.kind == middle.types.TypeKind.IntLit
				|| ty.kind == middle.types.TypeKind.FloatLit) {
				front.log.report(
					self.diag,
					front.log.Level.Error,
					lsym.loc,
					"cannot infer type for local variable; add an explicit type annotation",
					front.log.DiagCode.TypeMismatch
				);
			}
		}
		self.inferred_lit_syms.len = saved_lits;
		self.inferred_lit_exprs.len = saved_lit_exprs;
		self.inferred_lit_edges.len = saved_lit_edges;
		for let mut i usize = 0; i < (params.len cast usize)
			&& !self.in_imported_mod
			&& !is_naked
			&& !self.saw_deferred_expansion; i += 1 {
			let pid front.aosoa.ParamId = .{ raw = a.span_get(params, i) };
			let pname []u8 = a.param_name(pid);
			if pname.len > 0 && pname[0] != ('_' cast u8) {
				let ps ?*middle.symbol.Symbol = self.scopes.lookup_current(pname);
				if ps != null {
					if !ps.used {
						let mut mb [160]u8;
						let mut mp usize = 0;
						put.buf.str(&mb[0], &mp, 160, "unused parameter `");
						put.buf.str(&mb[0], &mp, 160, pname);
						put.buf.str(&mb[0], &mp, 160, "`");
						front.log.report(
							self.diag,
							front.log.Level.Warning,
							a.param_loc(pid),
							mb[0..mp],
							front.log.DiagCode.WarningGeneral
						);
					}
				}
			}
		}
		if !is_naked
			&& !middle.types.is_ty.unit(self.current_ret_ty)
			&& !middle.types.is_ty.poison(self.current_ret_ty) {
			if !middle.sema.control_flow.stmt.returns(a, body) {
				let notes [1]front.log.RelatedNote = [
					front.log.RelatedNote.at("return type declared here", self.current_ret_loc)
				];
				let mut diag front.log.Diagnostic = front.log.Diagnostic.make(
					.Error,
					.InvalidControlFlow,
					"function can reach the end without returning a value",
					front.log.SourceSpan.from_loc(fn_loc)
				);
				diag.related = notes[0..1];
				diag.help = "return a value on every path that can reach the end of the function";
				front.log.emit(self.diag, diag);
			} else if body_ty.kind != middle.types.TypeKind.Never
				&& !middle.types.is_ty.poison(body_ty)
				&& !middle.types.is_ty.assignable(self.current_ret_ty, body_ty) {
				let tail = a.stmt_tail_expr(body);
				let span front.log.SourceSpan = if tail.is_valid() {
					a.expr_span(tail)
				} else {
					front.log.SourceSpan.from_loc(a.stmt_loc(body))
				};
				report.mismatch.ty(
					self,
					span,
					"function body type does not match return type",
					self.current_ret_ty,
					body_ty,
					"return type declared here",
					self.current_ret_loc
				);
			}
		}
		self.current_ret_ty = prev_ret;
		self.current_ret_loc = prev_ret_loc;
		self.in_fn_scope = prev_in_fn;
		self.in_pure_fn = prev_in_pure;
		self.in_const_fn = prev_in_const;
		self.in_yield_scope = prev_in_yield;
		self.current_yield_ty = prev_yield;
		self.yield_inferred_ty = prev_yield_inf;
		self.current_fn_must_tail = prev_mt;
		self.current_fn_abi = prev_abi;
		self.current_fn_name = prev_fn_name;
		self.saw_deferred_expansion = prev_deferred;
		self.scopes.leave();
		self.local_scope_min_depth = prev_local_min;
		self.generic_subst.len = prev_subst;
		self.in_generic_def = prev_in_gdef;
	}

	fn check_generic_impl_methods(self *mut SemaContext, im front.aosoa.ImplDeclId) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let igps = a.impl_generic_params(im);
		let tt = a.impl_target_type(im);
		let prev_subst = self.generic_subst.len;
		let prev_in_gdef = self.in_generic_def;
		let prev_self ?*mut middle.types.StType = self.current_self_ty;
		if igps.len > 0 {
			self.push_abstract_generic_params(igps);
		} else if tt.is_valid() && a.typeref_generic_args(tt).len > 0 {
			let it_gargs = a.typeref_generic_args(tt);
			for let mut k usize = 0; k < (it_gargs.len cast usize); k += 1 {
				let ga front.aosoa.GenericArgId = .{ raw = a.span_get(it_gargs, k) };
				let atr = a.garg_ty(ga);
				let mut aname []u8 = "";
				if atr.is_valid() {
					let ap = a.typeref_path(atr);
					if ap.len > 0 {
						aname = a.str(.{ raw = a.span_get(ap, 0) });
					}
				}
				let gp front.aosoa.GenericParamId = a.alloc_generic_param(
					front.aosoa.GenericParamKind.Type,
					aname,
					a.impl_loc(im)
				);
				let tp *mut middle.types.StType = self.tx.type_param(aname, gp.raw);
				let ge middle.sema.generics.GenericSubstEntry = .{
					name = aname,
					is_const = false,
					ty = tp,
					const_val = 0,
					gp_id = gp.raw
				};
				let _ = self.generic_subst.push(&self.aosoa.arena, ge);
			}
		}
		self.in_generic_def = true;
		if tt.is_valid() {
			self.current_self_ty = self.resolve_type(tt);
		}
		let methods = a.impl_methods(im);
		for let mut j usize = 0; j < (methods.len cast usize); j += 1 {
			let md front.aosoa.FnDeclId = .{ raw = a.span_get(methods, j) };
			if a.fn_body(md).is_valid() {
				self.check_fn_body(md);
			} else {
				self.validate_bodyless_fn(md, true);
			}
		}
		self.current_self_ty = prev_self;
		self.in_generic_def = prev_in_gdef;
		self.generic_subst.len = prev_subst;
	}

	/// Executes `make_child_mod_path` (make child mod path).
	pub fn make_child_mod_path(
		arena *mut front.aosoa.NodeArena,
		mod_path ?*front.aosoa.ValList<[]u8>,
		name []u8
	) front.aosoa.ValList<[]u8> {
		let mut child front.aosoa.ValList<[]u8> = front.aosoa.ValList<[]u8>.empty();
		if mod_path != null {
			for let mut i usize = 0; i < mod_path.len; i += 1 {
				let _ = child.push(arena, mod_path.data[i]);
			}
		}
		let _ = child.push(arena, name);
		child
	}

	/// Executes `register_types_in_list` (register types in list).
	pub fn register_types_in_list(
		self *mut SemaContext,
		decls front.aosoa.SpanU32,
		mod_path ?*front.aosoa.ValList<[]u8>
	) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		self.current_mod_path = mod_path;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			let tp = a.top_payload(td);
			if tk == front.aosoa.TopKind.Mod && tp != 0 {
				let md front.aosoa.ModDeclId = .{ raw = tp };
				if !self.in_imported_mod {
					validate.attrs(
						self.diag,
						a,
						a.mod_attrs(md),
						validate.AttrTarget.Module
					);
				}
				let mut child front.aosoa.ValList<[]u8> = SemaContext.make_child_mod_path(
					&a.arena,
					mod_path,
					a.mod_name(md)
				);
				self.register_types_in_list(a.mod_body(md), &child);
			} else if (tk == front.aosoa.TopKind.Struct
				|| tk == front.aosoa.TopKind.Union
				|| tk == front.aosoa.TopKind.Enum
				|| tk == front.aosoa.TopKind.TypeBinding) && tp != 0 {
				self.register_top_decl_in_mod(td, mod_path, true);
			}
		}
		self.current_mod_path = prev_mod;
	}

	/// Registers `Trait` declarations across `decls` and nested submodules.
	pub fn register_traits_in_list(
		self *mut SemaContext,
		decls front.aosoa.SpanU32,
		mod_path ?*front.aosoa.ValList<[]u8>
	) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		self.current_mod_path = mod_path;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			let tp = a.top_payload(td);
			if tk == front.aosoa.TopKind.Mod && tp != 0 {
				let md front.aosoa.ModDeclId = .{ raw = tp };
				let mut child front.aosoa.ValList<[]u8> = SemaContext.make_child_mod_path(
					&a.arena,
					mod_path,
					a.mod_name(md)
				);
				self.register_traits_in_list(a.mod_body(md), &child);
			} else if tp != 0 && tk == front.aosoa.TopKind.Trait
				&& (!self.in_imported_mod || a.trait_is_pub(.{ raw = tp })) {
				self.register_top_decl_in_mod(td, mod_path, true);
			}
		}
		self.current_mod_path = prev_mod;
	}

	/// Registers `Impl` declarations across `decls` and nested submodules.
	pub fn register_impls_in_list(
		self *mut SemaContext,
		decls front.aosoa.SpanU32,
		mod_path ?*front.aosoa.ValList<[]u8>
	) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		self.current_mod_path = mod_path;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			let tp = a.top_payload(td);
			if tk == front.aosoa.TopKind.Mod && tp != 0 {
				let md front.aosoa.ModDeclId = .{ raw = tp };
				let mut child front.aosoa.ValList<[]u8> = SemaContext.make_child_mod_path(
					&a.arena,
					mod_path,
					a.mod_name(md)
				);
				self.register_impls_in_list(a.mod_body(md), &child);
			} else if tp != 0 && tk == front.aosoa.TopKind.Impl {
				self.register_top_decl_in_mod(td, mod_path, true);
			}
		}
		self.current_mod_path = prev_mod;
	}

	/// Executes `register_decls_in_list` (register decls in list).
	pub fn register_decls_in_list(
		self *mut SemaContext,
		decls front.aosoa.SpanU32,
		mod_path ?*front.aosoa.ValList<[]u8>
	) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		self.current_mod_path = mod_path;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			let tp = a.top_payload(td);
			if tk == front.aosoa.TopKind.Mod && tp != 0 {
				let md front.aosoa.ModDeclId = .{ raw = tp };
				let mut child front.aosoa.ValList<[]u8> = SemaContext.make_child_mod_path(
					&a.arena,
					mod_path,
					a.mod_name(md)
				);
				self.register_decls_in_list(a.mod_body(md), &child);
			} else {
				let mut is_pub_decl = false;
				match tk {
					.Fn => is_pub_decl = tp != 0 && a.fn_flag(
						.{ raw = tp },
						front.aosoa.decl_flag.fn_decl.PUB
					),
					.Var | .Const => is_pub_decl = tp != 0
						&& a.global_flag(.{ raw = tp }, front.aosoa.decl_flag.global.PUB),
					_ => {}
				}
				if is_pub_decl {
					self.register_top_decl_in_mod(td, mod_path, true);
				}
			}
		}
		self.current_mod_path = prev_mod;
	}

	/// Resolves `TypeBinding` targets across `decls` and nested submodules.
	pub fn populate_type_bindings_in_list(
		self *mut SemaContext,
		decls front.aosoa.SpanU32,
		mod_path ?*front.aosoa.ValList<[]u8>
	) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		self.current_mod_path = mod_path;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			let tp = a.top_payload(td);
			if tk == front.aosoa.TopKind.Mod && tp != 0 {
				let md front.aosoa.ModDeclId = .{ raw = tp };
				let mut child front.aosoa.ValList<[]u8> = SemaContext.make_child_mod_path(
					&a.arena,
					mod_path,
					a.mod_name(md)
				);
				self.populate_type_bindings_in_list(a.mod_body(md), &child);
			} else if tk == front.aosoa.TopKind.TypeBinding && tp != 0 {
				self.populate_type_binding(td);
			}
		}
		self.current_mod_path = prev_mod;
	}

	/// Populates struct, union, and enum fields across `decls` and nested submodules.
	pub fn populate_type_fields_in_list(
		self *mut SemaContext,
		decls front.aosoa.SpanU32,
		mod_path ?*front.aosoa.ValList<[]u8>
	) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		self.current_mod_path = mod_path;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			let tp = a.top_payload(td);
			if tk == front.aosoa.TopKind.Mod && tp != 0 {
				let md front.aosoa.ModDeclId = .{ raw = tp };
				let mut child front.aosoa.ValList<[]u8> = SemaContext.make_child_mod_path(
					&a.arena,
					mod_path,
					a.mod_name(md)
				);
				self.populate_type_fields_in_list(a.mod_body(md), &child);
			} else if (tk == front.aosoa.TopKind.Struct || tk == front.aosoa.TopKind.Union
				|| tk == front.aosoa.TopKind.Enum) && tp != 0 {
				self.populate_type_fields(td);
			}
		}
		self.current_mod_path = prev_mod;
	}

	/// Resolves `TypeBinding` targets for an imported module.
	pub fn populate_imported_type_bindings(
		self *mut SemaContext,
		m *front.aosoa.Module
	) {
		let mut mp front.aosoa.ValList<[]u8> = span_to_str_list(self.aosoa, m.mod_path);
		self.populate_type_bindings_in_list(m.decls, &mp);
	}

	/// Populates aggregate and enum fields for an imported module.
	pub fn populate_imported_type_fields(
		self *mut SemaContext,
		m *front.aosoa.Module
	) {
		let mut mp front.aosoa.ValList<[]u8> = span_to_str_list(self.aosoa, m.mod_path);
		self.populate_type_fields_in_list(m.decls, &mp);
	}

	/// Executes `register_imported_types` (register imported types).
	pub fn register_imported_types(self *mut SemaContext, m *front.aosoa.Module) {
		let prev_imp = self.in_imported_mod;
		self.in_imported_mod = true;
		let mut mp front.aosoa.ValList<[]u8> = span_to_str_list(self.aosoa, m.mod_path);
		self.register_types_in_list(m.decls, &mp);
		self.in_imported_mod = prev_imp;
	}

	/// Executes `finalize_decls_layouts`.
	pub fn finalize_decls_layouts(
		self *mut SemaContext,
		decls front.aosoa.SpanU32,
		mod_path ?*front.aosoa.ValList<[]u8>,
		check_only bool
	) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let ptr_bytes = (self.tx.pointer_width / 8) cast usize;
		let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		self.current_mod_path = mod_path;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			let tp = a.top_payload(td);
			if tk == front.aosoa.TopKind.Mod && tp != 0 {
				let md front.aosoa.ModDeclId = .{ raw = tp };
				let mut child front.aosoa.ValList<[]u8> = SemaContext.make_child_mod_path(
					&a.arena,
					mod_path,
					a.mod_name(md)
				);
				self.finalize_decls_layouts(a.mod_body(md), &child, check_only);
			} else if tk == front.aosoa.TopKind.Struct && tp != 0 {
				let st front.aosoa.StructDeclId = .{ raw = tp };
				if a.struct_generic_params(st).len == 0 {
					let sname []u8 = a.struct_name(st);
					let mut sym ?*middle.symbol.Symbol = null;
					if mod_path != null {
						sym = self.lookup_in_mod(mod_path, sname);
					}
					if sym == null {
						sym = self.scopes.lookup(sname);
					}
					if sym != null {
						let ty ?*mut middle.types.StType = sym.ty;
						if ty != null && check_only {
							check_layout_attr(
								self.diag,
								a,
								a.struct_attrs(st),
								ty,
								ptr_bytes,
								a.struct_loc(st)
							);
						} else if ty != null {
							self.check_aggregate_value_cycles(ty, a.struct_loc(st));
							struct_layout.sort(
								self.diag,
								a,
								ty,
								ptr_bytes,
								a.struct_loc(st)
							);
						}
					}
				}
			} else if tk == front.aosoa.TopKind.Union && tp != 0 && !check_only {
				let un front.aosoa.UnionDeclId = .{ raw = tp };
				if a.union_generic_params(un).len == 0 {
					let uname []u8 = a.union_name(un);
					let mut sym ?*middle.symbol.Symbol = null;
					if mod_path != null {
						sym = self.lookup_in_mod(mod_path, uname);
					}
					if sym == null {
						sym = self.scopes.lookup(uname);
					}
					if sym != null {
						let ty ?*mut middle.types.StType = sym.ty;
						if ty != null {
							self.check_aggregate_value_cycles(ty, a.union_loc(un));
						}
					}
				}
			}
		}
		self.current_mod_path = prev_mod;
	}

	/// Executes `finalize_imported_layouts`.
	pub fn finalize_imported_layouts(
		self *mut SemaContext,
		m *front.aosoa.Module,
		check_only bool
	) {
		let mut mp front.aosoa.ValList<[]u8> = span_to_str_list(self.aosoa, m.mod_path);
		self.finalize_decls_layouts(m.decls, &mp, check_only);
	}

	/// Registers public `Trait` declarations in an imported module.
	pub fn register_imported_traits(
		self *mut SemaContext,
		m *front.aosoa.Module
	) {
		let prev_imp = self.in_imported_mod;
		self.in_imported_mod = true;
		let mut mp front.aosoa.ValList<[]u8> = span_to_str_list(self.aosoa, m.mod_path);
		self.register_traits_in_list(m.decls, &mp);
		self.in_imported_mod = prev_imp;
	}

	/// Registers `Impl` declarations in an imported module.
	pub fn register_imported_impls(
		self *mut SemaContext,
		m *front.aosoa.Module
	) {
		let prev_imp = self.in_imported_mod;
		self.in_imported_mod = true;
		let mut mp front.aosoa.ValList<[]u8> = span_to_str_list(self.aosoa, m.mod_path);
		self.register_impls_in_list(m.decls, &mp);
		self.in_imported_mod = prev_imp;
	}

	/// Executes `register_imported_module` (register imported module).
	pub fn register_imported_module(self *mut SemaContext, m *front.aosoa.Module) {
		let prev_imp = self.in_imported_mod;
		self.in_imported_mod = true;
		let mut mp front.aosoa.ValList<[]u8> = span_to_str_list(self.aosoa, m.mod_path);
		self.register_decls_in_list(m.decls, &mp);
		self.in_imported_mod = prev_imp;
	}

	/// Registers any remaining (non-`pub`) declarations in `decls` into `imported_syms`.
	pub fn register_all_decls_in_mod(
		self *mut SemaContext,
		decls front.aosoa.SpanU32,
		mod_path ?*front.aosoa.ValList<[]u8>
	) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		let prev_local_min = self.local_scope_min_depth;
		self.current_mod_path = mod_path;
		let _ = self.scopes.enter();
		self.local_scope_min_depth = self.scopes.scopes.len;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			let tp = a.top_payload(td);
			if tk == front.aosoa.TopKind.Mod && tp != 0 {
				let md front.aosoa.ModDeclId = .{ raw = tp };
				let mut child front.aosoa.ValList<[]u8> = SemaContext.make_child_mod_path(
					&a.arena,
					mod_path,
					a.mod_name(md)
				);
				self.register_all_decls_in_mod(a.mod_body(md), &child);
			} else if tk == front.aosoa.TopKind.Fn && tp != 0 {
				let qsym ?*middle.symbol.Symbol = self.lookup_fn_by_decl(
					mod_path,
					.{ raw = tp }
				);
				if qsym == null {
					self.register_top_decl_in_mod(td, mod_path, true);
				}
			} else if (tk == front.aosoa.TopKind.Var || tk == front.aosoa.TopKind.Const)
				&& tp != 0 {
				let mut qsym ?*middle.symbol.Symbol = null;
				if mod_path != null {
					qsym = self.lookup_in_mod(mod_path, a.global_name(.{ raw = tp }));
				}
				if qsym == null {
					self.register_top_decl_in_mod(td, mod_path, true);
				}
			}
		}
		self.scopes.leave();
		self.local_scope_min_depth = prev_local_min;
		self.current_mod_path = prev_mod;
	}

	/// Registers all remaining declarations in an imported module before body checking.
	pub fn register_imported_private_decls(
		self *mut SemaContext,
		m *front.aosoa.Module
	) {
		let prev_imp = self.in_imported_mod;
		self.in_imported_mod = true;
		let mut mp front.aosoa.ValList<[]u8> = span_to_str_list(self.aosoa, m.mod_path);
		self.register_all_decls_in_mod(m.decls, &mp);
		self.in_imported_mod = prev_imp;
	}

	/// Executes `check_decls_in_mod` (check decls in mod).
	pub fn check_decls_in_mod(
		self *mut SemaContext,
		decls front.aosoa.SpanU32,
		mod_path ?*front.aosoa.ValList<[]u8>
	) bool {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		let prev_local_min = self.local_scope_min_depth;
		self.current_mod_path = mod_path;
		let _ = self.scopes.enter();
		self.local_scope_min_depth = self.scopes.scopes.len;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			let tp = a.top_payload(td);
			if tk == front.aosoa.TopKind.Fn && tp != 0 {
				let qsym ?*middle.symbol.Symbol = self.lookup_fn_by_decl(
					mod_path,
					.{ raw = tp }
				);
				if qsym == null {
					self.register_top_decl_in_mod(td, mod_path, true);
				}
			} else if (tk == front.aosoa.TopKind.Var || tk == front.aosoa.TopKind.Const)
				&& tp != 0 {
				let mut qsym ?*middle.symbol.Symbol = null;
				if mod_path != null {
					qsym = self.lookup_in_mod(mod_path, a.global_name(.{ raw = tp }));
				}
				if qsym == null {
					self.register_top_decl_in_mod(td, mod_path, true);
				}
			}
		}
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			let tp = a.top_payload(td);
			if tk == front.aosoa.TopKind.Mod && tp != 0 {
				let md front.aosoa.ModDeclId = .{ raw = tp };
				let mut child front.aosoa.ValList<[]u8> = SemaContext.make_child_mod_path(
					&a.arena,
					mod_path,
					a.mod_name(md)
				);
				let _ = self.check_decls_in_mod(a.mod_body(md), &child);
			} else if tk == front.aosoa.TopKind.Fn {
				self.check_fn_body(.{ raw = tp });
			} else if (tk == front.aosoa.TopKind.Var || tk == front.aosoa.TopKind.Const)
				&& tp != 0 {
				let gd front.aosoa.GlobalDeclId = .{ raw = tp };
				if a.global_init(gd).is_valid() {
					let gty *mut middle.types.StType = self.resolve_type(a.global_ty(gd));
					let _ = self.check_expr(a.global_init(gd), gty);
				}
			} else if tk == front.aosoa.TopKind.Impl && tp != 0 {
				let im front.aosoa.ImplDeclId = .{ raw = tp };
				if a.impl_generic_params(im).len == 0 && a.impl_target_type(im).is_valid() {
					let target_ty *mut middle.types.StType = self.resolve_type(
						a.impl_target_type(im)
					);
					let prev_self ?*mut middle.types.StType = self.current_self_ty;
					let prev_tname []u8 = self.current_trait_name;
					let prev_targs = self.current_trait_args;
					self.current_self_ty = target_ty;
					let mut imp_targs = front.aosoa.PtrList<middle.types.StType>.empty();
					let mut has_trait = false;
					let mut itn []u8 = "";
					if !a.impl_is_inherent(im) && a.impl_trait_name(im).len > 0 {
						itn = a.impl_trait_name(im);
						imp_targs = self.resolve_typeref_gargs(a.impl_trait_type(im));
						self.current_trait_name = itn;
						self.current_trait_args = imp_targs;
						has_trait = true;
					}
					let methods = a.impl_methods(im);
					for let mut j usize = 0; j < (methods.len cast usize); j += 1 {
						self.check_fn_body(.{ raw = a.span_get(methods, j) });
					}
					if has_trait {
						let tdecl = self.find_trait_decl(itn);
						if tdecl.is_valid() {
							let prev_ts = self.generic_subst.len;
							self.push_trait_subst(tdecl, &imp_targs);
							let tmethods = a.trait_methods(tdecl);
							for let mut tm usize = 0; tm < (tmethods.len cast usize); tm += 1 {
								let req front.aosoa.FnDeclId = .{ raw = a.span_get(tmethods, tm) };
								if a.fn_body(req).is_null() {
									continue;
								}
								let mut found = false;
								let j2_len = (methods.len cast usize);
								for let mut j2 usize = 0; j2 < j2_len; j2 += 1 {
									let m2 front.aosoa.FnDeclId = .{
										raw = a.span_get(methods, j2)
									};
									if std.str.eq(a.fn_name(m2), a.fn_name(req)) {
										found = true;
										break;
									}
								}
								if !found {
									self.check_fn_body(req);
								}
							}
							self.generic_subst.len = prev_ts;
						}
						imp_targs.free_array();
					}
					self.current_trait_name = prev_tname;
					self.current_trait_args = prev_targs;
					self.current_self_ty = prev_self;
				} else {
					self.check_generic_impl_methods(im);
				}
			}
		}
		self.scopes.leave();
		self.local_scope_min_depth = prev_local_min;
		self.current_mod_path = prev_mod;
		!front.log.has_error(self.diag)
	}

	/// Executes `check_imported_module` (check imported module).
	pub fn check_imported_module(self *mut SemaContext, m *front.aosoa.Module) bool {
		let prev_imp = self.in_imported_mod;
		self.in_imported_mod = true;
		let mut mp front.aosoa.ValList<[]u8> = span_to_str_list(self.aosoa, m.mod_path);
		let ok = self.check_decls_in_mod(m.decls, &mp);
		self.in_imported_mod = prev_imp;
		ok
	}

	/// Executes `check_module` (check module).
	pub fn check_module(self *mut SemaContext, m *front.aosoa.Module) bool {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		let mut mp_list front.aosoa.ValList<[]u8> = span_to_str_list(a, m.mod_path);
		let mut mp_ptr ?*front.aosoa.ValList<[]u8> = null;
		if mp_list.len > 0 {
			mp_ptr = &mp_list;
		}
		self.current_mod_path = mp_ptr;
		validate.attrs(self.diag, a, m.file_attrs, validate.AttrTarget.File);
		for let mut i usize = 0; i < (m.decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(m.decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			let tp = a.top_payload(td);
			if tk == front.aosoa.TopKind.Mod && tp != 0 {
				let md front.aosoa.ModDeclId = .{ raw = tp };
				validate.attrs(self.diag, a, a.mod_attrs(md), validate.AttrTarget.Module);
				let _ = self.mod_names.push(&self.aosoa.arena, a.mod_name(md));
				let mut child front.aosoa.ValList<[]u8> = SemaContext.make_child_mod_path(
					&a.arena,
					&mp_list,
					a.mod_name(md)
				);
				self.register_types_in_list(a.mod_body(md), &child);
				self.register_traits_in_list(a.mod_body(md), &child);
			} else if tk == front.aosoa.TopKind.Struct || tk == front.aosoa.TopKind.Union
				|| tk == front.aosoa.TopKind.Enum || tk == front.aosoa.TopKind.TypeBinding
				|| tk == front.aosoa.TopKind.Const || tk == front.aosoa.TopKind.Trait {
				self.register_top_decl_in_mod(td, mp_ptr, false);
			}
		}
		for let mut i usize = 0; i < (m.decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(m.decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			let tp = a.top_payload(td);
			if tk == front.aosoa.TopKind.Mod && tp != 0 {
				let md front.aosoa.ModDeclId = .{ raw = tp };
				let mut child front.aosoa.ValList<[]u8> = SemaContext.make_child_mod_path(
					&a.arena,
					&mp_list,
					a.mod_name(md)
				);
				self.register_impls_in_list(a.mod_body(md), &child);
				self.register_decls_in_list(a.mod_body(md), &child);
			}
		}
		self.populate_type_bindings_in_list(m.decls, mp_ptr);
		self.populate_type_fields_in_list(m.decls, mp_ptr);
		self.finalize_decls_layouts(m.decls, mp_ptr, false);
		self.finalize_decls_layouts(m.decls, mp_ptr, true);
		for let mut i usize = 0; i < (m.decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(m.decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			if tk != front.aosoa.TopKind.Mod && tk != front.aosoa.TopKind.Struct
				&& tk != front.aosoa.TopKind.Union && tk != front.aosoa.TopKind.Enum
				&& tk != front.aosoa.TopKind.TypeBinding && tk != front.aosoa.TopKind.Const
				&& tk != front.aosoa.TopKind.Trait {
				self.register_top_decl_in_mod(td, mp_ptr, false);
			}
		}
		for let mut i usize = 0; i < (m.decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(m.decls, i) };
			let tk = a.top_kind(td);
			let tp = a.top_payload(td);
			if tk == front.aosoa.TopKind.Mod && tp != 0 {
				let md front.aosoa.ModDeclId = .{ raw = tp };
				let _ = self.mod_names.push(&self.aosoa.arena, a.mod_name(md));
				let mut child front.aosoa.ValList<[]u8> = SemaContext.make_child_mod_path(
					&a.arena,
					&mp_list,
					a.mod_name(md)
				);
				let _ = self.check_decls_in_mod(a.mod_body(md), &child);
			} else if tk == front.aosoa.TopKind.Fn {
				self.check_fn_body(.{ raw = tp });
			} else if tk == front.aosoa.TopKind.Impl && tp != 0 {
				let im front.aosoa.ImplDeclId = .{ raw = tp };
				let tt = a.impl_target_type(im);
				if a.impl_generic_params(im).len == 0 && tt.is_valid()
					&& a.typeref_generic_args(tt).len == 0 {
					let target_ty *mut middle.types.StType = self.resolve_type(tt);
					let prev_self ?*mut middle.types.StType = self.current_self_ty;
					let prev_tname []u8 = self.current_trait_name;
					let prev_targs = self.current_trait_args;
					self.current_self_ty = target_ty;
					let mut imp_targs = front.aosoa.PtrList<middle.types.StType>.empty();
					let mut has_trait = false;
					let mut itn []u8 = "";
					if !a.impl_is_inherent(im) && a.impl_trait_name(im).len > 0 {
						itn = a.impl_trait_name(im);
						imp_targs = self.resolve_typeref_gargs(a.impl_trait_type(im));
						self.current_trait_name = itn;
						self.current_trait_args = imp_targs;
						has_trait = true;
					}
					let methods = a.impl_methods(im);
					for let mut j usize = 0; j < (methods.len cast usize); j += 1 {
						self.check_fn_body(.{ raw = a.span_get(methods, j) });
					}
					if has_trait {
						let tdecl = self.find_trait_decl(itn);
						if tdecl.is_valid() {
							let prev_ts = self.generic_subst.len;
							self.push_trait_subst(tdecl, &imp_targs);
							let tmethods = a.trait_methods(tdecl);
							for let mut tm usize = 0; tm < (tmethods.len cast usize); tm += 1 {
								let req front.aosoa.FnDeclId = .{ raw = a.span_get(tmethods, tm) };
								if a.fn_body(req).is_null() {
									continue;
								}
								let mut found = false;
								let j2_len = (methods.len cast usize);
								for let mut j2 usize = 0; j2 < j2_len; j2 += 1 {
									let m2 front.aosoa.FnDeclId = .{
										raw = a.span_get(methods, j2)
									};
									if std.str.eq(a.fn_name(m2), a.fn_name(req)) {
										found = true;
										break;
									}
								}
								if !found {
									self.check_fn_body(req);
								}
							}
							self.generic_subst.len = prev_ts;
						}
						imp_targs.free_array();
					}
					self.current_trait_name = prev_tname;
					self.current_trait_args = prev_targs;
					self.current_self_ty = prev_self;
				} else {
					self.check_generic_impl_methods(im);
				}
			} else if (tk == front.aosoa.TopKind.Var || tk == front.aosoa.TopKind.Const)
				&& tp != 0 {
				let gd front.aosoa.GlobalDeclId = .{ raw = tp };
				let ginit = a.global_init(gd);
				if ginit.is_valid() {
					let gname []u8 = a.global_name(gd);
					let gsym ?*middle.symbol.Symbol = self.scopes.lookup(gname);
					let mut sym_ty ?*mut middle.types.StType = null;
					if gsym != null {
						sym_ty = gsym.ty;
					}
					let gty *mut middle.types.StType = if sym_ty != null {
						sym_ty
					} else {
						self.resolve_type(a.global_ty(gd))
					};
					let ity *mut middle.types.StType = self.check_expr(ginit, gty);
					if !middle.types.is_ty.poison(gty) && !middle.types.is_ty.poison(ity)
						&& !middle.types.is_ty.assignable(gty, ity) {
						let declared_type = a.global_ty(gd);
						report.mismatch.ty(
							self,
							a.expr_span(ginit),
							"global initializer type mismatch",
							gty,
							ity,
							"global type declared here",
							if declared_type.is_valid() {
								a.typeref_loc(declared_type)
							} else {
								a.global_loc(gd)
							}
						);
					}
				}
			}
		}
		self.current_mod_path = prev_mod;
		!front.log.has_error(self.diag)
	}
}
