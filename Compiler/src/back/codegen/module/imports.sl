mod back.codegen.module;
import "back/codegen/expressions.sl";
import "back/codegen/statements.sl";
import "back/codegen/types.sl";
import "back/llvm_ctx.sl";
import "front/aosoa.sl";
import "llvm/core.sl";
import "llvm/ir.sl";
import "llvm/llvm.sl";
import "middle/sema/generics.sl";
import "middle/sema/validation.sl";
import "middle/symbol.sl";
import "middle/types.sl";
import "std/str.sl";

/// Imported declaration lowering.
pub mod declare {
	/// Executes `decls_in_mod`.
	pub mod decls {
		pub fn basic(
		cg *mut back.codegen.expressions.CodegenState,
		decls front.aosoa.SpanU32,
		mod_path *front.aosoa.ValList<[]u8>
	) {
		with_opts(cg, decls, mod_path, false);
	}

	/// Executes `decls_in_mod_opts`.
		pub fn with_opts(
		cg *mut back.codegen.expressions.CodegenState,
		decls front.aosoa.SpanU32,
		mod_path *front.aosoa.ValList<[]u8>,
		skip_priv_mut bool
	) {
		let a *mut front.aosoa.AoSoAContext = cg.sema.aosoa;
		let prev_mod ?*front.aosoa.ValList<[]u8> = cg.sema.current_mod_path;
		cg.sema.current_mod_path = mod_path;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			if tk == front.aosoa.TopKind.Mod && a.top_payload(td) != 0 {
				let md front.aosoa.ModDeclId = .{ raw = a.top_payload(td) };
				let mut child front.aosoa.ValList<[]u8> = front.aosoa.ValList<[]u8>.empty();
				if true {
					for let mut k usize = 0; k < mod_path.len; k += 1 {
						let _ = child.push(&cg.sema.aosoa.arena, mod_path.data[k]);
					}
				}
				let _ = child.push(&cg.sema.aosoa.arena, a.mod_name(md));
				declare.decls.with_opts(cg, a.mod_body(md), &child, skip_priv_mut);
			} else if (tk == front.aosoa.TopKind.Var || tk == front.aosoa.TopKind.Const)
				&& a.top_payload(td) != 0 {
				let gd front.aosoa.GlobalDeclId = .{ raw = a.top_payload(td) };
				let gname []u8 = a.global_name(gd);
				let ginit = a.global_init(gd);
				let is_pub = a.global_flag(gd, front.aosoa.decl_flag.global.PUB);
				let is_export = a.global_flag(gd, front.aosoa.decl_flag.global.EXPORT);
				let is_extern = a.global_flag(gd, front.aosoa.decl_flag.global.EXTERN);
				let is_const = a.global_flag(gd, front.aosoa.decl_flag.global.CONST);
				let sym ?*middle.symbol.Symbol = cg.sema.lookup_in_mod(mod_path, gname);
				if is_const && !is_extern && sym != null && sym.has_const_value {
					continue;
				}
				let mangled []u8 = if sym != null {
					sym.mangled
				} else if is_extern {
					middle.symbol.mangle.extern_name(a, gname, a.global_attrs(gd))
				} else {
					middle.symbol.mangle.symbol_name(a, mod_path, gname, a.global_attrs(gd))
				};
				if back.codegen.expressions.find.global(cg, mangled) == null {
					let st_ty *mut middle.types.StType = if sym != null {
						let sty ?*mut middle.types.StType = sym.ty;
						if sty != null { sty } else { cg.sema.resolve_type(a.global_ty(gd)) }
					} else {
						cg.sema.resolve_type(a.global_ty(gd))
					};
					let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						st_ty
					);
					let cname [*]mut u8 = back.codegen.expressions.cstr_from_slice(
						&cg.sema.aosoa.arena,
						mangled
					);
					let mut gv bind.llvm.core.Value = bind.llvm.core.add.global(
						&cg.lc.mod_ref,
						ll_ty,
						cname cast [*]u8
					);
					if !is_extern && (!skip_priv_mut || !is_pub || is_const) {
						if sym != null && sym.has_const_value {
							let mut init_v bind.llvm.core.Value =
								bind.llvm.core.constant.null_value(ll_ty);
							if sym.const_value_is_float {
								init_v = bind.llvm.core.constant.real(ll_ty, sym.const_flt_val);
							} else if st_ty.kind == middle.types.TypeKind.Bool {
								init_v = bind.llvm.core.constant.integer(
									ll_ty,
									if sym.const_bool_val { (1 cast u64) } else { (0 cast u64) },
									false
								);
							} else {
								let is_signed bool = middle.types.underlying(st_ty).kind
									== middle.types.TypeKind.SInt;
								init_v = bind.llvm.core.constant.integer(
									ll_ty,
									sym.const_int_val,
									is_signed
								);
							}
							bind.llvm.core.set.initializer(&gv, init_v);
						} else if ginit.is_valid() {
							let cv = eval_global_init_const(cg, ginit, st_ty);
							let init_v bind.llvm.core.Value =
								if !back.codegen.expressions.is_empty_ll.val(cv) {
								cv
							} else {
								bind.llvm.core.constant.null_value(ll_ty)
							};
							bind.llvm.core.set.initializer(&gv, init_v);
						} else {
							bind.llvm.core.set.initializer(
								&gv,
								bind.llvm.core.constant.null_value(ll_ty)
							);
						}
					}
					if is_const {
						bind.llvm.core.set.global_constant(&gv, true);
					}
					if a.global_flag(gd, front.aosoa.decl_flag.global.THREAD_LOCAL) {
						bind.llvm.core.set.tls.enable(&gv, true);
						bind.llvm.core.set.tls.mode(
							&gv,
							bind.llvm.ThreadLocalMode.InitialExec
						);
					}
					back.codegen.expressions.apply_type_align(cg, &gv, st_ty, ll_ty);
					if !is_pub && !is_extern {
						bind.llvm.core.set.linkage(&gv, bind.llvm.Linkage.Internal);
					} else if is_const && is_export && !is_extern {
						bind.llvm.core.set.linkage(&gv, bind.llvm.Linkage.AvailableExternally);
					} else if is_const && !is_extern {
						bind.llvm.core.set.linkage(&gv, bind.llvm.Linkage.Internal);
					}
					let gs back.codegen.expressions.GlobalSlot = .{
						name = mangled,
						ptr = gv,
						st_ty = st_ty,
						ll_ty = ll_ty
					};
					back.codegen.expressions.add.slot.global(cg, gs);
				}
			} else if tk == front.aosoa.TopKind.Fn && a.top_payload(td) != 0 {
				in_mod.declare_fn(cg, .{ raw = a.top_payload(td) }, mod_path);
			}
		}
		cg.sema.current_mod_path = prev_mod;
	}

	/// Executes `imported_module_opts` (declare imported module opts).
	}

	pub mod imported {
		pub fn with_opts(
		cg *mut back.codegen.expressions.CodegenState,
		m *front.aosoa.Module,
		skip_priv_mut bool
	) {
		let a *mut front.aosoa.AoSoAContext = cg.sema.aosoa;
		let mut mp front.aosoa.ValList<[]u8> =
			middle.sema.validation.span_to_str_list(a, m.mod_path);
		let prev_mod ?*front.aosoa.ValList<[]u8> = cg.sema.current_mod_path;
		cg.sema.current_mod_path = &mp;
		for let mut i usize = 0; i < (m.decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(m.decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			if tk == front.aosoa.TopKind.Mod && a.top_payload(td) != 0 {
				let md front.aosoa.ModDeclId = .{ raw = a.top_payload(td) };
				let mut child front.aosoa.ValList<[]u8> = front.aosoa.ValList<[]u8>.empty();
				for let mut k usize = 0; k < mp.len; k += 1 {
					let _ = child.push(&cg.sema.aosoa.arena, mp.data[k]);
				}
				let _ = child.push(&cg.sema.aosoa.arena, a.mod_name(md));
				declare.decls.with_opts(cg, a.mod_body(md), &child, skip_priv_mut);
			} else if (tk == front.aosoa.TopKind.Var || tk == front.aosoa.TopKind.Const)
				&& a.top_payload(td) != 0 {
				let gd front.aosoa.GlobalDeclId = .{ raw = a.top_payload(td) };
				let gname []u8 = a.global_name(gd);
				let ginit = a.global_init(gd);
				let gattrs = a.global_attrs(gd);
				let is_pub = a.global_flag(gd, front.aosoa.decl_flag.global.PUB);
				let is_export = a.global_flag(gd, front.aosoa.decl_flag.global.EXPORT);
				let is_extern = a.global_flag(gd, front.aosoa.decl_flag.global.EXTERN);
				let is_const = a.global_flag(gd, front.aosoa.decl_flag.global.CONST);
				if skip_priv_mut && !is_pub && !is_const && !is_extern {
					continue;
				}
				let sym ?*middle.symbol.Symbol = cg.sema.lookup_in_mod(&mp, gname);
				if is_const && !is_extern && sym != null && sym.has_const_value {
					continue;
				}
				let mut mangled []u8 = if sym != null {
					sym.mangled
				} else if is_extern {
					middle.symbol.mangle.extern_name(a, gname, gattrs)
				} else {
					middle.symbol.mangle.symbol_name(a, &mp, gname, gattrs)
				};
				if !is_pub && !is_extern && sym == null {
					mangled = middle.symbol.mangle.private_global(
						&cg.sema.aosoa.arena,
						mangled,
						a.global_loc(gd).file
					);
				}
				if back.codegen.expressions.find.global(cg, mangled) == null {
					let st_ty *mut middle.types.StType = if sym != null {
						let sty ?*mut middle.types.StType = sym.ty;
						if sty != null { sty } else { cg.sema.resolve_type(a.global_ty(gd)) }
					} else {
						cg.sema.resolve_type(a.global_ty(gd))
					};
					let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						st_ty
					);
					let cname [*]mut u8 = back.codegen.expressions.cstr_from_slice(
						&cg.sema.aosoa.arena,
						mangled
					);
					let mut gv bind.llvm.core.Value = bind.llvm.core.add.global(
						&cg.lc.mod_ref,
						ll_ty,
						cname cast [*]u8
					);
					if !is_extern && (!skip_priv_mut || !is_pub || is_const) {
						if sym != null && sym.has_const_value {
							let mut init_v bind.llvm.core.Value =
								bind.llvm.core.constant.null_value(ll_ty);
							if sym.const_value_is_float {
								init_v = bind.llvm.core.constant.real(ll_ty, sym.const_flt_val);
							} else if st_ty.kind == middle.types.TypeKind.Bool {
								init_v = bind.llvm.core.constant.integer(
									ll_ty,
									if sym.const_bool_val { (1 cast u64) } else { (0 cast u64) },
									false
								);
							} else {
								let is_signed bool = middle.types.underlying(st_ty).kind
									== middle.types.TypeKind.SInt;
								init_v = bind.llvm.core.constant.integer(
									ll_ty,
									sym.const_int_val,
									is_signed
								);
							}
							bind.llvm.core.set.initializer(&gv, init_v);
						} else if ginit.is_valid() {
							let cv = eval_global_init_const(cg, ginit, st_ty);
							let init_v bind.llvm.core.Value =
								if !back.codegen.expressions.is_empty_ll.val(cv) {
								cv
							} else {
								bind.llvm.core.constant.null_value(ll_ty)
							};
							bind.llvm.core.set.initializer(&gv, init_v);
						} else {
							bind.llvm.core.set.initializer(
								&gv,
								bind.llvm.core.constant.null_value(ll_ty)
							);
						}
					}
					if is_const {
						bind.llvm.core.set.global_constant(&gv, true);
					}
					if a.global_flag(gd, front.aosoa.decl_flag.global.THREAD_LOCAL) {
						bind.llvm.core.set.tls.enable(&gv, true);
						bind.llvm.core.set.tls.mode(
							&gv,
							bind.llvm.ThreadLocalMode.InitialExec
						);
					}
					back.codegen.expressions.apply_type_align(cg, &gv, st_ty, ll_ty);
					if !is_pub && !is_extern {
						bind.llvm.core.set.linkage(&gv, bind.llvm.Linkage.Internal);
					} else if is_const && is_export && !is_extern {
						bind.llvm.core.set.linkage(&gv, bind.llvm.Linkage.AvailableExternally);
					} else if is_const && !is_extern {
						bind.llvm.core.set.linkage(&gv, bind.llvm.Linkage.Internal);
					}
					let gs back.codegen.expressions.GlobalSlot = .{
						name = mangled,
						ptr = gv,
						st_ty = st_ty,
						ll_ty = ll_ty
					};
					back.codegen.expressions.add.slot.global(cg, gs);
				}
			} else if tk == front.aosoa.TopKind.Fn && a.top_payload(td) != 0 {
				in_mod.declare_fn(cg, .{ raw = a.top_payload(td) }, &mp);
			}
		}
		cg.sema.current_mod_path = prev_mod;
		mp.free_array();
	}

	/// Executes `imported_module` (declare imported module).
		pub fn basic(
		cg *mut back.codegen.expressions.CodegenState,
		m *front.aosoa.Module
	) {
		imported.with_opts(cg, m, false);
	}
	}
}

/// Executes `module_has_private_mutable_global` (module has private mutable global).
pub fn module_has_private_mutable_global(
	a *front.aosoa.AoSoAContext,
	m *front.aosoa.Module
) bool {
	for let mut i usize = 0; i < (m.decls.len cast usize); i += 1 {
		let td front.aosoa.TopDeclId = .{ raw = a.span_get(m.decls, i) };
		if td.is_valid() && a.top_kind(td) == front.aosoa.TopKind.Var
			&& a.top_payload(td) != 0 {
			let gd front.aosoa.GlobalDeclId = .{ raw = a.top_payload(td) };
			if !a.global_flag(gd, front.aosoa.decl_flag.global.PUB)
				&& !a.global_flag(gd, front.aosoa.decl_flag.global.CONST)
				&& !a.global_flag(gd, front.aosoa.decl_flag.global.EXTERN) {
				return true;
			}
		}
	}
	false
}

/// Imported body lowering.
pub mod emit_imports {
	/// Executes `decls_bodies_in_mod`.
	pub fn decls_bodies_in_mod(
		cg *mut back.codegen.expressions.CodegenState,
		decls front.aosoa.SpanU32,
		mod_path *front.aosoa.ValList<[]u8>
	) {
		let a *mut front.aosoa.AoSoAContext = cg.sema.aosoa;
		let prev_mod ?*front.aosoa.ValList<[]u8> = cg.sema.current_mod_path;
		cg.sema.current_mod_path = mod_path;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			if tk == front.aosoa.TopKind.Mod && a.top_payload(td) != 0 {
				let md front.aosoa.ModDeclId = .{ raw = a.top_payload(td) };
				let mut child front.aosoa.ValList<[]u8> = front.aosoa.ValList<[]u8>.empty();
				if true {
					for let mut k usize = 0; k < mod_path.len; k += 1 {
						let _ = child.push(&cg.sema.aosoa.arena, mod_path.data[k]);
					}
				}
				let _ = child.push(&cg.sema.aosoa.arena, a.mod_name(md));
				decls_bodies_in_mod(cg, a.mod_body(md), &child);
			} else if tk == front.aosoa.TopKind.Fn && a.top_payload(td) != 0 {
				emit.fn_body_in_mod(cg, .{ raw = a.top_payload(td) }, mod_path);
			}
		}
		cg.sema.current_mod_path = prev_mod;
	}

	/// Executes `imported_module_bodies_avail_ext` (emit imported module bodies avail ext).
	pub mod bodies {
		pub fn avail_ext(
		cg *mut back.codegen.expressions.CodegenState,
		m *front.aosoa.Module
	) {
		let mut mp front.aosoa.ValList<[]u8> = middle.sema.validation.span_to_str_list(
			cg.sema.aosoa,
			m.mod_path
		);
		cg.has_emit_stmt_cb = true;
		cg.emit_stmt_cb = back.codegen.statements.emit.stmt;
		decls_bodies_in_mod(cg, m.decls, &mp);
		mark.imported_decls.avail_ext(cg, m.decls, &mp);
		mp.free_array();
	}

	/// Executes `imported_module_bodies` (emit imported module bodies).
		pub fn all(
		cg *mut back.codegen.expressions.CodegenState,
		m *front.aosoa.Module
	) {
		let mut mp front.aosoa.ValList<[]u8> = middle.sema.validation.span_to_str_list(
			cg.sema.aosoa,
			m.mod_path
		);
		cg.has_emit_stmt_cb = true;
		cg.emit_stmt_cb = back.codegen.statements.emit.stmt;
		decls_bodies_in_mod(cg, m.decls, &mp);
		mark.imported_decls.internal(cg, m.decls, &mp);
		mp.free_array();
	}
	}
}

mod mark {
	/// Marks public imported functions (including nested modules) as `AvailableExternally`.
	pub mod imported_decls {
		pub fn avail_ext(
		cg *mut back.codegen.expressions.CodegenState,
		decls front.aosoa.SpanU32,
		mod_path *front.aosoa.ValList<[]u8>
	) {
		let a *mut front.aosoa.AoSoAContext = cg.sema.aosoa;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			if tk == front.aosoa.TopKind.Mod && a.top_payload(td) != 0 {
				let md front.aosoa.ModDeclId = .{ raw = a.top_payload(td) };
				let mut child front.aosoa.ValList<[]u8> = front.aosoa.ValList<[]u8>.empty();
				if true {
					for let mut k usize = 0; k < mod_path.len; k += 1 {
						let _ = child.push(&cg.sema.aosoa.arena, mod_path.data[k]);
					}
				}
				let _ = child.push(&cg.sema.aosoa.arena, a.mod_name(md));
				imported_decls.avail_ext(cg, a.mod_body(md), &child);
			} else if tk == front.aosoa.TopKind.Fn && a.top_payload(td) != 0 {
				let fd front.aosoa.FnDeclId = .{ raw = a.top_payload(td) };
				if !a.fn_flag(fd, front.aosoa.decl_flag.fn_decl.EXTERN)
					&& !a.fn_flag(fd, front.aosoa.decl_flag.fn_decl.MACRO)
					&& !a.fn_flag(fd, front.aosoa.decl_flag.fn_decl.CONST)
					&& a.fn_generic_params(fd).len == 0
					&& a.fn_body(fd).is_valid()
					&& (a.fn_flag(fd, front.aosoa.decl_flag.fn_decl.PUB)
					|| a.fn_flag(fd, front.aosoa.decl_flag.fn_decl.EXPORT)) {
					let sym ?*middle.symbol.Symbol = cg.sema.lookup_fn_by_decl(mod_path, fd);
					let mangled []u8 = if sym != null {
						sym.mangled
					} else {
						in_mod.mangle_fn_name(a, fd, mod_path)
					};
					let fs ?*mut back.codegen.expressions.FnSlot =
						back.codegen.expressions.find.function(
						cg,
						mangled
					);
					if fs != null {
						bind.llvm.core.set.linkage(
							&fs.fn_val,
							bind.llvm.Linkage.AvailableExternally
						);
					}
				}
			} else if tk == front.aosoa.TopKind.Const && a.top_payload(td) != 0 {
				let gd front.aosoa.GlobalDeclId = .{ raw = a.top_payload(td) };
				let gattrs = a.global_attrs(gd);
				if a.global_flag(gd, front.aosoa.decl_flag.global.PUB)
					&& !a.global_flag(gd, front.aosoa.decl_flag.global.EXTERN)
					&& !a.global_flag(gd, front.aosoa.decl_flag.global.EXPORT) {
					let mangled []u8 = middle.symbol.mangle.symbol_name(
						a,
						mod_path,
						a.global_name(gd),
						gattrs
					);
					let gs ?*mut back.codegen.expressions.GlobalSlot =
						back.codegen.expressions.find.global(cg, mangled);
					if gs != null {
						bind.llvm.core.set.linkage(&gs.ptr, bind.llvm.Linkage.AvailableExternally);
					}
				}
			} else if tk == front.aosoa.TopKind.Impl && a.top_payload(td) != 0 {
				let imp front.aosoa.ImplDeclId = .{ raw = a.top_payload(td) };
				if a.impl_generic_params(imp).len == 0 {
					let methods = a.impl_methods(imp);
					for let mut mi usize = 0; mi < (methods.len cast usize); mi += 1 {
						let md front.aosoa.FnDeclId = .{ raw = a.span_get(methods, mi) };
						if md.is_null()
							|| a.fn_flag(md, front.aosoa.decl_flag.fn_decl.EXTERN)
							|| a.fn_flag(md, front.aosoa.decl_flag.fn_decl.MACRO)
							|| a.fn_flag(md, front.aosoa.decl_flag.fn_decl.CONST)
							|| a.fn_generic_params(md).len > 0
							|| a.fn_body(md).is_null() {
							continue;
						}
						let is_pub_method bool =
							a.fn_flag(md, front.aosoa.decl_flag.fn_decl.PUB)
							|| a.fn_flag(md, front.aosoa.decl_flag.fn_decl.EXPORT);
						for let mut ei usize = 0; ei < cg.sema.impl_methods.len; ei += 1 {
							let entry middle.sema.validation.ImplMethodEntry =
								cg.sema.impl_methods.data[ei];
							if entry.fn_decl.eq(md) && entry.target_ty.generic_args.len == 0 {
								let fs ?*mut back.codegen.expressions.FnSlot =
									back.codegen.expressions.find.function(cg, entry.sym.mangled);
								if fs != null {
									if is_pub_method {
										bind.llvm.core.set.linkage(
											&fs.fn_val,
											bind.llvm.Linkage.AvailableExternally
										);
									} else {
										bind.llvm.core.set.visibility(
											&fs.fn_val,
											bind.llvm.Visibility.Default
										);
										bind.llvm.core.set.linkage(
											&fs.fn_val,
											bind.llvm.Linkage.Internal
										);
									}
								}
							}
						}
					}
				}
			}
		}
	}

	/// Executes `imported_decls_internal`.
		pub fn internal(
		cg *mut back.codegen.expressions.CodegenState,
		decls front.aosoa.SpanU32,
		mod_path *front.aosoa.ValList<[]u8>
	) {
		let a *mut front.aosoa.AoSoAContext = cg.sema.aosoa;
		for let mut i usize = 0; i < (decls.len cast usize); i += 1 {
			let td front.aosoa.TopDeclId = .{ raw = a.span_get(decls, i) };
			if td.is_null() {
				continue;
			}
			let tk = a.top_kind(td);
			if tk == front.aosoa.TopKind.Mod && a.top_payload(td) != 0 {
				let md front.aosoa.ModDeclId = .{ raw = a.top_payload(td) };
				let mut child front.aosoa.ValList<[]u8> = front.aosoa.ValList<[]u8>.empty();
				if true {
					for let mut k usize = 0; k < mod_path.len; k += 1 {
						let _ = child.push(&cg.sema.aosoa.arena, mod_path.data[k]);
					}
				}
				let _ = child.push(&cg.sema.aosoa.arena, a.mod_name(md));
				imported_decls.internal(cg, a.mod_body(md), &child);
			} else if tk == front.aosoa.TopKind.Fn && a.top_payload(td) != 0 {
				let fd front.aosoa.FnDeclId = .{ raw = a.top_payload(td) };
				if !a.fn_flag(fd, front.aosoa.decl_flag.fn_decl.EXTERN)
					&& !a.fn_flag(fd, front.aosoa.decl_flag.fn_decl.MACRO)
					&& !a.fn_flag(fd, front.aosoa.decl_flag.fn_decl.CONST)
					&& a.fn_generic_params(fd).len == 0
					&& a.fn_body(fd).is_valid()
					&& !a.fn_flag(fd, front.aosoa.decl_flag.fn_decl.EXPORT) {
					let sym ?*middle.symbol.Symbol = cg.sema.lookup_fn_by_decl(mod_path, fd);
					let mangled []u8 = if sym != null {
						sym.mangled
					} else {
						in_mod.mangle_fn_name(a, fd, mod_path)
					};
					let fs ?*mut back.codegen.expressions.FnSlot =
						back.codegen.expressions.find.function(
						cg,
						mangled
					);
					if fs != null {
						bind.llvm.core.set.linkage(&fs.fn_val, bind.llvm.Linkage.Internal);
					}
				}
			} else if (tk == front.aosoa.TopKind.Var || tk == front.aosoa.TopKind.Const)
				&& a.top_payload(td) != 0 {
				let gd front.aosoa.GlobalDeclId = .{ raw = a.top_payload(td) };
				let gattrs = a.global_attrs(gd);
				if !a.global_flag(gd, front.aosoa.decl_flag.global.EXTERN)
					&& !a.global_flag(gd, front.aosoa.decl_flag.global.EXPORT) {
					let mangled []u8 = middle.symbol.mangle.symbol_name(
						a,
						mod_path,
						a.global_name(gd),
						gattrs
					);
					let gs ?*mut back.codegen.expressions.GlobalSlot =
						back.codegen.expressions.find.global(cg, mangled);
					if gs != null {
						bind.llvm.core.set.linkage(&gs.ptr, bind.llvm.Linkage.Internal);
					}
				}
			}
		}
	}
}

/// Executes `has_attr`.
pub fn has_attr(a *front.aosoa.AoSoAContext, attrs front.aosoa.SpanU32, name []u8) bool {
	for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
		let attr front.aosoa.AttrId = .{ raw = a.span_get(attrs, i) };
		if !a.attr_negated(attr) && std.str.eq(a.attr_name(attr), name) {
			return true;
		}
	}
	false
	}
}
