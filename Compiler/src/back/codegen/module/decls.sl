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

/// LLVM function attribute helpers.
pub mod apply {
	/// Function and global attribute application.
	pub mod fn_attr {
		/// Removes LLVM sanitizer enum attributes requested via `$!rt.sanitize(...)`.
		pub fn sanitize(
			a *front.aosoa.AoSoAContext,
			attrs front.aosoa.SpanU32,
			fn_val bind.llvm.core.Value
		) {
			if attrs.len == 0 || back.codegen.expressions.is_empty_ll.val(fn_val) {
				return;
			}
			for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
				let attr front.aosoa.AttrId = .{ raw = a.span_get(attrs, i) };
				if !a.attr_negated(attr) || !std.str.eq(a.attr_name(attr), "rt.sanitize") {
					continue;
				}
				if a.attr_arg_count(attr) != 1 || a.attr_arg_is_str(attr, 0) {
					continue;
				}
				let sel []u8 = a.attr_arg(attr, 0);
				let mut kind_id u32 = 0;
				if std.str.eq(sel, "address") {
					kind_id = bind.llvm.core.enum_attr_kind(c"sanitize_address", 16);
				} else if std.str.eq(sel, "memory") {
					kind_id = bind.llvm.core.enum_attr_kind(c"sanitize_memory", 15);
				} else if std.str.eq(sel, "thread") {
					kind_id = bind.llvm.core.enum_attr_kind(c"sanitize_thread", 15);
				}
				if kind_id != 0 {
					// LLVMAttributeFunctionIndex = ~0U (0xFFFFFFFF)
					bind.llvm.core.remove_fn_enum_attr_at_index(fn_val, 0xFFFFFFFF, kind_id);
				}
			}
		}

		/// Records `val` in `@llvm.used` when `$link.used` is present on `attrs`.
		pub fn used(
			cg *mut back.codegen.expressions.CodegenState,
			a *front.aosoa.AoSoAContext,
			attrs front.aosoa.SpanU32,
			val bind.llvm.core.Value
		) {
			if back.codegen.expressions.is_empty_ll.val(val)
				|| !middle.sema.validation.attr.has(a, attrs, "link.used") {
				return;
			}
			let _ = cg.used_globals.push(&cg.sema.aosoa.arena, val.handle);
		}

		/// Applies the LLVM `naked` function attribute when `$fn.naked` is present.
		pub fn naked(
			cg *mut back.codegen.expressions.CodegenState,
			a *front.aosoa.AoSoAContext,
			attrs front.aosoa.SpanU32,
			fn_val bind.llvm.core.Value
		) {
			if back.codegen.expressions.is_empty_ll.val(fn_val)
				|| !middle.sema.validation.attr.has(a, attrs, "fn.naked") {
				return;
			}
			let naked_k u32 = bind.llvm.core.enum_attr_kind(c"naked", 5);
			if naked_k != 0 {
				let naked_a *opaque = bind.llvm.core.create.attr.enum_kind(&cg.lc.ctx, naked_k, 0);
				bind.llvm.core.add.attr.fn_at_index(fn_val, (~(0 cast u32)), naked_a);
			}
		}

		/// Applies the LLVM `memory(none)` function attribute when `$fn.pure` is present.
		pub fn pure(
			cg *mut back.codegen.expressions.CodegenState,
			a *front.aosoa.AoSoAContext,
			attrs front.aosoa.SpanU32,
			fn_val bind.llvm.core.Value
		) {
			if back.codegen.expressions.is_empty_ll.val(fn_val)
				|| !middle.sema.validation.attr.has(a, attrs, "fn.pure") {
				return;
			}
			with_enum_val(cg, fn_val, (~(0 cast u32)), c"memory", 6, 0);
		}

		/// Applies LLVM `alwaysinline` or `noinline` when `$opt.inline` or `$!opt.inline` is set.
		pub fn inline_hint(
			cg *mut back.codegen.expressions.CodegenState,
			a *front.aosoa.AoSoAContext,
			attrs front.aosoa.SpanU32,
			fn_val bind.llvm.core.Value
		) {
			if back.codegen.expressions.is_empty_ll.val(fn_val) || attrs.len == 0 {
				return;
			}
			if middle.sema.validation.attr.has(a, attrs, "opt.inline") {
				enum_attr(cg, fn_val, (~(0 cast u32)), c"alwaysinline", 12);
			} else if middle.sema.validation.attr.has_negated(a, attrs, "opt.inline") {
				enum_attr(cg, fn_val, (~(0 cast u32)), c"noinline", 8);
			}
		}

		/// Applies LLVM's `captures(none)` attribute to parameter index `p_idx` (1-based).
		pub fn captures_none(
			cg *mut back.codegen.expressions.CodegenState,
			fn_val bind.llvm.core.Value,
			p_idx u32
		) {
			if !back.codegen.expressions.is_empty_ll.val(fn_val) {
				with_enum_val(cg, fn_val, p_idx, c"captures", 8, 0);
			}
		}

		fn with_enum_val(
			cg *mut back.codegen.expressions.CodegenState,
			fn_val bind.llvm.core.Value,
			idx u32,
			name [*]u8,
			len usize,
			val u64
		) {
			let k u32 = bind.llvm.core.enum_attr_kind(name, len);
			if k != 0 {
				let a *opaque = bind.llvm.core.create.attr.enum_kind(&cg.lc.ctx, k, val);
				bind.llvm.core.add.attr.fn_at_index(fn_val, idx, a);
			}
		}

		fn enum_attr(
			cg *mut back.codegen.expressions.CodegenState,
			fn_val bind.llvm.core.Value,
			idx u32,
			name [*]u8,
			len usize
		) {
			with_enum_val(cg, fn_val, idx, name, len, 0);
		}

		fn ptr_deref(
			cg *mut back.codegen.expressions.CodegenState,
			fn_val bind.llvm.core.Value,
			idx u32,
			ty ?*mut middle.types.StType
		) {
			let sz = back.codegen.types.ptr_deref_bytes(&cg.lc.td, ty);
			if sz == 0 {
				return;
			}
			if back.codegen.types.param_ty.is_nonnull_ptr(ty) {
				with_enum_val(cg, fn_val, idx, c"dereferenceable", 15, sz);
			} else {
				with_enum_val(cg, fn_val, idx, c"dereferenceable_or_null", 23, sz);
			}
		}

		fn storage_ptr(
			cg *mut back.codegen.expressions.CodegenState,
			fn_val bind.llvm.core.Value,
			idx u32,
			storage_ty bind.llvm.core.Type
		) {
			let sz = bind.llvm.target.data.abi.size(&cg.lc.td, storage_ty);
			if sz > 0 {
				with_enum_val(cg, fn_val, idx, c"dereferenceable", 15, sz);
			}
			let al = bind.llvm.target.data.abi.alignment(&cg.lc.td, storage_ty) cast u64;
			if al > 0 {
				with_enum_val(cg, fn_val, idx, c"align", 5, al);
			}
		}

		/// Executes `fn_abi_attrs`.
		pub fn abi(
			cg *mut back.codegen.expressions.CodegenState,
			fn_val bind.llvm.core.Value,
			fn_st *mut middle.types.StType
		) {
			let u *mut middle.types.StType = middle.types.underlying(fn_st);
			if u.kind != middle.types.TypeKind.Function {
				return;
			}
			let ret_u *mut middle.types.StType = middle.types.underlying(u.return_type());
			if ret_u.kind == middle.types.TypeKind.Never {
				enum_attr(cg, fn_val, (~(0 cast u32)), c"noreturn", 8);
			}
			if u.is_pure {
				let mem_k u32 = bind.llvm.core.enum_attr_kind(c"memory", 6);
				if mem_k != 0 {
					let mem_a *opaque = bind.llvm.core.create.attr.enum_kind(&cg.lc.ctx, mem_k, 0);
					bind.llvm.core.add.attr.fn_at_index(fn_val, (~(0 cast u32)), mem_a);
				} else {
					enum_attr(cg, fn_val, (~(0 cast u32)), c"readnone", 8);
				}
			}
			if u.fn_abi == middle.types.AbiKind.Stella {
				bind.llvm.core.set.call_conv.function(fn_val, 8);
				if back.codegen.types.param_ty.is_noundef(u.return_type()) {
					enum_attr(cg, fn_val, 0, c"noundef", 7);
				}
				if back.codegen.types.param_ty.is_nonnull_ptr(u.return_type()) {
					enum_attr(cg, fn_val, 0, c"nonnull", 7);
				}
				ptr_deref(cg, fn_val, 0, u.return_type());
				for let mut i usize = 0; i < u.fn_params.len; i += 1 {
					let p_st = u.fn_params.data[i];
					let p_idx = (i + 1) cast u32;
					if back.codegen.types.param_ty.is_noundef(p_st) {
						enum_attr(cg, fn_val, p_idx, c"noundef", 7);
					}
					if back.codegen.types.param_ty.is_nonnull_ptr(p_st) {
						enum_attr(cg, fn_val, p_idx, c"nonnull", 7);
					}
					ptr_deref(cg, fn_val, p_idx, p_st);
				}
				return;
			}
			if u.fn_abi == middle.types.AbiKind.C {
				let ret_abi back.codegen.types.CAbiArg = back.codegen.types.classify_c_abi(
					&cg.lc.ctx,
					&cg.lc.td,
					u.return_type(),
					true
				);
				let mut p_idx u32 = 1;
				if ret_abi.kind == back.codegen.types.CAbiKind.SRet {
					let sret_k u32 = bind.llvm.core.enum_attr_kind(c"sret", 4);
					let sret_a *opaque = bind.llvm.core.create.attr.ty(
						&cg.lc.ctx,
						sret_k,
						ret_abi.storage_ty
					);
					bind.llvm.core.add.attr.fn_at_index(fn_val, p_idx, sret_a);
					enum_attr(cg, fn_val, p_idx, c"noundef", 7);
					enum_attr(cg, fn_val, p_idx, c"nonnull", 7);
					enum_attr(cg, fn_val, p_idx, c"noalias", 7);
					enum_attr(cg, fn_val, p_idx, c"writable", 8);
					enum_attr(cg, fn_val, p_idx, c"captures", 8);
					storage_ptr(cg, fn_val, p_idx, ret_abi.storage_ty);
					p_idx += 1;
				} else if ret_abi.kind == back.codegen.types.CAbiKind.Direct {
					if back.codegen.types.param_ty.is_noundef(u.return_type()) {
						enum_attr(cg, fn_val, 0, c"noundef", 7);
					}
					if back.codegen.types.param_ty.is_nonnull_ptr(u.return_type()) {
						enum_attr(cg, fn_val, 0, c"nonnull", 7);
					}
					ptr_deref(cg, fn_val, 0, u.return_type());
					let ext = back.codegen.types.c_abi.ext_attr(&cg.lc.td, u.return_type());
					if ext != null {
						enum_attr(cg, fn_val, 0, ext, 7);
					}
				}
				for let mut i usize = 0; i < u.fn_params.len; i += 1 {
					let p_st *mut middle.types.StType = u.fn_params.data[i];
					let pa back.codegen.types.CAbiArg = back.codegen.types.classify_c_abi(
						&cg.lc.ctx,
						&cg.lc.td,
						p_st,
						false
					);
					if pa.kind == back.codegen.types.CAbiKind.ByVal {
						let byval_k u32 = bind.llvm.core.enum_attr_kind(c"byval", 5);
						let byval_a *opaque = bind.llvm.core.create.attr.ty(
							&cg.lc.ctx,
							byval_k,
							pa.storage_ty
						);
						bind.llvm.core.add.attr.fn_at_index(fn_val, p_idx, byval_a);
						enum_attr(cg, fn_val, p_idx, c"noundef", 7);
						enum_attr(cg, fn_val, p_idx, c"nonnull", 7);
						storage_ptr(cg, fn_val, p_idx, pa.storage_ty);
					} else if pa.kind == back.codegen.types.CAbiKind.Indirect {
						enum_attr(cg, fn_val, p_idx, c"noundef", 7);
						enum_attr(cg, fn_val, p_idx, c"nonnull", 7);
						storage_ptr(cg, fn_val, p_idx, pa.storage_ty);
					} else {
						if back.codegen.types.param_ty.is_noundef(p_st) {
							enum_attr(cg, fn_val, p_idx, c"noundef", 7);
						}
						if back.codegen.types.param_ty.is_nonnull_ptr(p_st) {
							enum_attr(cg, fn_val, p_idx, c"nonnull", 7);
						}
						ptr_deref(cg, fn_val, p_idx, p_st);
						let ext = back.codegen.types.c_abi.ext_attr(&cg.lc.td, p_st);
						if ext != null {
							enum_attr(cg, fn_val, p_idx, ext, 7);
						}
					}
					p_idx += 1;
				}
			}
		}
	}
}

/// Executes `find_attr_val`.
pub fn find_attr_val(
	a *front.aosoa.AoSoAContext,
	attrs front.aosoa.SpanU32,
	name []u8
) []u8 {
	for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
		let attr front.aosoa.AttrId = .{ raw = a.span_get(attrs, i) };
		if !a.attr_negated(attr) && std.str.eq(a.attr_name(attr), name)
			&& a.attr_arg_count(attr) > 0 {
			return a.attr_arg(attr, 0);
		}
	}
	""
}

/// Module-scoped function declaration helpers.
pub mod in_mod {
	/// Executes `mangle_fn_name`.
	pub fn mangle_fn_name(
		a *mut front.aosoa.AoSoAContext,
		fn_d front.aosoa.FnDeclId,
		mod_path ?*front.aosoa.ValList<[]u8>
	) []u8 {
		let fname []u8 = a.fn_name(fn_d);
		if a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXTERN) {
			return middle.symbol.mangle.extern_name(a, fname, a.fn_attrs(fn_d));
		}
		middle.symbol.mangle.symbol_name(a, mod_path, fname, a.fn_attrs(fn_d))
	}

	/// Executes `declare_fn`.
	pub fn declare_fn(
		cg *mut back.codegen.expressions.CodegenState,
		fn_d front.aosoa.FnDeclId,
		mod_path ?*front.aosoa.ValList<[]u8>
	) {
		let a *mut front.aosoa.AoSoAContext = cg.sema.aosoa;
		if fn_d.is_null() || a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.MACRO)
			|| a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.CONST)
			|| a.fn_generic_params(fn_d).len > 0 {
			return;
		}
		let fname []u8 = a.fn_name(fn_d);
		let mut sym ?*middle.symbol.Symbol = cg.sema.lookup_fn_by_decl(mod_path, fn_d);
		if sym == null {
			sym = cg.sema.scopes.lookup(fname);
		}
		let mangled []u8 = if sym != null {
			sym.mangled
		} else {
			mangle_fn_name(a, fn_d, mod_path)
		};
		if back.codegen.expressions.find.function(cg, mangled) != null {
			return;
		}
		let mut fn_st_opt ?*mut middle.types.StType = null;
		if sym != null {
			fn_st_opt = sym.ty;
		}
		let fn_st *mut middle.types.StType = if fn_st_opt != null {
			fn_st_opt
		} else {
			let mut ptypes front.aosoa.PtrList<middle.types.StType> =
				front.aosoa.PtrList<middle.types.StType>.empty();
			let fparams = a.fn_params(fn_d);
			for let mut i usize = 0; i < (fparams.len cast usize); i += 1 {
				let prm front.aosoa.ParamId = .{ raw = a.span_get(fparams, i) };
				let _ = ptypes.push(&cg.sema.aosoa.arena, cg.sema.resolve_type(a.param_ty(prm)));
			}
			let fret = a.fn_ret(fn_d);
			let rty *mut middle.types.StType = if fret.is_valid() {
				cg.sema.resolve_type(fret)
			} else {
				cg.sema.tx.unit_t
			};
			let built *mut middle.types.StType = cg.sema.tx.function_of(
				ptypes,
				rty,
				a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.VARIADIC),
				middle.types.AbiKind.Stella
			);
			ptypes.free_array();
			built
		};
		let fn_ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.fn_type(
			&cg.lc.ctx,
			&cg.lc.td,
			fn_st
		);
		let cname [*]mut u8 =
			back.codegen.expressions.cstr_from_slice(&cg.sema.aosoa.arena, mangled);
		let mut fn_val bind.llvm.core.Value = bind.llvm.core.add.function(
			&cg.lc.mod_ref,
			cname cast [*]u8,
			fn_ll_ty
		);
		apply.fn_attr.abi(cg, fn_val, fn_st);
		apply.fn_attr.sanitize(a, a.fn_attrs(fn_d), fn_val);
		apply.fn_attr.naked(cg, a, a.fn_attrs(fn_d), fn_val);
		apply.fn_attr.pure(cg, a, a.fn_attrs(fn_d), fn_val);
		apply.fn_attr.inline_hint(cg, a, a.fn_attrs(fn_d), fn_val);
		apply.fn_attr.used(cg, a, a.fn_attrs(fn_d), fn_val);
		let sec []u8 = find_attr_val(a, a.fn_attrs(fn_d), "link.section");
		if sec.len > 0 {
			let csec [*]mut u8 =
				back.codegen.expressions.cstr_from_slice(&cg.sema.aosoa.arena, sec);
			bind.llvm.core.set.section(&fn_val, csec);
		}
		let fs back.codegen.expressions.FnSlot = .{
			name = mangled,
			fn_val = fn_val,
			fn_ll_ty = fn_ll_ty,
			st_ty = fn_st
		};
		back.codegen.expressions.add.slot.function(cg, fs);
	}
}

/// Module-level declaration codegen.
pub mod emit {
	/// Executes `global_decl`.
	pub fn global_decl(
		cg *mut back.codegen.expressions.CodegenState,
		gd front.aosoa.GlobalDeclId
	) {
		if gd.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = cg.sema.aosoa;
		let gname []u8 = a.global_name(gd);
		let ginit = a.global_init(gd);
		let gattrs = a.global_attrs(gd);
		let is_pub = a.global_flag(gd, front.aosoa.decl_flag.global.PUB);
		let is_export = a.global_flag(gd, front.aosoa.decl_flag.global.EXPORT);
		let is_extern = a.global_flag(gd, front.aosoa.decl_flag.global.EXTERN);
		let is_const = a.global_flag(gd, front.aosoa.decl_flag.global.CONST);
		let sym ?*middle.symbol.Symbol = cg.sema.scopes.lookup(gname);
		if is_const && !is_export && !is_extern && sym != null && sym.has_const_value {
			return;
		}
		let mut sym_ty ?*mut middle.types.StType = null;
		if sym != null {
			sym_ty = sym.ty;
		}
		let st_ty *mut middle.types.StType = if sym_ty != null {
			sym_ty
		} else {
			cg.sema.resolve_type(a.global_ty(gd))
		};
		let mangled []u8 = if sym != null {
			sym.mangled
		} else if !is_pub && !is_export && !is_extern {
			middle.symbol.mangle.private_global(
				&cg.sema.aosoa.arena,
				gname,
				a.global_loc(gd).file
			)
		} else {
			gname
		};
		let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
			&cg.lc.ctx,
			&cg.lc.td,
			st_ty
		);
		let cname [*]mut u8 =
			back.codegen.expressions.cstr_from_slice(&cg.sema.aosoa.arena, mangled);
		let mut gv bind.llvm.core.Value = bind.llvm.core.add.global(
			&cg.lc.mod_ref,
			ll_ty,
			cname cast [*]u8
		);
		if !is_extern {
			let mut init_val bind.llvm.core.Value = bind.llvm.core.constant.null_value(ll_ty);
			let mut has_sym_const = false;
			if sym != null {
				has_sym_const = sym.has_const_value;
			}
			if sym != null && has_sym_const {
				if sym.const_value_is_float {
					init_val = bind.llvm.core.constant.real(ll_ty, sym.const_flt_val);
				} else if st_ty.kind == middle.types.TypeKind.Bool {
					init_val = bind.llvm.core.constant.integer(
						ll_ty,
						if sym.const_bool_val { (1 cast u64) } else { (0 cast u64) },
						false
					);
				} else {
					let is_signed bool = middle.types.underlying(st_ty).kind
						== middle.types.TypeKind.SInt;
					init_val = bind.llvm.core.constant.integer(ll_ty, sym.const_int_val, is_signed);
				}
			} else if ginit.is_valid() && a.expr_kind(ginit) == front.aosoa.ExprKind.IntLit {
				let is_signed bool = middle.types.underlying(st_ty).kind
					== middle.types.TypeKind.SInt;
				init_val = bind.llvm.core.constant.integer(ll_ty, a.expr_int_val(ginit), is_signed);
			} else if ginit.is_valid() && a.expr_kind(ginit) == front.aosoa.ExprKind.FloatLit {
				init_val = bind.llvm.core.constant.real(ll_ty, a.expr_flt_val(ginit));
			} else if ginit.is_valid() && a.expr_kind(ginit) == front.aosoa.ExprKind.BoolLit {
				init_val = bind.llvm.core.constant.integer(
					ll_ty,
					if a.expr_bool_val(ginit) { (1 cast u64) } else { (0 cast u64) },
					false
				);
			} else if ginit.is_valid()
				&& (a.expr_kind(ginit) == front.aosoa.ExprKind.StringLit
				|| a.expr_kind(ginit) == front.aosoa.ExprKind.SrcEmbed
				|| a.expr_kind(ginit) == front.aosoa.ExprKind.Stringify) {
				let s []u8 = a.expr_str_val(ginit);
				let st_u *mut middle.types.StType = middle.types.underlying(st_ty);
				if st_u.kind == middle.types.TypeKind.Array {
					init_val = bind.llvm.core.constant.string(
						&cg.lc.ctx,
						if s.len > 0 { s.ptr } else { c"" },
						s.len,
						!a.expr_flag(ginit, front.aosoa.expr_flag.is_kind.CSTRING)
					);
				} else {
					let arr_sz = (s.len + 1) cast u64;
					let arr_ty bind.llvm.core.Type = bind.llvm.core.type.array(
						bind.llvm.core.type.int8(&cg.lc.ctx),
						arr_sz
					);
					let mut gstr bind.llvm.core.Value = bind.llvm.core.add.global(
						&cg.lc.mod_ref,
						arr_ty,
						c".gstr"
					);
					let cstr_val bind.llvm.core.Value = bind.llvm.core.constant.string(
						&cg.lc.ctx,
						if s.len > 0 { s.ptr } else { c"" },
						s.len,
						false
					);
					bind.llvm.core.set.initializer(&gstr, cstr_val);
					bind.llvm.core.set.global_constant(&gstr, true);
					bind.llvm.core.set.linkage(&gstr, bind.llvm.Linkage.Private);
					if st_u.kind == middle.types.TypeKind.Pointer {
						init_val = gstr;
					} else if st_u.kind == middle.types.TypeKind.Slice {
						let len_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							cg.sema.tx.usize_t
						);
						let len_v bind.llvm.core.Value = bind.llvm.core.constant.integer(
							len_ll,
							s.len cast u64,
							false
						);
						let mut elems [2]*opaque;
						elems[0] = gstr.handle;
						elems[1] = len_v.handle;
						init_val = bind.llvm.core.constant.composite.record(
							&cg.lc.ctx,
							&elems[0],
							2,
							false
						);
					}
				}
			} else if ginit.is_valid() {
				let cv = eval_global_init_const(cg, ginit, st_ty);
				if !back.codegen.expressions.is_empty_ll.val(cv) {
					init_val = cv;
				} else if is_const {
					front.log.report(
						cg.sema.diag,
						front.log.Level.Error,
						a.expr_loc(ginit),
						"const initializer is not a compile-time constant",
						front.log.DiagCode.InvalidConstant
					);
				}
			}
			bind.llvm.core.set.initializer(&gv, init_val);
		}
		if is_const {
			bind.llvm.core.set.global_constant(&gv, true);
		}
		if a.global_flag(gd, front.aosoa.decl_flag.global.THREAD_LOCAL) {
			bind.llvm.core.set.tls.enable(&gv, true);
			bind.llvm.core.set.tls.mode(&gv, bind.llvm.ThreadLocalMode.InitialExec);
		}
		back.codegen.expressions.apply_type_align(cg, &gv, st_ty, ll_ty);
		if !is_export && !is_extern {
			if !cg.separate_tu || !is_pub {
				bind.llvm.core.set.linkage(&gv, bind.llvm.Linkage.Internal);
			} else {
				bind.llvm.core.set.visibility(&gv, bind.llvm.Visibility.Hidden);
			}
		}
		let sec []u8 = find_attr_val(a, gattrs, "link.section");
		if sec.len > 0 {
			let csec [*]mut u8 =
				back.codegen.expressions.cstr_from_slice(&cg.sema.aosoa.arena, sec);
			bind.llvm.core.set.section(&gv, csec);
		}
		apply.fn_attr.used(cg, a, gattrs, gv);
		let gs back.codegen.expressions.GlobalSlot = .{
			name = mangled,
			ptr = gv,
			st_ty = st_ty,
			ll_ty = ll_ty
		};
		back.codegen.expressions.add.slot.global(cg, gs);
	}

	/// Executes `fn_body_in_mod`.
	pub fn fn_body_in_mod(
		cg *mut back.codegen.expressions.CodegenState,
		fn_d front.aosoa.FnDeclId,
		mod_path ?*front.aosoa.ValList<[]u8>
	) {
		let a *mut front.aosoa.AoSoAContext = cg.sema.aosoa;
		if fn_d.is_null() || a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXTERN)
			|| a.fn_body(fn_d).is_null() || a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.MACRO)
			|| a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.CONST)
			|| a.fn_generic_params(fn_d).len > 0 {
			return;
		}
		let fname []u8 = a.fn_name(fn_d);
		let sym ?*middle.symbol.Symbol = cg.sema.lookup_fn_by_decl(mod_path, fn_d);
		let mangled []u8 = if sym != null {
			sym.mangled
		} else {
			in_mod.mangle_fn_name(a, fn_d, mod_path)
		};
		let fs ?*mut back.codegen.expressions.FnSlot = back.codegen.expressions.find.function(
			cg,
			mangled
		);
		if fs == null {
			return;
		}
		if bind.llvm.core.inspect.bb_count(&fs.fn_val) > 0 {
			return;
		}
		if !a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXPORT)
			&& !a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXTERN) {
			if !a.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.PUB) {
				bind.llvm.core.set.linkage(&fs.fn_val, bind.llvm.Linkage.Internal);
			} else {
				bind.llvm.core.set.visibility(&fs.fn_val, bind.llvm.Visibility.Hidden);
			}
		}
		cg.current_fn = fs.fn_val;
		cg.current_fn_abi = fs.st_ty.fn_abi;
		cg.current_fn_ret = fs.st_ty.return_type();
		cg.locals.len = 0;
		cg.defers.len = 0;
		cg.loop_stack.len = 0;
		cg.scope_depth = 1;

		let entry_bb *opaque = bind.llvm.core.basic_block.append(&cg.lc.ctx, fs.fn_val, c"entry");
		bind.llvm.ir.position.at_end(&cg.lc.builder, entry_bb);

		let is_naked bool = middle.sema.validation.attr.has(a, a.fn_attrs(fn_d), "fn.naked");
		if !is_naked {
			let fparams = a.fn_params(fn_d);
			for let mut i usize = 0; i < (fparams.len cast usize); i += 1 {
				let prm front.aosoa.ParamId = .{ raw = a.span_get(fparams, i) };
				let pname []u8 = a.param_name(prm);
				let pst *mut middle.types.StType = if i < fs.st_ty.fn_params.len {
					fs.st_ty.fn_params.data[i]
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
					i cast u32,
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
			}
		}

		back.codegen.statements.emit.fn_body(cg, a.fn_body(fn_d), is_naked);
		cg.locals.len = 0;
		cg.defers.len = 0;
		cg.scope_depth = 0;
	}
}
