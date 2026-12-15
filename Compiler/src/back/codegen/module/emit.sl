mod back.codegen.module;
import "back/codegen/expressions.sl";
import "back/codegen/statements.sl";
import "back/codegen/types.sl";
import "back/llvm_ctx.sl";
import "front/aosoa.sl";
import "front/log.sl";
import "llvm/core.sl";
import "llvm/ir.sl";
import "llvm/llvm.sl";
import "middle/sema/generics.sl";
import "middle/sema/validation.sl";
import "middle/symbol.sl";
import "middle/types.sl";
import "std/str.sl";

/// Generic and impl method declaration helpers.
pub mod declare_fn {
	/// Executes `impl_method`.
	pub fn impl_method(
		cg *mut back.codegen.expressions.CodegenState,
		entry *middle.sema.validation.ImplMethodEntry
	) {
		if entry.fn_decl.is_null()
			|| cg.sema.aosoa.fn_flag(entry.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO) {
			return;
		}
		if back.codegen.expressions.find.function(cg, entry.sym.mangled) != null {
			return;
		}
		let ty ?*mut middle.types.StType = entry.sym.ty;
		if ty == null || middle.types.has_abstract(entry.target_ty)
			|| middle.types.has_abstract(ty) {
			return;
		}
		let a *front.aosoa.AoSoAContext = cg.sema.aosoa;
		let fn_ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.fn_type(
			&cg.lc.ctx,
			&cg.lc.td,
			ty
		);
		let cname [*]mut u8 = back.codegen.expressions.cstr_from_slice(
			&cg.sema.aosoa.arena,
			entry.sym.mangled
		);
		let mut fn_val bind.llvm.core.Value = bind.llvm.core.add.function(
			&cg.lc.mod_ref,
			cname cast [*]u8,
			fn_ll_ty
		);
		let is_generic_impl bool = entry.target_ty.generic_args.len > 0
			|| entry.generic_params.len > 0;
		let is_export = a.fn_flag(entry.fn_decl, front.aosoa.decl_flag.fn_decl.EXPORT);
		if is_generic_impl {
			if !cg.separate_tu {
				bind.llvm.core.set.linkage(&fn_val, bind.llvm.Linkage.Internal);
			} else {
				bind.llvm.core.set.linkage(&fn_val, bind.llvm.Linkage.LinkOnceODR);
				bind.llvm.core.set.visibility(&fn_val, bind.llvm.Visibility.Hidden);
			}
		} else {
			bind.llvm.core.set.linkage(&fn_val, bind.llvm.Linkage.External);
			if !is_export {
				bind.llvm.core.set.visibility(&fn_val, bind.llvm.Visibility.Hidden);
			}
		}
		apply.fn_attr.abi(cg, fn_val, ty);
		apply.fn_attr.naked(cg, a, a.fn_attrs(entry.fn_decl), fn_val);
		apply.fn_attr.pure(cg, a, a.fn_attrs(entry.fn_decl), fn_val);
		apply.fn_attr.inline_hint(cg, a, a.fn_attrs(entry.fn_decl), fn_val);
		let fs back.codegen.expressions.FnSlot = .{
			name = entry.sym.mangled,
			fn_val = fn_val,
			fn_ll_ty = fn_ll_ty,
			st_ty = ty
		};
		back.codegen.expressions.add.slot.function(cg, fs);
	}

	/// Executes `instantiated_fns` (declare instantiated fns).
	pub fn instantiated_fns(cg *mut back.codegen.expressions.CodegenState) {
		for let mut i usize = 0; i < cg.sema.impl_methods.len; i += 1 {
			impl_method(cg, &cg.sema.impl_methods.data[i]);
		}
		for let mut i usize = 0; i < cg.sema.generic_fns.len; i += 1 {
			let ginst = cg.sema.generic_fns.data[i];
			let ty ?*mut middle.types.StType = ginst.sym.ty;
			if ty != null && !middle.types.has_abstract(ty)
				&& (!ginst.origin_fn.is_valid()
				|| (!cg.sema.aosoa.fn_flag(ginst.origin_fn, front.aosoa.decl_flag.fn_decl.MACRO)
				&& !cg.sema.aosoa.fn_flag(ginst.origin_fn, front.aosoa.decl_flag.fn_decl.CONST)))
				&& back.codegen.expressions.find.function(cg, ginst.sym.mangled) == null {
				let fn_ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.fn_type(
					&cg.lc.ctx,
					&cg.lc.td,
					ty
				);
				let cname [*]mut u8 = back.codegen.expressions.cstr_from_slice(
					&cg.sema.aosoa.arena,
					ginst.sym.mangled
				);
				let mut fn_val bind.llvm.core.Value = bind.llvm.core.add.function(
					&cg.lc.mod_ref,
					cname cast [*]u8,
					fn_ll_ty
				);
				if !cg.separate_tu {
					bind.llvm.core.set.linkage(&fn_val, bind.llvm.Linkage.Internal);
				} else {
					bind.llvm.core.set.linkage(&fn_val, bind.llvm.Linkage.LinkOnceODR);
					bind.llvm.core.set.visibility(&fn_val, bind.llvm.Visibility.Hidden);
				}
				apply.fn_attr.abi(cg, fn_val, ty);
				if ginst.origin_fn.is_valid() {
					apply.fn_attr.naked(
						cg,
						cg.sema.aosoa,
						cg.sema.aosoa.fn_attrs(ginst.origin_fn),
						fn_val
					);
					apply.fn_attr.pure(
						cg,
						cg.sema.aosoa,
						cg.sema.aosoa.fn_attrs(ginst.origin_fn),
						fn_val
					);
					apply.fn_attr.inline_hint(
						cg,
						cg.sema.aosoa,
						cg.sema.aosoa.fn_attrs(ginst.origin_fn),
						fn_val
					);
				}
				let fs back.codegen.expressions.FnSlot = .{
					name = ginst.sym.mangled,
					fn_val = fn_val,
					fn_ll_ty = fn_ll_ty,
					st_ty = ty
				};
				back.codegen.expressions.add.slot.function(cg, fs);
			}
		}
	}
}

fn module_contains_fn_decl(
	a *front.aosoa.AoSoAContext,
	decls front.aosoa.SpanU32,
	target front.aosoa.FnDeclId
) bool {
	for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
		let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
		if td.is_null() {
			continue;
		}
		let tk = a.top_kind(td);
		if tk == front.aosoa.TopKind.Mod && a.top_payload(td) != 0 {
			let md front.aosoa.ModDeclId = .{ raw = a.top_payload(td) };
			if module_contains_fn_decl(a, a.mod_body(md), target) {
				return true;
			}
		} else if tk == front.aosoa.TopKind.Impl && a.top_payload(td) != 0 {
			let imp front.aosoa.ImplDeclId = .{ raw = a.top_payload(td) };
			let methods = a.impl_methods(imp);
			for let mut mi usize = 0; mi < (methods.len cast usize); mi += 1 {
				let md front.aosoa.FnDeclId = .{ raw = a.span_get(methods, mi) };
				if md.eq(target) {
					return true;
				}
			}
		}
	}
	false
}

/// Executes `emit_module` (emit module).
pub fn emit_module(cg *mut back.codegen.expressions.CodegenState, m *front.aosoa.Module) bool {
	let a *mut front.aosoa.AoSoAContext = cg.sema.aosoa;
	cg.has_emit_stmt_cb = true;
	cg.emit_stmt_cb = back.codegen.statements.emit.stmt;
	let mut root_mp front.aosoa.ValList<[]u8> = middle.sema.validation.span_to_str_list(
		a,
		m.mod_path
	);
	let root_mod ?*front.aosoa.ValList<[]u8> = if root_mp.len > 0 {
		(&root_mp) cast ?*front.aosoa.ValList<[]u8>
	} else {
		null
	};
	for let mut i usize = 0; i < (m.decls.len cast usize); i += 1 {
		let td front.aosoa.TopDeclId = .{ raw = a.span_get(m.decls, i) };
		let tk = a.top_kind(td);
		if tk == front.aosoa.TopKind.Mod && a.top_payload(td) != 0 {
			let md front.aosoa.ModDeclId = .{ raw = a.top_payload(td) };
			let mut child front.aosoa.ValList<[]u8> = front.aosoa.ValList<[]u8>.empty();
			for let mut k usize = 0; k < root_mp.len; k += 1 {
				let _ = child.push(&cg.sema.aosoa.arena, root_mp.data[k]);
			}
			let _ = child.push(&cg.sema.aosoa.arena, a.mod_name(md));
			declare.decls.basic(cg, a.mod_body(md), &child);
		} else if (tk == front.aosoa.TopKind.Var || tk == front.aosoa.TopKind.Const)
			&& a.top_payload(td) != 0 {
			emit.global_decl(cg, .{ raw = a.top_payload(td) });
		} else if tk == front.aosoa.TopKind.Fn && a.top_payload(td) != 0 {
			in_mod.declare_fn(cg, .{ raw = a.top_payload(td) }, root_mod);
		}
	}
	declare_fn.instantiated_fns(cg);
	for let mut i usize = 0; i < (m.decls.len cast usize); i += 1 {
		let td front.aosoa.TopDeclId = .{ raw = a.span_get(m.decls, i) };
		let tk = a.top_kind(td);
		if tk == front.aosoa.TopKind.Mod && a.top_payload(td) != 0 {
			let md front.aosoa.ModDeclId = .{ raw = a.top_payload(td) };
			let mut child front.aosoa.ValList<[]u8> = front.aosoa.ValList<[]u8>.empty();
			for let mut k usize = 0; k < root_mp.len; k += 1 {
				let _ = child.push(&cg.sema.aosoa.arena, root_mp.data[k]);
			}
			let _ = child.push(&cg.sema.aosoa.arena, a.mod_name(md));
			emit_imports.decls_bodies_in_mod(cg, a.mod_body(md), &child);
		} else if tk == front.aosoa.TopKind.Fn && a.top_payload(td) != 0 {
			emit.fn_body_in_mod(cg, .{ raw = a.top_payload(td) }, root_mod);
		}
	}
	for let mut i usize = 0; i < cg.sema.impl_methods.len; i += 1 {
		let entry = cg.sema.impl_methods.data[i];
		if entry.fn_decl.is_valid()
			&& !middle.types.has_abstract(entry.target_ty)
			&& !middle.types.has_abstract(entry.sym.ty)
			&& !a.fn_flag(entry.fn_decl, front.aosoa.decl_flag.fn_decl.EXTERN)
			&& !a.fn_flag(entry.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO)
			&& a.fn_body(entry.fn_decl).is_valid() {
			let prev_mod ?*front.aosoa.ValList<[]u8> = cg.sema.current_mod_path;
			cg.sema.current_mod_path = &entry.mod_path;
			let fs ?*mut back.codegen.expressions.FnSlot = back.codegen.expressions.find.function(
				cg,
				entry.sym.mangled
			);
			if fs != null {
				if cg.skip_imported_impls {
					let is_generic_impl bool = entry.target_ty.generic_args.len > 0
						|| entry.generic_params.len > 0;
					let fn_lnk = bind.llvm.core.linkage(&fs.fn_val);
					if !is_generic_impl
						&& !entry.in_entry_mod
						&& !module_contains_fn_decl(a, m.decls, entry.fn_decl)
						&& fn_lnk != bind.llvm.Linkage.AvailableExternally
						&& fn_lnk != bind.llvm.Linkage.Internal {
						cg.sema.current_mod_path = prev_mod;
						continue;
					}
				}
				let is_generic_impl_body bool = entry.target_ty.generic_args.len > 0
					|| entry.generic_params.len > 0;
				if !is_generic_impl_body
					&& !a.fn_flag(entry.fn_decl, front.aosoa.decl_flag.fn_decl.EXPORT) {
					let is_pub_body bool =
						a.fn_flag(entry.fn_decl, front.aosoa.decl_flag.fn_decl.PUB)
						|| entry.target_ty.is_pub;
					if !cg.separate_tu || !is_pub_body {
						bind.llvm.core.set.visibility(&fs.fn_val, bind.llvm.Visibility.Default);
						bind.llvm.core.set.linkage(&fs.fn_val, bind.llvm.Linkage.Internal);
					}
				}
				let prev_self ?*mut middle.types.StType = cg.sema.current_self_ty;
				let prev_tname []u8 = cg.sema.current_trait_name;
				let prev_targs = cg.sema.current_trait_args;
				cg.sema.current_self_ty = entry.target_ty;
				if !entry.is_inherent && entry.trait_name.len > 0 {
					cg.sema.current_trait_name = entry.trait_name;
					cg.sema.current_trait_args = entry.trait_args;
				}
				let prev_subst = cg.sema.generic_subst.len;
				if entry.generic_params.len > 0 && entry.target_ty.generic_args.len > 0 {
					let gcount usize = if (entry.generic_params.len cast usize)
						< entry.target_ty.generic_args.len {
						entry.generic_params.len cast usize
					} else {
						entry.target_ty.generic_args.len
					};
					for let mut gi usize = 0; gi < gcount; gi += 1 {
						let gp front.aosoa.GenericParamId = .{
							raw = a.span_get(entry.generic_params, gi)
						};
						let ge middle.sema.generics.GenericSubstEntry = .{
							name = a.gparam_name(gp),
							is_const = false,
							ty = entry.target_ty.generic_args.data[gi],
							const_val = 0,
							gp_id = 0
						};
						let _ = cg.sema.generic_subst.push(&cg.sema.aosoa.arena, ge);
					}
				}
				if entry.trait_gparams.len > 0 && entry.trait_args.len > 0 {
					let tcount usize = if (entry.trait_gparams.len cast usize)
						< entry.trait_args.len {
						entry.trait_gparams.len cast usize
					} else {
						entry.trait_args.len
					};
					for let mut gi usize = 0; gi < tcount; gi += 1 {
						let gp front.aosoa.GenericParamId = .{
							raw = a.span_get(entry.trait_gparams, gi)
						};
						let ge middle.sema.generics.GenericSubstEntry = .{
							name = a.gparam_name(gp),
							is_const = false,
							ty = entry.trait_args.data[gi],
							const_val = 0,
							gp_id = 0
						};
						let _ = cg.sema.generic_subst.push(&cg.sema.aosoa.arena, ge);
					}
				}
				// Emit method body using fs directly
				cg.current_fn = fs.fn_val;
				cg.current_fn_abi = fs.st_ty.fn_abi;
				cg.current_fn_ret = fs.st_ty.return_type();
				cg.locals.len = 0;
				cg.defers.len = 0;
				cg.loop_stack.len = 0;
				cg.scope_depth = 1;
				let entry_bb *opaque = bind.llvm.core.basic_block.append(
					&cg.lc.ctx,
					fs.fn_val,
					c"entry"
				);
				bind.llvm.ir.position.at_end(&cg.lc.builder, entry_bb);
				let is_naked bool = middle.sema.validation.attr.has(
					a,
					a.fn_attrs(entry.fn_decl),
					"fn.naked"
				);
				if !is_naked {
					let fparams = a.fn_params(entry.fn_decl);
					for let mut pi usize = 0; pi < (fparams.len cast usize); pi += 1 {
						let prm front.aosoa.ParamId = .{ raw = a.span_get(fparams, pi) };
						let pname []u8 = a.param_name(prm);
						let pst *mut middle.types.StType = if pi < fs.st_ty.fn_params.len {
							fs.st_ty.fn_params.data[pi]
						} else {
							cg.sema.resolve_type(a.param_ty(prm))
						};
						let pll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							pst
						);
						let cname [*]mut u8 = back.codegen.expressions.cstr_from_slice(
							&cg.sema.aosoa.arena,
							pname
						);
						let mut alloca_ptr bind.llvm.core.Value = bind.llvm.ir.alloca(
							&cg.lc.builder,
							pll,
							cname cast [*]u8
						);
						back.codegen.expressions.apply_type_align(cg, &alloca_ptr, pst, pll);
						let param_val = back.codegen.expressions.val_conv.function_param(
							cg,
							pi cast u32,
							pst
						);
						let _ = bind.llvm.ir.store(&cg.lc.builder, param_val, alloca_ptr);
						let ls back.codegen.expressions.LocalSlot = .{
							name = pname,
							ptr = alloca_ptr,
							st_ty = pst,
							ll_ty = pll,
							scope_depth = 1,
							has_lifetime = false
						};
						let _ = cg.locals.push(&cg.sema.aosoa.arena, ls);
						if cg.current_fn_abi == .Stella {
							let pu *mut middle.types.StType = middle.types.underlying(pst);
							if pu.kind == middle.types.TypeKind.Pointer
								&& !back.codegen.expressions.escape.ptr_param_escapes(
									a,
									a.fn_body(entry.fn_decl),
									pname
								) {
								apply.fn_attr.captures_none(
									cg,
									fs.fn_val,
									(pi + 1) cast u32
								);
							}
						}
					}
				}
				cg.sema.recheck_fn_body(entry.fn_decl, fs.st_ty);
				back.codegen.statements.emit.fn_body(cg, a.fn_body(entry.fn_decl), is_naked);
				cg.locals.len = 0;
				cg.defers.len = 0;
				cg.scope_depth = 0;
				cg.sema.current_trait_name = prev_tname;
				cg.sema.current_trait_args = prev_targs;
				cg.sema.current_self_ty = prev_self;
				cg.sema.generic_subst.len = prev_subst;
			}
			cg.sema.current_mod_path = prev_mod;
		}
	}
	for let mut i usize = 0; i < cg.sema.generic_fns.len; i += 1 {
		let ginst = cg.sema.generic_fns.data[i];
		if ginst.origin_fn.is_valid()
			&& !a.fn_flag(ginst.origin_fn, front.aosoa.decl_flag.fn_decl.EXTERN)
			&& a.fn_body(ginst.origin_fn).is_valid()
			&& !a.fn_flag(ginst.origin_fn, front.aosoa.decl_flag.fn_decl.MACRO)
			&& !a.fn_flag(ginst.origin_fn, front.aosoa.decl_flag.fn_decl.CONST) {
			let fs ?*mut back.codegen.expressions.FnSlot = back.codegen.expressions.find.function(
				cg,
				ginst.sym.mangled
			);
			if fs != null {
				let prev_subst = cg.sema.generic_subst.len;
				let prev_self ?*mut middle.types.StType = cg.sema.current_self_ty;
				cg.sema.current_self_ty = ginst.self_ty;
				for let mut gi usize = 0; gi < ginst.substitutions.len; gi += 1 {
					let _ = cg.sema.generic_subst.push(
						&a.arena, ginst.substitutions.data[gi]
					);
				}
				cg.current_fn = fs.fn_val;
				cg.current_fn_abi = fs.st_ty.fn_abi;
				cg.current_fn_ret = fs.st_ty.return_type();
				cg.locals.len = 0;
				cg.defers.len = 0;
				cg.loop_stack.len = 0;
				cg.scope_depth = 1;
				let entry_bb *opaque = bind.llvm.core.basic_block.append(
					&cg.lc.ctx,
					fs.fn_val,
					c"entry"
				);
				bind.llvm.ir.position.at_end(&cg.lc.builder, entry_bb);
				let is_naked bool = middle.sema.validation.attr.has(
					a,
					a.fn_attrs(ginst.origin_fn),
					"fn.naked"
				);
				if !is_naked {
					let oparams = a.fn_params(ginst.origin_fn);
					for let mut pi usize = 0; pi < (oparams.len cast usize); pi += 1 {
						let prm front.aosoa.ParamId = .{ raw = a.span_get(oparams, pi) };
						let pname []u8 = a.param_name(prm);
						let pst *mut middle.types.StType = if pi < fs.st_ty.fn_params.len {
							fs.st_ty.fn_params.data[pi]
						} else {
							cg.sema.tx.unit_t
						};
						let pll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							pst
						);
						let cname [*]mut u8 = back.codegen.expressions.cstr_from_slice(
							&cg.sema.aosoa.arena,
							pname
						);
						let alloca_ptr bind.llvm.core.Value =
							back.codegen.expressions.alloca_in_entry(
								cg,
								pll,
								cname cast [*]u8,
								pst
							);
						let param_val = back.codegen.expressions.val_conv.function_param(
							cg,
							pi cast u32,
							pst
						);
						let _ = bind.llvm.ir.store(&cg.lc.builder, param_val, alloca_ptr);
						let ls back.codegen.expressions.LocalSlot = .{
							name = pname,
							ptr = alloca_ptr,
							st_ty = pst,
							ll_ty = pll,
							scope_depth = 1,
							has_lifetime = false
						};
						let _ = cg.locals.push(&cg.sema.aosoa.arena, ls);
						if cg.current_fn_abi == .Stella {
							let pu *mut middle.types.StType = middle.types.underlying(pst);
							if pu.kind == middle.types.TypeKind.Pointer
								&& !back.codegen.expressions.escape.ptr_param_escapes(
									a,
									ginst.body,
									pname
								) {
								apply.fn_attr.captures_none(
									cg,
									fs.fn_val,
									(pi + 1) cast u32
								);
							}
						}
					}
				}
				let prev_mod ?*front.aosoa.ValList<[]u8> = cg.sema.current_mod_path;
				if ginst.mod_path.len > 0 {
					cg.sema.current_mod_path = &ginst.mod_path;
				}
				back.codegen.statements.emit.fn_body(cg, ginst.body, is_naked);
				cg.sema.current_mod_path = prev_mod;
				cg.locals.len = 0;
				cg.defers.len = 0;
				cg.scope_depth = 0;
				cg.sema.current_self_ty = prev_self;
				cg.sema.generic_subst.len = prev_subst;
			}
		}
	}
	root_mp.free_array();
	if cg.used_globals.len > 0 {
		let ptr_ty = bind.llvm.core.type.pointer(&cg.lc.ctx, 0);
		let arr_ty bind.llvm.core.Type = bind.llvm.core.type.array(
			ptr_ty,
			cg.used_globals.len cast u64
		);
		let mut gv bind.llvm.core.Value = bind.llvm.core.add.global(
			&cg.lc.mod_ref,
			arr_ty,
			c"llvm.used"
		);
		let init_v bind.llvm.core.Value = bind.llvm.core.constant.composite.array(
			ptr_ty,
			cg.used_globals.data cast **opaque,
			cg.used_globals.len cast u64
		);
		bind.llvm.core.set.initializer(&gv, init_v);
		bind.llvm.core.set.linkage(&gv, bind.llvm.Linkage.Appending);
		bind.llvm.core.set.section(&gv, c"llvm.metadata");
	}
	!front.log.has_error(cg.sema.diag) && back.llvm_ctx.module.verify(cg.lc)
}
