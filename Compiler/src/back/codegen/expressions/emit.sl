mod back.codegen.expressions;
import "back/codegen/types.sl";
import "back/llvm_ctx.sl";
import "front/aosoa.sl";
import "front/token.sl";
import "llvm/core.sl";
import "llvm/ir.sl";
import "llvm/llvm.sl";
import "llvm/target.sl";
import "middle/sema/generics.sl";
import "middle/sema/validation.sl";
import "middle/symbol.sl";
import "middle/types.sl";
import "std/mem.sl";
import "std/str.sl";

/// Expression codegen helpers.
pub mod emit {
	/// Helper `macro_argument`.
	pub fn macro_argument(
		cg *mut CodegenState,
		frame *MacroFrame,
		index usize,
		expected ?*mut middle.types.StType
	) bind.llvm.core.Value {
		let a *front.aosoa.AoSoAContext = cg.sema.aosoa;
		let arg front.aosoa.ExprId = .{ raw = a.span_get(frame.args, index) };
		let saved_locals = cg.locals;
		let saved_substitutions front.aosoa.ValList<middle.sema.generics.GenericSubstEntry> =
			cg.sema.generic_subst;
		let saved_frame ?*MacroFrame = cg.macro_frame;

		// A push during argument emission must preserve slots hidden by this view.
		cg.locals.len = frame.caller_locals;
		cg.locals.cap = frame.caller_locals;
		cg.sema.generic_subst.len = frame.caller_substitutions;
		cg.sema.generic_subst.cap = frame.caller_substitutions;
		cg.macro_frame = frame.parent;
		let value = expr(cg, arg, expected);

		cg.macro_frame = saved_frame;
		cg.sema.generic_subst = saved_substitutions;
		cg.locals = saved_locals;
		value
	}

	/// Helper `string_slice`.
	pub fn string_slice(cg *mut CodegenState, sval []u8) bind.llvm.core.Value {
		let ptr_val = emit_global_string(cg, sval);
		let slice_st *mut middle.types.StType = cg.sema.tx.slice(
			cg.sema.tx.uint(8),
			false,
			false
		);
		let slice_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
			&cg.lc.ctx,
			&cg.lc.td,
			slice_st
		);
		let len_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
			&cg.lc.ctx,
			&cg.lc.td,
			cg.sema.tx.usize_t
		);
		let len_val bind.llvm.core.Value = bind.llvm.core.constant.integer(
			len_ll,
			sval.len cast u64,
			false
		);
		let mut agg = bind.llvm.core.constant.undef(slice_ll);
		agg = bind.llvm.ir.insert.value(&cg.lc.builder, agg, ptr_val, 0, c"s0");
		agg = bind.llvm.ir.insert.value(&cg.lc.builder, agg, len_val, 1, c"s1");
		agg
	}

	/// Helper `unit_enum`.
	pub fn unit_enum(
		cg *mut CodegenState,
		ty *mut middle.types.StType,
		index usize
	) bind.llvm.core.Value {
		let ll_ty = back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, ty);
		if !ty.is_tagged_enum {
			return bind.llvm.core.constant.integer(ll_ty, ty.enum_values.data[index], false);
		}
		let zero bind.llvm.core.Value = bind.llvm.core.constant.null_value(ll_ty);
		let ptr_bytes = bind.llvm.target.data.pointer_size(&cg.lc.td) cast usize;
		let ni = middle.types.enum_layout.niche_info(ty, ptr_bytes);
		if !ni.is_niche_packed {
			let tag_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
				&cg.lc.ctx,
				&cg.lc.td,
				ty.base_type()
			);
			let tag bind.llvm.core.Value =
				bind.llvm.core.constant.integer(tag_ll, ty.enum_values.data[index], false);
			return bind.llvm.ir.insert.value(&cg.lc.builder, zero, tag, 0, c"ev");
		}
		let niche = middle.types.enum_layout.unit_niche_value(ty, ni, index);
		if niche == 0 {
			return zero;
		}
		let slot bind.llvm.core.Value = alloca_in_entry(cg, ll_ty, c"evutmp");
		let _ = bind.llvm.ir.store(&cg.lc.builder, zero, slot);
		let ptr = enum_niche_ptr(cg, ty, ni, slot);
		let niche_ty bind.llvm.core.Type = bind.llvm.core.type.integer(
			&cg.lc.ctx,
			(ni.niche.width_bytes * 8) cast u32
		);
		let value = bind.llvm.core.constant.integer(niche_ty, niche, false);
		let store = bind.llvm.ir.store(&cg.lc.builder, value, ptr);
		bind.llvm.core.set.alignment(&store, 1);
		bind.llvm.ir.load(&cg.lc.builder, ll_ty, slot, c"evu")
	}

	/// Extracts the discriminant tag of a tagged enum (supports general niche packing).
	pub fn tagged_enum_tag(
		cg *mut CodegenState,
		eu *mut middle.types.StType,
		scr_ll_ty bind.llvm.core.Type,
		scr_ptr bind.llvm.core.Value,
		scr_val bind.llvm.core.Value,
		scr_is_ptr bool,
		tag_ll bind.llvm.core.Type
	) bind.llvm.core.Value {
		let ptr_bytes = bind.llvm.target.data.pointer_size(&cg.lc.td) cast usize;
		let ni = middle.types.enum_layout.niche_info(eu, ptr_bytes);
		if !ni.is_niche_packed {
			if scr_is_ptr {
				let tag_ptr bind.llvm.core.Value = bind.llvm.ir.struct_gep(
					&cg.lc.builder,
					scr_ll_ty,
					scr_ptr,
					0,
					c"mtagp"
				);
				return bind.llvm.ir.load(&cg.lc.builder, tag_ll, tag_ptr, c"mtag");
			}
			return bind.llvm.ir.extract_value(&cg.lc.builder, scr_val, 0, c"mtag");
		}
		let niche_ptr = enum_niche_ptr(cg, eu, ni, scr_ptr);
		let niche_int_ty bind.llvm.core.Type = bind.llvm.core.type.integer(
			&cg.lc.ctx,
			(ni.niche.width_bytes * 8) cast u32
		);
		let niche_val bind.llvm.core.Value = bind.llvm.ir.load(
			&cg.lc.builder,
			niche_int_ty,
			niche_ptr,
			c"nval"
		);
		bind.llvm.core.set.alignment(&niche_val, 1);
		let mut res bind.llvm.core.Value = bind.llvm.core.constant.integer(
			tag_ll,
			eu.enum_values.data[ni.payload_variant],
			false
		);
		let mut ord u64 = 0;
		for let mut i usize = 0; i < eu.enum_variants.len; i += 1 {
			if eu.enum_variants.data[i].field_types.len == 0 {
				let n_const bind.llvm.core.Value = bind.llvm.core.constant.integer(
					niche_int_ty,
					ni.niche.invalid_val + ord,
					false
				);
				let is_u bind.llvm.core.Value = bind.llvm.ir.compare.integer(
					&cg.lc.builder,
					bind.llvm.IntPredicate.Equal,
					niche_val,
					n_const,
					c"nisu"
				);
				let u_tag bind.llvm.core.Value = bind.llvm.core.constant.integer(
					tag_ll,
					eu.enum_values.data[i],
					false
				);
				res = bind.llvm.ir.select(&cg.lc.builder, is_u, u_tag, res, c"ntag");
				ord += 1;
			}
		}
		res
	}

	/// Helper `atomic_builtin`.
	pub fn atomic_builtin(
		cg *mut CodegenState,
		e front.aosoa.ExprId,
		ek front.aosoa.ExprKind
	) bind.llvm.core.Value {
		let a = cg.sema.aosoa;
		let ord = llvm_atomic_ordering(a.expr_atomic_ord(e));
		if ek == front.aosoa.ExprKind.AtomicFence {
			let _ = bind.llvm.ir.fence(&cg.lc.builder, ord, false, c"");
			return empty_ll.val();
		}

		let args = a.expr_args(e);
		let ptr_expr front.aosoa.ExprId = .{ raw = a.span_get(args, 0) };
		let ptr_ty *mut middle.types.StType = expr_type(cg, ptr_expr, null);
		let ptr_u *mut middle.types.StType = middle.types.underlying(ptr_ty);
		let ptr_val = expr(cg, ptr_expr, ptr_ty);
		let elem_ty *mut middle.types.StType = ptr_u.base_type();
		let elem_u *mut middle.types.StType = middle.types.underlying(elem_ty);
		let elem_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
			&cg.lc.ctx,
			&cg.lc.td,
			elem_ty
		);
		let is_bool = elem_u.kind == middle.types.TypeKind.Bool;
		let is_ptr = elem_u.kind == middle.types.TypeKind.Pointer;
		let usize_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
			&cg.lc.ctx,
			&cg.lc.td,
			cg.sema.tx.usize_t
		);
		let mem_ll bind.llvm.core.Type = if is_bool {
			bind.llvm.core.type.int8(&cg.lc.ctx)
		} else {
			elem_ll
		};
		let mut align_bytes = bind.llvm.target.data.abi.alignment(&cg.lc.td, mem_ll);
		if align_bytes == 0 {
			align_bytes = 1;
		}

		if ek == front.aosoa.ExprKind.AtomicLoad {
			let mut ld bind.llvm.core.Value = bind.llvm.ir.load(
				&cg.lc.builder,
				mem_ll,
				ptr_val,
				c"at.ld"
			);
			bind.llvm.ir.set.ordering(ld, ord);
			bind.llvm.core.set.alignment(&ld, align_bytes);
			if is_bool {
				return bind.llvm.ir.trunc(&cg.lc.builder, ld, elem_ll, c"at.b");
			}
			return ld;
		}

		let val_expr front.aosoa.ExprId = .{ raw = a.span_get(args, 1) };
		let mut val_ll = expr(cg, val_expr, elem_ty);
		if is_bool {
			val_ll = bind.llvm.ir.zext(&cg.lc.builder, val_ll, mem_ll, c"at.z");
		}

		if ek == front.aosoa.ExprKind.AtomicStore {
			let mut st = bind.llvm.ir.store(&cg.lc.builder, val_ll, ptr_val);
			bind.llvm.ir.set.ordering(st, ord);
			bind.llvm.core.set.alignment(&st, align_bytes);
			return empty_ll.val();
		}

		if ek == front.aosoa.ExprKind.AtomicCas || ek == front.aosoa.ExprKind.AtomicCasWeak {
			let des_expr front.aosoa.ExprId = .{ raw = a.span_get(args, 2) };
			let mut des_ll = expr(cg, des_expr, elem_ty);
			if is_bool {
				des_ll = bind.llvm.ir.zext(&cg.lc.builder, des_ll, mem_ll, c"at.dz");
			}
			let fail_ord bind.llvm.AtomicOrdering = llvm_atomic_ordering(
				a.expr_atomic_fail_ord(e)
			);
			let mut cx bind.llvm.core.Value = bind.llvm.ir.atomic.cmpxchg(
				&cg.lc.builder,
				ptr_val,
				val_ll,
				des_ll,
				ord,
				fail_ord,
				false
			);
			if ek == front.aosoa.ExprKind.AtomicCasWeak {
				bind.llvm.ir.set.weak(cx, true);
			}
			bind.llvm.core.set.alignment(&cx, align_bytes);
			return bind.llvm.ir.extract_value(&cg.lc.builder, cx, 1, c"at.ok");
		}

		let bin_op bind.llvm.AtomicRMWBinOp = match ek {
			.AtomicSwap => bind.llvm.AtomicRMWBinOp.Xchg,
			.AtomicFetchAdd => bind.llvm.AtomicRMWBinOp.Add,
			.AtomicFetchSub => bind.llvm.AtomicRMWBinOp.Sub,
			.AtomicFetchAnd => bind.llvm.AtomicRMWBinOp.And,
			.AtomicFetchOr => bind.llvm.AtomicRMWBinOp.Or,
			.AtomicFetchXor => bind.llvm.AtomicRMWBinOp.Xor,
			_ => bind.llvm.AtomicRMWBinOp.Xchg
		};
		if is_ptr {
			val_ll = bind.llvm.ir.ptrtoint(&cg.lc.builder, val_ll, usize_ll, c"at.pi");
		}
		let mut rmw bind.llvm.core.Value = bind.llvm.ir.atomic.rmw(
			&cg.lc.builder,
			bin_op,
			ptr_val,
			val_ll,
			ord,
			false
		);
		bind.llvm.core.set.alignment(&rmw, align_bytes);
		if is_ptr {
			return bind.llvm.ir.inttoptr(&cg.lc.builder, rmw, elem_ll, c"at.ip");
		}
		if is_bool {
			return bind.llvm.ir.trunc(&cg.lc.builder, rmw, elem_ll, c"at.b");
		}
		rmw
	}

	fn bind_param_for_defaults(
		cg *mut CodegenState,
		fn_d front.aosoa.FnDeclId,
		param_idx usize,
		val bind.llvm.core.Value,
		pty ?*mut middle.types.StType
	) {
		if fn_d.is_null() || pty == null || is_empty_ll.val(val) {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = cg.sema.aosoa;
		let params = a.fn_params(fn_d);
		if param_idx >= (params.len cast usize) {
			return;
		}
		let prm front.aosoa.ParamId = .{ raw = a.span_get(params, param_idx) };
		let pname []u8 = a.param_name(prm);
		if pname.len == 0 || std.str.eq(pname, "_") {
			return;
		}
		let pll bind.llvm.core.Type =
			back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, pty);
		let cname [*]mut u8 = cstr_from_slice(&a.arena, pname);
		let slot bind.llvm.core.Value = alloca_in_entry(cg, pll, cname cast [*]u8);
		let _ = bind.llvm.ir.store(&cg.lc.builder, val, slot);
		let ls LocalSlot = .{
			name = pname,
			ptr = slot,
			st_ty = pty,
			ll_ty = pll,
			scope_depth = cg.scope_depth,
			has_lifetime = false
		};
		let _ = cg.locals.push(&a.arena, ls);
	}

	/// Emits LLVM IR for an expression node.
	pub fn expr(
		cg *mut CodegenState,
		e front.aosoa.ExprId,
		expected ?*mut middle.types.StType
	) bind.llvm.core.Value {
		if e.is_null() {
			return empty_ll.val();
		}
		let a *front.aosoa.AoSoAContext = cg.sema.aosoa;
		let ek = a.expr_kind(e);
		let lhs = a.expr_lhs(e);
		let rhs = a.expr_rhs(e);
		let is_safe = a.expr_flag(e, front.aosoa.expr_flag.PROVEN_SAFE);
		match ek {
			.IntLit => {
				let ty *mut middle.types.StType = expr_type(cg, e, expected);
				let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					ty
				);
				let tu *mut middle.types.StType = middle.types.underlying(ty);
				if tu.kind == middle.types.TypeKind.Float {
					return bind.llvm.core.constant.real(ll_ty, a.expr_int_val(e) cast f64);
				}
				let is_signed = tu.kind == middle.types.TypeKind.SInt;
				return bind.llvm.core.constant.integer(ll_ty, a.expr_int_val(e), is_signed);
			}
			.FloatLit => {
				let ty *mut middle.types.StType = expr_type(cg, e, expected);
				let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					ty
				);
				return bind.llvm.core.constant.real(ll_ty, a.expr_flt_val(e));
			}
			.FlagRef => {
				let ty = bind.llvm.core.type.int1(&cg.lc.ctx);
				let enabled = a.expr_flag(e, front.aosoa.expr_flag.DEFINED);
				return bind.llvm.core.constant.integer(ty, enabled cast u64, false);
			}
			.BoolLit => {
				let ll_ty = bind.llvm.core.type.int1(&cg.lc.ctx);
				return bind.llvm.core.constant.integer(
					ll_ty,
					if a.expr_bool_val(e) { (1 cast u64) } else { (0 cast u64) },
					false
				);
			}
			.CharLit => {
				let ll_ty = bind.llvm.core.type.int8(&cg.lc.ctx);
				return bind.llvm.core.constant.integer(ll_ty, a.expr_char_val(e) cast u64, false);
			}
			.StringLit | .SrcEmbed => {
				let sty ?*opaque = a.expr_sema_ty(e);
				let mut exp_ty ?*mut middle.types.StType = null;
				if expected != null {
					exp_ty = expected;
				} else if sty != null {
					exp_ty = (sty mutcast) cast *mut middle.types.StType;
				}
				if exp_ty != null {
					let exp_u *mut middle.types.StType = middle.types.underlying(exp_ty);
					if exp_u.kind == middle.types.TypeKind.Array {
						let sval []u8 = a.expr_str_val(e);
						let arr_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							exp_u
						);
						let i8_t = bind.llvm.core.type.int8(&cg.lc.ctx);
						let mut agg bind.llvm.core.Value =
							bind.llvm.core.constant.null_value(arr_ll);
						let copy_len usize = if sval.len < exp_u.array_len {
							sval.len
						} else {
							exp_u.array_len
						};
						for let mut i usize = 0; i < copy_len; i += 1 {
							let ch bind.llvm.core.Value = bind.llvm.core.constant.integer(
								i8_t,
								sval.ptr[i] cast u64,
								false
							);
							agg = bind.llvm.ir.insert.value(
								&cg.lc.builder,
								agg,
								ch,
								i cast u32,
								c"sch"
							);
						}
						return agg;
					}
				}
				let sval []u8 = a.expr_str_val(e);
				if a.expr_flag(e, front.aosoa.expr_flag.is_kind.CSTRING) {
					return emit_global_string(cg, sval);
				}
				return string_slice(cg, sval);
			}
			.SrcFile | .SrcFn | .Stringify => {
				return string_slice(cg, a.expr_str_val(e));
			}
			.SrcLine | .SrcColumn => {
				let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx, &cg.lc.td, cg.sema.tx.usize_t
				);
				return bind.llvm.core.constant.integer(ll_ty, a.expr_int_val(e), false);
			}
			.NullLit => {
				let ty *mut middle.types.StType = if expected != null {
					expected
				} else {
					cg.sema.tx.pointer(cg.sema.tx.opaque_t, false, false)
				};
				return bind.llvm.core.constant.null_value(
					back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, ty)
				);
			}
			.Ident => {
				let p = a.expr_path(e);
				if p.len == 1 {
					let ct_name []u8 = a.str(.{ raw = a.span_get(p, 0) });
					let resolved ?*opaque = a.expr_sema_sym(e);
					if resolved != null {
						let sym = resolved cast *middle.symbol.Symbol;
						if sym.is_expansion_binding {
							if sym.const_value_is_str {
								return string_slice(cg, sym.comptime_str_val);
							}
							let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
								&cg.lc.ctx, &cg.lc.td, expr_type(cg, e, expected)
							);
							if sym.const_value_is_float {
								return bind.llvm.core.constant.real(ll_ty, sym.const_flt_val);
							}
							return bind.llvm.core.constant.integer(ll_ty, sym.const_int_val, false);
						}
					}
					let loc_slot ?*mut LocalSlot = find.local(cg, ct_name);
					if loc_slot != null {
						let cname [*]mut u8 = cstr_from_slice(&cg.sema.aosoa.arena, loc_slot.name);
						let lv bind.llvm.core.Value = bind.llvm.ir.load(
							&cg.lc.builder,
							loc_slot.ll_ty,
							loc_slot.ptr,
							cname cast [*]u8
						);
						apply_load_attrs(cg, loc_slot.st_ty, lv);
						return lv;
					}
				}
				let ssym ?*opaque = a.expr_sema_sym(e);
				if ssym != null {
					let sym = ssym cast *middle.symbol.Symbol;
					if sym.kind == middle.symbol.SymKind.Fn {
						if sym.fn_decl.is_valid()
							&& a.fn_flag(sym.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO) {
							return empty_ll.val();
						}
						let fn_slot ?*mut FnSlot = find.function(cg, sym.mangled);
						if fn_slot != null {
							return fn_slot.fn_val;
						}
					} else if sym.kind == middle.symbol.SymKind.Const && sym.has_const_value {
						if sym.const_value_is_str {
							return string_slice(cg, sym.comptime_str_val);
						}
						let cty ?*mut middle.types.StType = sym.ty;
						if cty == null {
							return empty_ll.val();
						}
						let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							cty
						);
						if sym.const_value_is_float {
							return bind.llvm.core.constant.real(ll_ty, sym.const_flt_val);
						}
						return bind.llvm.core.constant.integer(ll_ty, sym.const_int_val, false);
					} else if sym.kind == middle.symbol.SymKind.Var || sym.kind
						== middle.symbol.SymKind.Const {
						let glob_slot ?*mut GlobalSlot = find.global(cg, sym.mangled);
						if glob_slot != null {
							let ld = bind.llvm.ir.load(
								&cg.lc.builder,
								glob_slot.ll_ty,
								glob_slot.ptr,
								c"gld"
							);
							apply_load_attrs(cg, glob_slot.st_ty, ld);
							return ld;
						}
					}
				}
				if p.len == 1 {
					let name []u8 = a.str(.{ raw = a.span_get(p, 0) });
					let glob_slot ?*mut GlobalSlot = find.global(cg, name);
					if glob_slot != null {
						return bind.llvm.ir.load(
							&cg.lc.builder,
							glob_slot.ll_ty,
							glob_slot.ptr,
							c"gld"
						);
					}
					let fn_slot ?*mut FnSlot = find.function(cg, name);
					if fn_slot != null {
						return fn_slot.fn_val;
					}
				}
				return empty_ll.val();
			}
			.EnumMember => {
				let sty ?*opaque = a.expr_sema_ty(e);
				let mut ety ?*mut middle.types.StType = null;
				if expected != null {
					ety = expected;
				} else if sty != null {
					ety = (sty mutcast) cast *mut middle.types.StType;
				}
				if ety != null {
					let u *mut middle.types.StType = middle.types.underlying(ety);
					if u.kind == middle.types.TypeKind.Enum {
						let idx = middle.types.field_index(u, a.expr_member(e));
						if idx >= 0 {
							return unit_enum(cg, u, idx cast usize);
						}
					}
				}
				return empty_ll.val();
			}
			.AddrOf => {
				let ptr = lvalue.emit(cg, lhs, null);
				if !is_empty_ll.val(ptr) {
					return ptr;
				}
				let ty *mut middle.types.StType = expr_type(cg, lhs, null);
				let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					ty
				);
				let val = expr(cg, lhs, ty);
				let slot = alloca_in_entry(cg, ll_ty, c"rval_tmp", ty);
				let _ = bind.llvm.ir.store(&cg.lc.builder, val, slot);
				return slot;
			}
			.Deref => {
				let ptr_ty *mut middle.types.StType = expr_type(cg, lhs, null);
				let ptr_val = expr(cg, lhs, ptr_ty);
				let u *mut middle.types.StType = middle.types.underlying(ptr_ty);
				let elem_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					u.base_type()
				);
				let ld bind.llvm.core.Value = bind.llvm.ir.load(
					&cg.lc.builder,
					elem_ll,
					ptr_val,
					c"deref"
				);
				apply_access_attrs(cg, e, ld);
				apply_load_attrs(cg, u.base_type(), ld);
				return ld;
			}
			.Unary => {
				let ty *mut middle.types.StType = expr_type(cg, rhs, expected);
				let v = expr(cg, rhs, ty);
				let u *mut middle.types.StType = middle.types.underlying(ty);
				let uop []u8 = a.expr_unary_op(e);
				if std.str.eq(uop, "!") {
					return bind.llvm.ir.not_val(&cg.lc.builder, v, c"lnot");
				}
				if std.str.eq(uop, "~") {
					return bind.llvm.ir.not_val(&cg.lc.builder, v, c"bnot");
				}
				if u.kind == middle.types.TypeKind.Float {
					return bind.llvm.ir.fneg(&cg.lc.builder, v, c"fneg");
				}
				if cg.rt_bounds_check && !is_safe
					&& u.kind == middle.types.TypeKind.SInt && u.width > 0 {
					return checked.neg(
						cg,
						u.width,
						back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, u),
						v
					);
				}
				return bind.llvm.ir.neg(&cg.lc.builder, v, c"neg");
			}
			.Binary => {
				let op = a.expr_op(e);
				let opv = a.expr_op_variant(e);
				let lt *mut middle.types.StType = expr_type(cg, lhs, expected);
				let u *mut middle.types.StType = middle.types.underlying(lt);
				if u.kind == middle.types.TypeKind.Pointer
					&& (op == .Add || op == .Sub) {
					let lv = expr(cg, lhs, lt);
					let rt *mut middle.types.StType = expr_type(cg, rhs, cg.sema.tx.usize_t);
					let ru *mut middle.types.StType = middle.types.underlying(rt);
					if ru.kind == middle.types.TypeKind.Pointer && op == .Sub {
						let rv = expr(cg, rhs, rt);
						let isize_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							cg.sema.tx.isize_t
						);
						let li bind.llvm.core.Value = bind.llvm.ir.ptrtoint(
							&cg.lc.builder,
							lv,
							isize_ll,
							c"pli"
						);
						let ri bind.llvm.core.Value = bind.llvm.ir.ptrtoint(
							&cg.lc.builder,
							rv,
							isize_ll,
							c"pri"
						);
						return bind.llvm.ir.sub(&cg.lc.builder, li, ri, c"pdiff");
					}
					let mut rv = expr(cg, rhs, cg.sema.tx.usize_t);
					if op == .Sub {
						let zero bind.llvm.core.Value = bind.llvm.core.constant.integer(
							back.codegen.types.to_llvm.type_of(
								&cg.lc.ctx,
								&cg.lc.td,
								cg.sema.tx.usize_t
							), 0, false
						);
						rv = bind.llvm.ir.sub(&cg.lc.builder, zero, rv, c"pneg");
					}
					let elem_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						u.base_type()
					);
					let mut idxs [1]*opaque;
					idxs[0] = rv.handle;
					return bind.llvm.ir.gep(&cg.lc.builder, elem_ll, lv, &idxs[0], 1, c"pgep");
				}
				if op == .LogicalAnd || op == .LogicalOr {
					let is_and = op == .LogicalAnd;
					let bool_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						cg.sema.tx.bool_t
					);
					let lv = expr(cg, lhs, cg.sema.tx.bool_t);
					let lhs_end_bb ?*opaque = bind.llvm.ir.insert.block(&cg.lc.builder);
					if lhs_end_bb == null || bind.llvm.core.block_terminator(lhs_end_bb) != null {
						return empty_ll.val();
					}
					let rhs_bb *opaque = bind.llvm.core.basic_block.append(
						&cg.lc.ctx,
						cg.current_fn,
						if is_and { c"and.rhs" } else { c"or.rhs" }
					);
					let end_bb *opaque = bind.llvm.core.basic_block.append(
						&cg.lc.ctx,
						cg.current_fn,
						if is_and { c"and.end" } else { c"or.end" }
					);
					if is_and {
						let _ = bind.llvm.ir.cond_branch(&cg.lc.builder, lv, rhs_bb, end_bb);
					} else {
						let _ = bind.llvm.ir.cond_branch(&cg.lc.builder, lv, end_bb, rhs_bb);
					}
					bind.llvm.ir.position.at_end(&cg.lc.builder, rhs_bb);
					let rv = expr(cg, rhs, cg.sema.tx.bool_t);
					let rhs_end_bb ?*opaque = bind.llvm.ir.insert.block(&cg.lc.builder);
					let mut rhs_pred ?*opaque = null;
					if rhs_end_bb != null && bind.llvm.core.block_terminator(rhs_end_bb) == null {
						let _ = bind.llvm.ir.branch(&cg.lc.builder, end_bb);
						rhs_pred = rhs_end_bb;
					}
					bind.llvm.ir.position.at_end(&cg.lc.builder, end_bb);
					let phi_v bind.llvm.core.Value = bind.llvm.ir.phi(
						&cg.lc.builder,
						bool_ll,
						if is_and { c"and" } else { c"or" }
					);
					let short_v bind.llvm.core.Value = bind.llvm.core.constant.integer(
						bool_ll,
						if is_and { 0 } else { 1 },
						false
					);
					if rhs_pred != null {
						let mut vals [2]*opaque = [short_v.handle, rv.handle];
						let mut bbs [2]*opaque = [lhs_end_bb, rhs_pred];
						bind.llvm.ir.add.incoming(phi_v, &vals[0], &bbs[0], 2);
					} else {
						let mut vals [1]*opaque = [short_v.handle];
						let mut bbs [1]*opaque = [lhs_end_bb];
						bind.llvm.ir.add.incoming(phi_v, &vals[0], &bbs[0], 1);
					}
					return phi_v;
				}
				let lv = expr(cg, lhs, lt);
				let rv = expr(cg, rhs, lt);
				let is_flt = u.kind == middle.types.TypeKind.Float;
				let is_signed = u.kind == middle.types.TypeKind.SInt;
				match op {
					.Add => {
						if is_flt {
							return bind.llvm.ir.fadd(&cg.lc.builder, lv, rv, c"fadd");
						}
						if opv == front.token.OpVariant.Sat {
							let mut la i64 = 0;
							let mut rb i64 = 0;
							if const_int_val(a, lhs, &la) && const_int_val(a, rhs, &rb)
								&& u.width > 0
								&& u.width <= 64 {
								let ty_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
									&cg.lc.ctx,
									&cg.lc.td,
									u
								);
								if !is_signed {
									let max_v u64 = if u.width == 64 {
										0xFFFFFFFFFFFFFFFF
									} else {
										(((1 cast u64) << (u.width cast u64)) - 1)
									};
									let ua = la cast u64;
									let ub = rb cast u64;
									let res u64 = if (ua > max_v - ub) { max_v } else { (ua + ub) };
									return bind.llvm.core.constant.integer(ty_ll, res, false);
								} else if u.width < 64 {
									let max_s = ((1 cast i64) << ((u.width - 1) cast i64)) - 1;
									let min_s = -((1 cast i64) << ((u.width - 1) cast i64));
									let mut sum = la + rb;
									if sum > max_s {
										sum = max_s;
									}
									if sum < min_s {
										sum = min_s;
									}
									return bind.llvm.core.constant.integer(
										ty_ll,
										sum cast u64,
										true
									);
								}
							}
							if !is_signed && u.width > 64
								&& bind.llvm.core.constant.is_constant_int(lv)
								&& bind.llvm.core.constant.is_constant_int(rv) {
								return bind.llvm.core.constant.integer(
									back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, u),
									0xFFFFFFFFFFFFFFFF,
									true
								);
							}
							return back.codegen.expressions.sat.intrinsic(
								cg,
								false,
								is_signed,
								u.width,
								back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, u),
								lv,
								rv
							);
						}
						if opv == front.token.OpVariant.Wrap {
							return bind.llvm.ir.add(&cg.lc.builder, lv, rv, c"add");
						}
						if cg.rt_bounds_check && !is_safe && u.width > 0 {
							return checked.overflow_arith(
								cg,
								front.token.Op.Add,
								is_signed,
								u.width,
								back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, u),
								lv,
								rv
							);
						}
						return if is_signed {
							bind.llvm.ir.nsw.add(&cg.lc.builder, lv, rv, c"add")
						} else {
							bind.llvm.ir.nuw.add(&cg.lc.builder, lv, rv, c"add")
						};
					}
					.Sub => {
						if is_flt {
							return bind.llvm.ir.fsub(&cg.lc.builder, lv, rv, c"fsub");
						}
						if opv == front.token.OpVariant.Sat {
							let mut la i64 = 0;
							let mut rb i64 = 0;
							if const_int_val(a, lhs, &la) && const_int_val(a, rhs, &rb)
								&& u.width > 0
								&& u.width <= 64 {
								let ty_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
									&cg.lc.ctx,
									&cg.lc.td,
									u
								);
								if !is_signed {
									let ua = la cast u64;
									let ub = rb cast u64;
									let res u64 = if ua >= ub { (ua - ub) } else { 0 };
									return bind.llvm.core.constant.integer(ty_ll, res, false);
								} else if u.width < 64 {
									let max_s = ((1 cast i64) << ((u.width - 1) cast i64)) - 1;
									let min_s = -((1 cast i64) << ((u.width - 1) cast i64));
									let mut diff = la - rb;
									if diff > max_s {
										diff = max_s;
									}
									if diff < min_s {
										diff = min_s;
									}
									return bind.llvm.core.constant.integer(
										ty_ll,
										diff cast u64,
										true
									);
								}
							}
							return back.codegen.expressions.sat.intrinsic(
								cg,
								true,
								is_signed,
								u.width,
								back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, u),
								lv,
								rv
							);
						}
						if opv == front.token.OpVariant.Wrap {
							return bind.llvm.ir.sub(&cg.lc.builder, lv, rv, c"sub");
						}
						if cg.rt_bounds_check && !is_safe && u.width > 0 {
							return checked.overflow_arith(
								cg,
								front.token.Op.Sub,
								is_signed,
								u.width,
								back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, u),
								lv,
								rv
							);
						}
						return if is_signed {
							bind.llvm.ir.nsw.sub(&cg.lc.builder, lv, rv, c"sub")
						} else {
							bind.llvm.ir.nuw.sub(&cg.lc.builder, lv, rv, c"sub")
						};
					}
					.Mul => {
						if is_flt {
							return bind.llvm.ir.fmul(&cg.lc.builder, lv, rv, c"fmul");
						}
						if opv == front.token.OpVariant.Sat {
							return back.codegen.expressions.sat.mul(
								cg,
								is_signed,
								u.width,
								back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, u),
								lv,
								rv
							);
						}
						if opv == front.token.OpVariant.Wrap {
							return bind.llvm.ir.mul(&cg.lc.builder, lv, rv, c"mul");
						}
						if cg.rt_bounds_check && !is_safe && u.width > 0 {
							return checked.overflow_arith(
								cg,
								front.token.Op.Mul,
								is_signed,
								u.width,
								back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, u),
								lv,
								rv
							);
						}
						return if is_signed {
							bind.llvm.ir.nsw.mul(&cg.lc.builder, lv, rv, c"mul")
						} else {
							bind.llvm.ir.nuw.mul(&cg.lc.builder, lv, rv, c"mul")
						};
					}
					.Div => {
						if is_flt {
							return bind.llvm.ir.fdiv(&cg.lc.builder, lv, rv, c"fdiv");
						}
						if cg.rt_bounds_check && !is_safe && u.width > 0 {
							return checked.div_rem(
								cg,
								false,
								is_signed,
								u.width,
								back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, u),
								lv,
								rv
							);
						}
						let both_nonneg bool = is_signed
							&& a.expr_flag(lhs, front.aosoa.expr_flag.is_proven.NONNEG)
							&& a.expr_flag(rhs, front.aosoa.expr_flag.is_proven.NONNEG);
						let div_inst = if is_signed && !both_nonneg {
							bind.llvm.ir.sdiv(&cg.lc.builder, lv, rv, c"sdiv")
						} else {
							bind.llvm.ir.udiv(&cg.lc.builder, lv, rv, c"udiv")
						};
						if a.expr_flag(e, front.aosoa.expr_flag.is_proven.EXACT) {
							mark_exact(div_inst);
						}
						return div_inst;
					}
					.Mod => {
						if is_flt {
							return bind.llvm.ir.frem(&cg.lc.builder, lv, rv, c"frem");
						}
						if cg.rt_bounds_check && !is_safe && u.width > 0 {
							return checked.div_rem(
								cg,
								true,
								is_signed,
								u.width,
								back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, u),
								lv,
								rv
							);
						}
						let both_nonneg bool = is_signed
							&& a.expr_flag(lhs, front.aosoa.expr_flag.is_proven.NONNEG)
							&& a.expr_flag(rhs, front.aosoa.expr_flag.is_proven.NONNEG);
						return if is_signed && !both_nonneg {
							bind.llvm.ir.srem(&cg.lc.builder, lv, rv, c"srem")
						} else {
							bind.llvm.ir.urem(&cg.lc.builder, lv, rv, c"urem")
						};
					}
					.BitAnd | .LogicalAnd => {
						if op == .BitAnd {
							if a.expr_flag(e, front.aosoa.expr_flag.is_proven.ZERO) {
								return bind.llvm.core.constant.integer(
									back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, u),
									0,
									false
								);
							}
							if a.expr_flag(e, front.aosoa.expr_flag.is_proven.LHS_IDENTITY) {
								return lv;
							}
						}
						return bind.llvm.ir.bit.band(&cg.lc.builder, lv, rv, c"and");
					}
					.BitOr | .LogicalOr => {
						if op == .BitOr
							&& a.expr_flag(e, front.aosoa.expr_flag.is_proven.LHS_IDENTITY) {
							return lv;
						}
						return bind.llvm.ir.bit.bor(
							&cg.lc.builder,
							lv,
							rv,
							c"or"
						);
					}
					.BitXor => return bind.llvm.ir.bit.bxor(&cg.lc.builder, lv, rv, c"xor"),
					.Shl => {
						if cg.rt_bounds_check && !is_safe && u.width > 0 {
							return checked.shift(
								cg,
								false,
								is_signed,
								u.width,
								back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, u),
								lv,
								rv
							);
						}
						return bind.llvm.ir.shl(&cg.lc.builder, lv, rv, c"shl");
					}
					.Shr => {
						if cg.rt_bounds_check && !is_safe && u.width > 0 {
							return checked.shift(
								cg,
								true,
								is_signed,
								u.width,
								back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, u),
								lv,
								rv
							);
						}
						let shr_inst = if is_signed {
							bind.llvm.ir.ashr(&cg.lc.builder, lv, rv, c"ashr")
						} else {
							bind.llvm.ir.lshr(&cg.lc.builder, lv, rv, c"lshr")
						};
						if a.expr_flag(e, front.aosoa.expr_flag.is_proven.EXACT) {
							mark_exact(shr_inst);
						}
						return shr_inst;
					}
					.Eq => {
						if a.expr_flag(e, front.aosoa.expr_flag.is_proven.TRUE) {
							return bind.llvm.core.constant.integer(
								bind.llvm.core.type.int1(&cg.lc.ctx),
								1,
								false
							);
						}
						if a.expr_flag(e, front.aosoa.expr_flag.is_proven.FALSE) {
							return bind.llvm.core.constant.integer(
								bind.llvm.core.type.int1(&cg.lc.ctx),
								0,
								false
							);
						}
						if is_flt {
							return bind.llvm.ir.compare.real(
								&cg.lc.builder,
								bind.llvm.RealPredicate.OEQ,
								lv,
								rv,
								c"feq"
							);
						}
						return bind.llvm.ir.compare.integer(
							&cg.lc.builder,
							bind.llvm.IntPredicate.Equal,
							lv,
							rv,
							c"eq"
						);
					}
					.Ne => {
						if a.expr_flag(e, front.aosoa.expr_flag.is_proven.TRUE) {
							return bind.llvm.core.constant.integer(
								bind.llvm.core.type.int1(&cg.lc.ctx),
								1,
								false
							);
						}
						if a.expr_flag(e, front.aosoa.expr_flag.is_proven.FALSE) {
							return bind.llvm.core.constant.integer(
								bind.llvm.core.type.int1(&cg.lc.ctx),
								0,
								false
							);
						}
						if is_flt {
							return bind.llvm.ir.compare.real(
								&cg.lc.builder,
								bind.llvm.RealPredicate.UNE,
								lv,
								rv,
								c"fne"
							);
						}
						return bind.llvm.ir.compare.integer(
							&cg.lc.builder,
							bind.llvm.IntPredicate.NotEqual,
							lv,
							rv,
							c"ne"
						);
					}
					.Lt => {
						if a.expr_flag(e, front.aosoa.expr_flag.is_proven.TRUE) {
							return bind.llvm.core.constant.integer(
								bind.llvm.core.type.int1(&cg.lc.ctx),
								1,
								false
							);
						}
						if a.expr_flag(e, front.aosoa.expr_flag.is_proven.FALSE) {
							return bind.llvm.core.constant.integer(
								bind.llvm.core.type.int1(&cg.lc.ctx),
								0,
								false
							);
						}
						if is_flt {
							return bind.llvm.ir.compare.real(
								&cg.lc.builder,
								bind.llvm.RealPredicate.OLT,
								lv,
								rv,
								c"flt"
							);
						}
						return bind.llvm.ir.compare.integer(
							&cg.lc.builder,
							if is_signed {
								bind.llvm.IntPredicate.SignedLessThan
							} else {
								bind.llvm.IntPredicate.UnsignedLessThan
							},
							lv,
							rv,
							c"lt"
						);
					}
					.Le => {
						if a.expr_flag(e, front.aosoa.expr_flag.is_proven.TRUE) {
							return bind.llvm.core.constant.integer(
								bind.llvm.core.type.int1(&cg.lc.ctx),
								1,
								false
							);
						}
						if a.expr_flag(e, front.aosoa.expr_flag.is_proven.FALSE) {
							return bind.llvm.core.constant.integer(
								bind.llvm.core.type.int1(&cg.lc.ctx),
								0,
								false
							);
						}
						if is_flt {
							return bind.llvm.ir.compare.real(
								&cg.lc.builder,
								bind.llvm.RealPredicate.OLE,
								lv,
								rv,
								c"fle"
							);
						}
						return bind.llvm.ir.compare.integer(
							&cg.lc.builder,
							if is_signed {
								bind.llvm.IntPredicate.SignedLessOrEqual
							} else {
								bind.llvm.IntPredicate.UnsignedLessOrEqual
							},
							lv,
							rv,
							c"le"
						);
					}
					.Gt => {
						if a.expr_flag(e, front.aosoa.expr_flag.is_proven.TRUE) {
							return bind.llvm.core.constant.integer(
								bind.llvm.core.type.int1(&cg.lc.ctx),
								1,
								false
							);
						}
						if a.expr_flag(e, front.aosoa.expr_flag.is_proven.FALSE) {
							return bind.llvm.core.constant.integer(
								bind.llvm.core.type.int1(&cg.lc.ctx),
								0,
								false
							);
						}
						if is_flt {
							return bind.llvm.ir.compare.real(
								&cg.lc.builder,
								bind.llvm.RealPredicate.OGT,
								lv,
								rv,
								c"fgt"
							);
						}
						return bind.llvm.ir.compare.integer(
							&cg.lc.builder,
							if is_signed {
								bind.llvm.IntPredicate.SignedGreaterThan
							} else {
								bind.llvm.IntPredicate.UnsignedGreaterThan
							},
							lv,
							rv,
							c"gt"
						);
					}
					.Ge => {
						if a.expr_flag(e, front.aosoa.expr_flag.is_proven.TRUE) {
							return bind.llvm.core.constant.integer(
								bind.llvm.core.type.int1(&cg.lc.ctx),
								1,
								false
							);
						}
						if a.expr_flag(e, front.aosoa.expr_flag.is_proven.FALSE) {
							return bind.llvm.core.constant.integer(
								bind.llvm.core.type.int1(&cg.lc.ctx),
								0,
								false
							);
						}
						if is_flt {
							return bind.llvm.ir.compare.real(
								&cg.lc.builder,
								bind.llvm.RealPredicate.OGE,
								lv,
								rv,
								c"fge"
							);
						}
						return bind.llvm.ir.compare.integer(
							&cg.lc.builder,
							if is_signed {
								bind.llvm.IntPredicate.SignedGreaterOrEqual
							} else {
								bind.llvm.IntPredicate.UnsignedGreaterOrEqual
							},
							lv,
							rv,
							c"ge"
						);
					}
				}
			}
			.Assign => {
				let mut lval_ty *mut middle.types.StType = cg.sema.tx.unit_t;
				let lptr = lvalue.emit(cg, lhs, &lval_ty);
				let rval = expr(cg, rhs, lval_ty);
				let st = bind.llvm.ir.store(&cg.lc.builder, rval, lptr);
				apply_access_attrs(cg, lhs, st);
				return rval;
			}
			.Mutcast => {
				return expr(cg, lhs, null);
			}
			.Cast => {
				let src_ty *mut middle.types.StType = expr_type(cg, lhs, null);
				let cty = a.expr_cast_type(e);
				let sty ?*opaque = a.expr_sema_ty(e);
				let dst_ty *mut middle.types.StType = if cty.is_valid() {
					cg.sema.resolve_type(cty)
				} else if sty != null {
					(sty mutcast) cast *mut middle.types.StType
				} else if expected != null {
					expected
				} else {
					src_ty
				};
				let src_val = expr(cg, lhs, src_ty);
				return emit_util.nonneg_cast(
					cg,
					src_val,
					src_ty,
					dst_ty,
					a.expr_flag(e, front.aosoa.expr_flag.is_kind.BITCAST),
					a.expr_flag(lhs, front.aosoa.expr_flag.is_proven.NONNEG)
				);
			}
			.Call => {
				let is_mcall = a.expr_flag(e, front.aosoa.expr_flag.is_call.METHOD);
				let args = a.expr_args(e);
				let argc = args.len cast usize;
				let lhs_k front.aosoa.ExprKind = if lhs.is_valid() {
					a.expr_kind(lhs)
				} else {
					front.aosoa.ExprKind.IntLit
				};
				let lhs_sty ?*opaque = if lhs.is_valid() { a.expr_sema_ty(lhs) } else { null };
				let lhs_ssym ?*opaque = if lhs.is_valid() { a.expr_sema_sym(lhs) } else { null };
				let mut is_enum_member_call = false;
				if lhs.is_valid() && !is_mcall {
					if lhs_k == front.aosoa.ExprKind.EnumMember {
						is_enum_member_call = true;
					} else if lhs_k == front.aosoa.ExprKind.Member && lhs_sty != null {
						let lu *mut middle.types.StType = middle.types.underlying(
							(lhs_sty mutcast) cast *mut middle.types.StType
						);
						if lu.kind == middle.types.TypeKind.Enum && lu.is_tagged_enum {
							is_enum_member_call = true;
						}
					}
				}
				if is_enum_member_call {
					let ety ?*mut middle.types.StType = if lhs_sty != null {
						((lhs_sty mutcast) cast *mut middle.types.StType)
					} else {
						expected
					};
					if ety != null {
						let eu *mut middle.types.StType = middle.types.underlying(ety);
						if eu.kind == middle.types.TypeKind.Enum && eu.is_tagged_enum {
							let vidx = middle.types.field_index(eu, a.expr_member(lhs));
							if vidx >= 0 {
								let ptr_bytes usize =
									bind.llvm.target.data.pointer_size(&cg.lc.td) cast usize;
								let ni middle.types.EnumNicheInfo =
									middle.types.enum_layout.niche_info(
									eu,
									ptr_bytes
								);
								let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
									&cg.lc.ctx,
									&cg.lc.td,
									eu
								);
								let tmp_ptr bind.llvm.core.Value =
									alloca_in_entry(cg, ll_ty, c"evtmp", eu);
								let _ = bind.llvm.ir.store(
									&cg.lc.builder,
									bind.llvm.core.constant.null_value(ll_ty),
									tmp_ptr
								);
								if !ni.is_niche_packed {
									let tag_ll bind.llvm.core.Type =
										back.codegen.types.to_llvm.type_of(
										&cg.lc.ctx,
										&cg.lc.td,
										eu.base_type()
									);
									let tag_val bind.llvm.core.Value =
										bind.llvm.core.constant.integer(
										tag_ll,
										eu.enum_values.data[vidx cast usize],
										false
									);
									let tag_ptr bind.llvm.core.Value = bind.llvm.ir.struct_gep(
										&cg.lc.builder,
									ll_ty,
									tmp_ptr,
									0,
									c"evtag"
								);
								let _ = bind.llvm.ir.store(&cg.lc.builder, tag_val, tag_ptr);
							}
							if argc > 0 && (vidx cast usize) < eu.enum_variants.len {
								let vi middle.types.EnumVariantInfo =
									eu.enum_variants.data[vidx cast usize];
								let pay_st bind.llvm.core.Type =
									back.codegen.types.tagged_enum_payload_struct(
										&cg.lc.ctx,
										&cg.lc.td,
										&vi
									);
								let pay_ptr bind.llvm.core.Value = if ni.is_niche_packed {
									tmp_ptr
								} else {
									bind.llvm.ir.struct_gep(
										&cg.lc.builder,
										ll_ty,
										tmp_ptr,
										1,
										c"evpay"
									)
								};
								for let mut i usize = 0; i < argc; i += 1 {
									let mut fty ?*mut middle.types.StType = null;
									if i < vi.field_types.len {
										fty = vi.field_types.data[i];
									}
									let fval bind.llvm.core.Value = expr(
										cg,
										.{ raw = a.span_get(args, i) },
										fty
									);
									let fptr bind.llvm.core.Value = bind.llvm.ir.struct_gep(
										&cg.lc.builder,
										pay_st,
										pay_ptr,
										i cast u32,
										c"evfld"
									);
									let _ = bind.llvm.ir.store(&cg.lc.builder, fval, fptr);
								}
							}
							return bind.llvm.ir.load(&cg.lc.builder, ll_ty, tmp_ptr, c"evld");
						}
					}
				}
				}
				let mut mcall_is_macro = false;
				if is_mcall && lhs.is_valid() && lhs_k == front.aosoa.ExprKind.Member
					&& lhs_ssym != null {
					let msym_chk = lhs_ssym cast *middle.symbol.Symbol;
					mcall_is_macro = msym_chk.kind == middle.symbol.SymKind.Fn
						&& msym_chk.fn_decl.is_valid()
						&& a.fn_flag(msym_chk.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO);
				}
				if is_mcall && !mcall_is_macro && lhs.is_valid()
					&& lhs_k == front.aosoa.ExprKind.Member
					&& lhs_ssym != null {
					let msym = lhs_ssym cast *middle.symbol.Symbol;
					let mty ?*mut middle.types.StType = msym.ty;
					if mty == null {
						return empty_ll.val();
					}
					let u *mut middle.types.StType = middle.types.underlying(mty);
					let fn_ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.fn_type(
						&cg.lc.ctx,
						&cg.lc.td,
						u
					);
					let fn_slot ?*mut FnSlot = find.function(cg, msym.mangled);
					let callee_val bind.llvm.core.Value = if fn_slot != null {
						fn_slot.fn_val
					} else {
						empty_ll.val()
					};
					let def_args = a.expr_default_args(e);
					let def_argc = def_args.len cast usize;
					let total_args = argc + def_argc;
					let total_argc = total_args + 1;
					let ret_u *mut middle.types.StType =
						middle.types.underlying(u.return_type());
					let is_void bool = middle.types.is_ty.unit(ret_u)
						|| ret_u.kind == middle.types.TypeKind.Never;
					let call_name [*]u8 = if is_void { c"" } else { c"call" };
					let raw *mut u8 = front.aosoa.arena_mem.alloc(
						&cg.sema.aosoa.arena,
						total_argc * @of.size(usize)
					);
					let arg_ptrs [*]mut *opaque = raw cast [*]mut *opaque;
					let rcv_expr = a.expr_lhs(lhs);
					let recv_ty *mut middle.types.StType = expr_type(cg, rcv_expr, null);
					let recv_u *mut middle.types.StType = middle.types.underlying(recv_ty);
					let mut self_param_ty ?*mut middle.types.StType = null;
					if u.fn_params.len > 0 {
						self_param_ty = u.fn_params.data[0];
					}
					let mut self_is_ptr = false;
					if self_param_ty != null {
						let self_u *mut middle.types.StType = middle.types.underlying(
							self_param_ty
						);
						self_is_ptr = self_u.kind == middle.types.TypeKind.Pointer;
					}
					let mut self_val = empty_ll.val();
					let mut self_noalias = false;
					if self_is_ptr && recv_u.kind != middle.types.TypeKind.Pointer {
						self_val = lvalue.emit(cg, rcv_expr, null);
						if is_empty_ll.val(self_val) {
							let recv_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
								&cg.lc.ctx,
								&cg.lc.td,
								recv_ty
							);
							let tmp_s bind.llvm.core.Value =
								alloca_in_entry(cg, recv_ll, c"selftmp", recv_ty);
							let rv = expr(cg, rcv_expr, recv_ty);
							if !is_empty_ll.val(rv) {
								let _ = bind.llvm.ir.store(&cg.lc.builder, rv, tmp_s);
							}
							self_val = tmp_s;
							self_noalias = true;
						}
					} else if !self_is_ptr && recv_u.kind == middle.types.TypeKind.Pointer {
						let ptr_v = expr(cg, rcv_expr, recv_ty);
						let val_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							if self_param_ty != null { self_param_ty } else { recv_u.base_type() }
						);
						self_val = bind.llvm.ir.load(&cg.lc.builder, val_ll, ptr_v, c"selfld");
						bind.llvm.core.set.alignment(&self_val, 1);
					} else {
						self_val = expr(cg, rcv_expr, recv_ty);
					}
					arg_ptrs[0] = self_val.handle;
					let recv_sym ?*opaque = if self_is_ptr && recv_u.kind != .Pointer {
						escape.local_lvalue_sym(cg, rcv_expr)
					} else if a.expr_kind(rcv_expr) == .AddrOf {
						escape.local_lvalue_sym(cg, a.expr_lhs(rcv_expr))
					} else {
						null
					};
					let prev_locals_len = cg.locals.len;
					if def_argc > 0 && msym.fn_decl.is_valid() {
						bind_param_for_defaults(
							cg,
							msym.fn_decl,
							0,
							self_val,
							if self_param_ty != null { self_param_ty } else { recv_ty }
						);
					}
					let noalias_n = if total_args > 0 { total_args } else { 1 };
					let noalias_raw = front.aosoa.arena_mem.alloc(
						&cg.sema.aosoa.arena,
						noalias_n * @of.size(bool)
					);
					let arg_noalias = noalias_raw cast [*]mut bool;
					for let mut i usize = 0; i < total_args; i += 1 {
						arg_noalias[i] = false;
						let ae front.aosoa.ExprId = if i < argc {
							.{ raw = a.span_get(args, i) }
						} else {
							.{ raw = a.span_get(def_args, i - argc) }
						};
						let mut pty ?*mut middle.types.StType = null;
						if (i + 1) < u.fn_params.len {
							pty = u.fn_params.data[i + 1];
						}
						if i < argc && pty != null
							&& middle.types.underlying(pty).kind == .Pointer
							&& escape.can_mark_arg_noalias(cg, ae, args, i, recv_sym) {
							arg_noalias[i] = true;
						}
						let av = expr(cg, ae, pty);
						arg_ptrs[i + 1] = av.handle;
						if def_argc > 0 && msym.fn_decl.is_valid() && (i + 1) < total_args {
							bind_param_for_defaults(cg, msym.fn_decl, i + 1, av, pty);
						}
					}
					cg.locals.len = prev_locals_len;
					let res bind.llvm.core.Value = bind.llvm.ir.call(
						&cg.lc.builder,
						fn_ll_ty,
						callee_val,
						arg_ptrs cast *mut *opaque,
						total_argc cast u32,
						call_name
					);
					if self_noalias {
						call_site.noalias(cg, res, 1);
					}
					if back.codegen.types.param_ty.is_noundef(u.return_type()) {
						call_site.noundef(cg, res, 0);
					}
					if back.codegen.types.param_ty.is_nonnull_ptr(u.return_type()) {
						call_site.nonnull(cg, res, 0);
					}
					call_site.ptr_deref(cg, res, 0, u.return_type());
					if back.codegen.types.param_ty.is_noundef(self_param_ty) || self_is_ptr {
						call_site.noundef(cg, res, 1);
					}
					if back.codegen.types.param_ty.is_nonnull_ptr(self_param_ty)
						|| (self_is_ptr && recv_u.kind != middle.types.TypeKind.Pointer) {
						call_site.nonnull(cg, res, 1);
					}
					call_site.ptr_deref(
						cg,
						res,
						1,
						if self_param_ty != null { self_param_ty } else { recv_ty }
					);
					for let mut i usize = 0; i < total_args; i += 1 {
						let attr_idx = (i + 2) cast u32;
						if arg_noalias[i] {
							call_site.noalias(cg, res, attr_idx);
						}
						let ae front.aosoa.ExprId = if i < argc {
							.{ raw = a.span_get(args, i) }
						} else {
							.{ raw = a.span_get(def_args, i - argc) }
						};
						let mut pty ?*mut middle.types.StType = null;
						if (i + 1) < u.fn_params.len {
							pty = u.fn_params.data[i + 1];
						}
						let aty = expr_type(cg, ae, pty);
						if back.codegen.types.param_ty.is_noundef(pty)
							|| back.codegen.types.param_ty.is_noundef(aty) {
							call_site.noundef(cg, res, attr_idx);
						}
						if back.codegen.types.param_ty.is_nonnull_ptr(pty)
							|| back.codegen.types.param_ty.is_nonnull_ptr(aty) {
							call_site.nonnull(cg, res, attr_idx);
						}
						call_site.ptr_deref(cg, res, attr_idx, if pty != null { pty } else { aty });
					}
					if u.fn_abi == middle.types.AbiKind.Stella {
						bind.llvm.core.set.call_conv.instr(res, 8);
					}
					if ret_u.kind == middle.types.TypeKind.Never {
						return finish_divergent(cg, expected);
					}
					return res;
				}
				let callee_ty *mut middle.types.StType = expr_type(cg, lhs, null);
				if lhs.is_valid() && lhs_ssym != null {
					let csym = lhs_ssym cast *middle.symbol.Symbol;
					if csym.kind == middle.symbol.SymKind.Fn && csym.fn_decl.is_valid()
						&& a.fn_flag(csym.fn_decl, front.aosoa.decl_flag.fn_decl.CONST) {
						let ret_ty *mut middle.types.StType = expr_type(cg, e, expected);
						let ret_u *mut middle.types.StType = middle.types.underlying(ret_ty);
						let cv = middle.sema.validation.ct.eval.expr(
							cg.sema,
							e,
							null,
							ret_ty,
							0
						);
						if middle.types.is_ty.unit(ret_u)
							|| ret_u.kind == middle.types.TypeKind.Never {
							return empty_ll.val();
						}
						return ct_to_llvm_const(cg, &cv, ret_ty);
					}
					if csym.kind == middle.symbol.SymKind.Fn && csym.fn_decl.is_valid()
						&& a.fn_flag(csym.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO) {
						let m_ty *mut middle.types.StType = expr_type(cg, e, expected);
						let m_u *mut middle.types.StType = middle.types.underlying(m_ty);
						let m_void bool = middle.types.is_ty.unit(m_u)
							|| m_u.kind == middle.types.TypeKind.Never;
						let m_ll bind.llvm.core.Type = if m_void {
							bind.llvm.core.type.void_type(&cg.lc.ctx)
						} else {
							back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, m_ty)
						};
						let fbody = a.macro_body(e);
						if fbody.is_valid() {
							let prev_locals_len = cg.locals.len;

							let c_u *mut middle.types.StType =
								middle.types.underlying(callee_ty);
							let fparams = a.fn_params(csym.fn_decl);
							let mdef_args = a.expr_default_args(e);
							let mut macro_args = args;
							if mcall_is_macro || mdef_args.len > 0 {
								let mut comb front.aosoa.ValList<u32> =
									front.aosoa.ValList<u32>.empty();
								if mcall_is_macro {
									let _ = comb.push(&cg.sema.aosoa.arena, a.expr_lhs(lhs).raw);
								}
								for let mut ai usize = 0; ai < argc; ai += 1 {
									let _ = comb.push(&cg.sema.aosoa.arena, a.span_get(args, ai));
								}
								for let mut di usize = 0; di < (mdef_args.len cast usize); di += 1 {
									let _ = comb.push(
										&cg.sema.aosoa.arena,
										a.span_get(mdef_args, di)
									);
								}
								macro_args = cg.sema.aosoa.push_u32_span(comb.data[0..comb.len]);
								comb.free_array();
							}
							let macro_argc = macro_args.len cast usize;
							let frame MacroFrame = .{
								parent = cg.macro_frame,
								args = macro_args,
								fixed = fparams.len cast usize,
								caller_locals = prev_locals_len,
								caller_substitutions = cg.sema.generic_subst.len
							};
							for let mut pi usize = 0; pi < (fparams.len cast usize)
								&& pi < macro_argc; pi += 1 {
								let ae front.aosoa.ExprId = .{ raw = a.span_get(macro_args, pi) };
								let pty *mut middle.types.StType = if pi < c_u.fn_params.len {
									c_u.fn_params.data[pi]
								} else {
									expr_type(cg, ae, null)
								};
								let mut pval = empty_ll.val();
								if mcall_is_macro && pi == 0 {
									let recv_ty *mut middle.types.StType = expr_type(cg, ae, null);
									let recv_u *mut middle.types.StType =
										middle.types.underlying(recv_ty);
									let pty_u *mut middle.types.StType =
										middle.types.underlying(pty);
									if pty_u.kind == middle.types.TypeKind.Pointer
										&& recv_u.kind != middle.types.TypeKind.Pointer {
										pval = lvalue.emit(cg, ae, null);
										if is_empty_ll.val(pval) {
											let recv_ll bind.llvm.core.Type =
												back.codegen.types.to_llvm.type_of(
												&cg.lc.ctx,
												&cg.lc.td,
												recv_ty
											);
											let tmp_s bind.llvm.core.Value =
												alloca_in_entry(cg, recv_ll, c"selftmp", recv_ty);
											let rv = expr(cg, ae, recv_ty);
											if !is_empty_ll.val(rv) {
												let _ = bind.llvm.ir.store(
													&cg.lc.builder,
													rv,
													tmp_s
												);
											}
											pval = tmp_s;
										}
									} else if pty_u.kind != middle.types.TypeKind.Pointer
										&& recv_u.kind == middle.types.TypeKind.Pointer {
										let ptr_v = expr(cg, ae, recv_ty);
										let val_ll bind.llvm.core.Type =
											back.codegen.types.to_llvm.type_of(
											&cg.lc.ctx,
											&cg.lc.td,
											pty
										);
										pval = bind.llvm.ir.load(
											&cg.lc.builder,
											val_ll,
											ptr_v,
											c"selfld"
										);
										bind.llvm.core.set.alignment(&pval, 1);
									} else {
										pval = macro_argument(cg, &frame, pi, pty);
									}
								} else {
									pval = macro_argument(cg, &frame, pi, pty);
								}
								let pll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
									&cg.lc.ctx,
									&cg.lc.td,
									pty
								);
								let prm front.aosoa.ParamId = .{
									raw = a.span_get(fparams, pi)
								};
								let pname []u8 = a.param_name(prm);
								let cname [*]mut u8 = cstr_from_slice(&cg.sema.aosoa.arena, pname);
								let slot bind.llvm.core.Value = alloca_in_entry(
									cg,
									pll,
									cname cast [*]u8
								);
								let _ = bind.llvm.ir.store(&cg.lc.builder, pval, slot);
								let ls LocalSlot = .{
									name = pname,
									ptr = slot,
									st_ty = pty,
									ll_ty = pll,
									scope_depth = cg.scope_depth,
									has_lifetime = false
								};
								let _ = cg.locals.push(&cg.sema.aosoa.arena, ls);
							}
							let prev_slot = cg.yield_slot;
							let prev_ty ?*mut middle.types.StType = cg.yield_ty;
							let prev_end ?*opaque = cg.yield_end_bb;
							let prev_yd = cg.yield_scope_depth;
							let prev_yi = cg.yield_implicit;
							let res_slot bind.llvm.core.Value = if m_void {
								empty_ll.val()
							} else {
								alloca_in_entry(cg, m_ll, c"mac.tmp")
							};
							let end_bb *opaque = bind.llvm.core.basic_block.append(
								&cg.lc.ctx,
								cg.current_fn,
								c"mac.end"
							);
							cg.yield_slot = res_slot;
							cg.yield_ty = m_ty;
							cg.yield_end_bb = end_bb;
							cg.yield_scope_depth = cg.scope_depth;
							cg.yield_implicit = true;
							cg.macro_frame = &frame;
							let prev_subst = cg.sema.generic_subst.len;
							cg.sema.push_macro_substitutions(csym);
							cg.emit_stmt_cb(cg, fbody);
							cg.sema.generic_subst.len = prev_subst;
							if !block_has_terminator(cg) {
								let _ = bind.llvm.ir.branch(&cg.lc.builder, end_bb);
							}
							bind.llvm.ir.position.at_end(&cg.lc.builder, end_bb);
							cg.yield_slot = prev_slot;
							cg.yield_ty = prev_ty;
							cg.yield_end_bb = prev_end;
							cg.yield_scope_depth = prev_yd;
							cg.yield_implicit = prev_yi;
							cg.macro_frame = frame.parent;
							cg.locals.len = prev_locals_len;
							if m_void {
								return empty_ll.val();
							}
							return bind.llvm.ir.load(&cg.lc.builder, m_ll, res_slot, c"mac");
						}
						if m_void {
							return empty_ll.val();
						}
						return bind.llvm.core.constant.null_value(m_ll);
					}
				}
				let u *mut middle.types.StType = middle.types.underlying(callee_ty);
				let fn_ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.fn_type(
					&cg.lc.ctx,
					&cg.lc.td,
					u
				);
				let callee_val = expr(cg, lhs, callee_ty);
				let def_args = a.expr_default_args(e);
				let def_argc = def_args.len cast usize;
				let total_argc = argc + def_argc;
				let mut csym ?*middle.symbol.Symbol = null;
				if lhs_ssym != null {
					csym = lhs_ssym cast *middle.symbol.Symbol;
				}
				let is_c_abi = u.fn_abi == middle.types.AbiKind.C;
				if is_c_abi {
					let ret_abi back.codegen.types.CAbiArg = back.codegen.types.classify_c_abi(
						&cg.lc.ctx,
						&cg.lc.td,
						u.return_type(),
						true
					);
					let has_sret = ret_abi.kind == back.codegen.types.CAbiKind.SRet;
					let ret_u *mut middle.types.StType =
						middle.types.underlying(u.return_type());
					let is_void_call bool = has_sret
						|| middle.types.is_ty.unit(ret_u)
						|| ret_u.kind == middle.types.TypeKind.Never;
					let call_name [*]u8 = if is_void_call { c"" } else { c"call" };
					let total_ll_argc usize = total_argc + (if has_sret { 1 } else { 0 });
					let mut sret_slot = empty_ll.val();
					if has_sret {
						sret_slot = alloca_in_entry(cg, ret_abi.storage_ty, c"sret");
					}
					let mut res = empty_ll.val();
					if total_ll_argc == 0 {
						let mut dummy_arg *opaque = &g_ll_dummy;
						res = bind.llvm.ir.call(
							&cg.lc.builder,
							fn_ll_ty,
							callee_val,
							&dummy_arg,
							0,
							call_name
						);
						if ret_abi.kind == back.codegen.types.CAbiKind.Direct {
							if back.codegen.types.param_ty.is_noundef(u.return_type()) {
								call_site.noundef(cg, res, 0);
							}
							if back.codegen.types.param_ty.is_nonnull_ptr(u.return_type()) {
								call_site.nonnull(cg, res, 0);
							}
							call_site.ptr_deref(cg, res, 0, u.return_type());
							call_site.c_abi_ext(cg, res, 0, u.return_type());
						}
					} else {
						let raw *mut u8 = front.aosoa.arena_mem.alloc(
							&cg.sema.aosoa.arena,
							total_ll_argc * @of.size(usize)
						);
						let arg_ptrs [*]mut *opaque = raw cast [*]mut *opaque;
						let noalias_n = if total_argc > 0 { total_argc } else { 1 };
						let noalias_raw = front.aosoa.arena_mem.alloc(
							&cg.sema.aosoa.arena,
							noalias_n * @of.size(bool)
						);
						let arg_noalias = noalias_raw cast [*]mut bool;
						let mut out_i usize = 0;
						if has_sret {
							arg_ptrs[out_i] = sret_slot.handle;
							out_i += 1;
						}
						let prev_locals_len = cg.locals.len;
						for let mut i usize = 0; i < total_argc; i += 1 {
							arg_noalias[i] = false;
							let ae front.aosoa.ExprId = if i < argc {
								.{ raw = a.span_get(args, i) }
							} else {
								.{ raw = a.span_get(def_args, i - argc) }
							};
							let mut pty ?*mut middle.types.StType = null;
							if i < u.fn_params.len {
								pty = u.fn_params.data[i];
							}
							let av = expr(cg, ae, pty);
							let cv bind.llvm.core.Value = if pty != null {
								val_conv.coerce(cg, av, expr_type(cg, ae, pty), pty)
							} else {
								av
							};
							if def_argc > 0 && csym != null && csym.fn_decl.is_valid()
								&& (i + 1) < total_argc {
								bind_param_for_defaults(cg, csym.fn_decl, i, cv, pty);
							}
							if pty != null {
								let pa back.codegen.types.CAbiArg =
									back.codegen.types.classify_c_abi(
										&cg.lc.ctx,
										&cg.lc.td,
										pty,
										false
									);
								if pa.kind == back.codegen.types.CAbiKind.ByVal
									|| pa.kind == back.codegen.types.CAbiKind.Indirect {
									let bv bind.llvm.core.Value = alloca_in_entry(
										cg,
										pa.storage_ty,
										c"abi.tmp"
									);
									let _ = bind.llvm.ir.store(&cg.lc.builder, cv, bv);
									arg_ptrs[out_i] = bv.handle;
									if pa.kind == .Indirect {
										arg_noalias[i] = true;
									}
								} else if pa.kind == back.codegen.types.CAbiKind.Coerce {
									let arg = val_conv.reinterpret_c_abi(cg, cv, pa.coerced_ty);
									arg_ptrs[out_i] = arg.handle;
								} else {
									if i < argc
										&& middle.types.underlying(pty).kind == .Pointer
										&& escape.can_mark_arg_noalias(cg, ae, args, i, null) {
										arg_noalias[i] = true;
									}
									arg_ptrs[out_i] = cv.handle;
								}
							} else {
								arg_ptrs[out_i] = cv.handle;
							}
							out_i += 1;
						}
						cg.locals.len = prev_locals_len;
						res = bind.llvm.ir.call(
							&cg.lc.builder,
							fn_ll_ty,
							callee_val,
							arg_ptrs cast *mut *opaque,
							total_ll_argc cast u32,
							call_name
						);
						if !has_sret && ret_abi.kind == back.codegen.types.CAbiKind.Direct {
							if back.codegen.types.param_ty.is_noundef(u.return_type()) {
								call_site.noundef(cg, res, 0);
							}
							if back.codegen.types.param_ty.is_nonnull_ptr(u.return_type()) {
								call_site.nonnull(cg, res, 0);
							}
							call_site.ptr_deref(cg, res, 0, u.return_type());
							call_site.c_abi_ext(cg, res, 0, u.return_type());
						}
						let mut attr_idx u32 = 1;
						if has_sret {
							let sret_k u32 = bind.llvm.core.enum_attr_kind(c"sret", 4);
							let sret_a *opaque = bind.llvm.core.create.attr.ty(
								&cg.lc.ctx,
								sret_k,
								ret_abi.storage_ty
							);
							bind.llvm.core.add.attr.call_site(res, attr_idx, sret_a);
							call_site.noundef(cg, res, attr_idx);
							call_site.nonnull(cg, res, attr_idx);
							call_site.enum_attr.basic(cg, res, attr_idx, c"writable", 8);
							call_site.enum_attr.basic(cg, res, attr_idx, c"captures", 8);
							call_site.storage_ptr_attrs(cg, res, attr_idx, ret_abi.storage_ty);
							call_site.noalias(cg, res, attr_idx);
							attr_idx += 1;
						}
						for let mut i usize = 0; i < argc; i += 1 {
							let ae front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
							if i < u.fn_params.len {
								let p_st = u.fn_params.data[i];
								let pa back.codegen.types.CAbiArg =
									back.codegen.types.classify_c_abi(
										&cg.lc.ctx,
										&cg.lc.td,
										p_st,
										false
									);
								if pa.kind == back.codegen.types.CAbiKind.ByVal {
									let bv_k u32 = bind.llvm.core.enum_attr_kind(c"byval", 5);
									let bv_a *opaque = bind.llvm.core.create.attr.ty(
										&cg.lc.ctx,
										bv_k,
										pa.storage_ty
									);
									bind.llvm.core.add.attr.call_site(res, attr_idx, bv_a);
									call_site.noundef(cg, res, attr_idx);
									call_site.nonnull(cg, res, attr_idx);
									call_site.storage_ptr_attrs(cg, res, attr_idx, pa.storage_ty);
								} else if pa.kind == back.codegen.types.CAbiKind.Indirect {
									call_site.noundef(cg, res, attr_idx);
									call_site.nonnull(cg, res, attr_idx);
									call_site.storage_ptr_attrs(cg, res, attr_idx, pa.storage_ty);
								} else {
									let aty = expr_type(cg, ae, p_st);
									if back.codegen.types.param_ty.is_noundef(p_st)
										|| back.codegen.types.param_ty.is_noundef(aty) {
										call_site.noundef(cg, res, attr_idx);
									}
									if back.codegen.types.param_ty.is_nonnull_ptr(p_st)
										|| back.codegen.types.param_ty.is_nonnull_ptr(aty) {
										call_site.nonnull(cg, res, attr_idx);
									}
									call_site.ptr_deref(
										cg,
										res,
										attr_idx,
										if back.codegen.types.param_ty.is_nonnull_ptr(aty) {
											aty
										} else {
											p_st
										}
									);
									call_site.c_abi_ext(cg, res, attr_idx, p_st);
									if arg_noalias[i] {
										call_site.noalias(cg, res, attr_idx);
									}
								}
							} else {
								let aty = expr_type(cg, ae, null);
								if back.codegen.types.param_ty.is_noundef(aty) {
									call_site.noundef(cg, res, attr_idx);
								}
								if back.codegen.types.param_ty.is_nonnull_ptr(aty) {
									call_site.nonnull(cg, res, attr_idx);
								}
								call_site.ptr_deref(cg, res, attr_idx, aty);
							}
							attr_idx += 1;
						}
					}
					if ret_u.kind == middle.types.TypeKind.Never {
						return finish_divergent(cg, expected);
					}
					if has_sret {
						return bind.llvm.ir.load(
							&cg.lc.builder,
							ret_abi.storage_ty,
							sret_slot,
							c"sret.ld"
						);
					}
					if ret_abi.kind == back.codegen.types.CAbiKind.Coerce {
						return val_conv.reinterpret_c_abi(cg, res, ret_abi.storage_ty);
					}
					return res;
				}
				let ret_u *mut middle.types.StType = middle.types.underlying(u.return_type());
				let is_void bool = middle.types.is_ty.unit(ret_u)
					|| ret_u.kind == middle.types.TypeKind.Never;
				let call_name [*]u8 = if is_void { c"" } else { c"call" };
				if total_argc == 0 {
					let mut dummy_arg *opaque = &g_ll_dummy;
					let res0 bind.llvm.core.Value = bind.llvm.ir.call(
						&cg.lc.builder,
						fn_ll_ty,
						callee_val,
						&dummy_arg,
						0,
						call_name
					);
					bind.llvm.core.set.call_conv.instr(res0, 8);
					if back.codegen.types.param_ty.is_noundef(u.return_type()) {
						call_site.noundef(cg, res0, 0);
					}
					if back.codegen.types.param_ty.is_nonnull_ptr(u.return_type()) {
						call_site.nonnull(cg, res0, 0);
					}
					call_site.ptr_deref(cg, res0, 0, u.return_type());
					if ret_u.kind == middle.types.TypeKind.Never {
						return finish_divergent(cg, expected);
					}
					return res0;
				}
				let raw *mut u8 = front.aosoa.arena_mem.alloc(
					&cg.sema.aosoa.arena,
					total_argc * @of.size(usize)
				);
				let arg_ptrs [*]mut *opaque = raw cast [*]mut *opaque;
				let noalias_raw = front.aosoa.arena_mem.alloc(
					&cg.sema.aosoa.arena,
					total_argc * @of.size(bool)
				);
				let arg_noalias [*]mut bool = noalias_raw cast [*]mut bool;
				let prev_locals_len = cg.locals.len;
				for let mut i usize = 0; i < total_argc; i += 1 {
					arg_noalias[i] = false;
					let ae front.aosoa.ExprId = if i < argc {
						.{ raw = a.span_get(args, i) }
					} else {
						.{ raw = a.span_get(def_args, i - argc) }
					};
					let mut pty ?*mut middle.types.StType = null;
					if i < u.fn_params.len {
						pty = u.fn_params.data[i];
					}
					if i < argc && pty != null
						&& middle.types.underlying(pty).kind == .Pointer
						&& escape.can_mark_arg_noalias(cg, ae, args, i, null) {
						arg_noalias[i] = true;
					}
					let av = expr(cg, ae, pty);
					let cv bind.llvm.core.Value = if pty != null {
						val_conv.coerce(cg, av, expr_type(cg, ae, pty), pty)
					} else {
						av
					};
					arg_ptrs[i] = cv.handle;
					if def_argc > 0 && csym != null && csym.fn_decl.is_valid()
						&& (i + 1) < total_argc {
						bind_param_for_defaults(cg, csym.fn_decl, i, cv, pty);
					}
				}
				cg.locals.len = prev_locals_len;
				let res bind.llvm.core.Value = bind.llvm.ir.call(
					&cg.lc.builder,
					fn_ll_ty,
					callee_val,
					arg_ptrs cast *mut *opaque,
					total_argc cast u32,
					call_name
				);
				bind.llvm.core.set.call_conv.instr(res, 8);
				if back.codegen.types.param_ty.is_noundef(u.return_type()) {
					call_site.noundef(cg, res, 0);
				}
				if back.codegen.types.param_ty.is_nonnull_ptr(u.return_type()) {
					call_site.nonnull(cg, res, 0);
				}
				call_site.ptr_deref(cg, res, 0, u.return_type());
				for let mut i usize = 0; i < total_argc; i += 1 {
					let attr_idx = (i + 1) cast u32;
					if arg_noalias[i] {
						call_site.noalias(cg, res, attr_idx);
					}
					let ae front.aosoa.ExprId = if i < argc {
						.{ raw = a.span_get(args, i) }
					} else {
						.{ raw = a.span_get(def_args, i - argc) }
					};
					let mut pty ?*mut middle.types.StType = null;
					if i < u.fn_params.len {
						pty = u.fn_params.data[i];
					}
					let aty = expr_type(cg, ae, pty);
					if back.codegen.types.param_ty.is_noundef(pty)
						|| back.codegen.types.param_ty.is_noundef(aty) {
						call_site.noundef(cg, res, attr_idx);
					}
					if back.codegen.types.param_ty.is_nonnull_ptr(pty)
						|| back.codegen.types.param_ty.is_nonnull_ptr(aty) {
						call_site.nonnull(cg, res, attr_idx);
					}
					call_site.ptr_deref(
						cg,
						res,
						attr_idx,
						if back.codegen.types.param_ty.is_nonnull_ptr(aty) { aty } else { pty }
					);
				}
				if ret_u.kind == middle.types.TypeKind.Never {
					return finish_divergent(cg, expected);
				}
				return res;
			}
			.TupleIndex => {
				let lhs_ty *mut middle.types.StType = expr_type(cg, lhs, null);
				let mut lu *mut middle.types.StType = middle.types.underlying(lhs_ty);
				let log_idx = a.expr_int_val(e) cast usize;
				if lu.kind == middle.types.TypeKind.Pointer {
					let ptr = expr(cg, lhs, lhs_ty);
					let tup_u *mut middle.types.StType =
						middle.types.underlying(lu.base_type());
					if tup_u.kind == middle.types.TypeKind.Tuple && log_idx < tup_u.fields.len {
						let phys_idx = tup_u.tuple_log_to_phys.data[log_idx];
						let tup_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							tup_u
						);
						let fptr bind.llvm.core.Value = bind.llvm.ir.struct_gep(
							&cg.lc.builder,
							tup_ll,
							ptr,
							phys_idx,
							c"tfld"
						);
						let fld_ty = tup_u.fields.data[log_idx];
						let fld_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							fld_ty
						);
						let ld = bind.llvm.ir.load(&cg.lc.builder, fld_ll, fptr, c"tfldld");
						apply_load_attrs(cg, fld_ty, ld);
						return ld;
					}
					return empty_ll.val();
				}
				if lu.kind == middle.types.TypeKind.Tuple && log_idx < lu.fields.len {
					let phys_idx = lu.tuple_log_to_phys.data[log_idx];
					let agg = expr(cg, lhs, lhs_ty);
					if !is_empty_ll.val(agg) {
						return bind.llvm.ir.extract_value(
							&cg.lc.builder,
							agg,
							phys_idx,
							c"rtfld"
						);
					}
				}
				return empty_ll.val();
			}
			.Member => {
				let ssym ?*opaque = a.expr_sema_sym(e);
				if ssym != null {
					let sym = ssym cast *middle.symbol.Symbol;
					if sym.kind == middle.symbol.SymKind.Fn {
						if sym.fn_decl.is_valid()
							&& a.fn_flag(sym.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO) {
							return empty_ll.val();
						}
						let fn_slot ?*mut FnSlot = find.function(cg, sym.mangled);
						if fn_slot != null {
							return fn_slot.fn_val;
						}
					} else if sym.kind == middle.symbol.SymKind.Const && sym.has_const_value {
						if sym.const_value_is_str {
							return string_slice(cg, sym.comptime_str_val);
						}
						let cty ?*mut middle.types.StType = sym.ty;
						if cty == null {
							return empty_ll.val();
						}
						let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							cty
						);
						if sym.const_value_is_float {
							return bind.llvm.core.constant.real(ll_ty, sym.const_flt_val);
						}
						return bind.llvm.core.constant.integer(ll_ty, sym.const_int_val, false);
					} else if sym.kind == middle.symbol.SymKind.Var || sym.kind
						== middle.symbol.SymKind.Const {
						let glob_slot ?*mut GlobalSlot = find.global(cg, sym.mangled);
						if glob_slot != null {
							let ld = bind.llvm.ir.load(
								&cg.lc.builder,
								glob_slot.ll_ty,
								glob_slot.ptr,
								c"gld"
							);
							apply_load_attrs(cg, glob_slot.st_ty, ld);
							return ld;
						}
					}
				}
				let mem_name []u8 = a.expr_member(e);
				let lhs_ty *mut middle.types.StType = expr_type(cg, lhs, null);
				let lu *mut middle.types.StType = middle.types.underlying(lhs_ty);
				if lu.kind == middle.types.TypeKind.Enum {
					let idx = middle.types.field_index(lu, mem_name);
					if idx >= 0 {
						return unit_enum(cg, lu, idx cast usize);
					}
				}
				if lu.kind == middle.types.TypeKind.Array && std.str.eq(mem_name, "len") {
					let usize_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						cg.sema.tx.usize_t
					);
					return bind.llvm.core.constant.integer(usize_ll, lu.array_len cast u64, false);
				}
				if lu.kind == middle.types.TypeKind.Slice {
					let sv = expr(cg, lhs, lhs_ty);
					if std.str.eq(mem_name, "ptr") {
						return bind.llvm.ir.extract_value(&cg.lc.builder, sv, 0, c"sptr");
					}
					return bind.llvm.ir.extract_value(&cg.lc.builder, sv, 1, c"slen");
				}
				let mut fld_ty *mut middle.types.StType = cg.sema.tx.unit_t;
				let fptr = lvalue.emit(cg, e, &fld_ty);
				if !is_empty_ll.val(fptr) {
					let fld_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						fld_ty
					);
					let ld bind.llvm.core.Value = bind.llvm.ir.load(
						&cg.lc.builder,
						fld_ll,
						fptr,
						c"fldld"
					);
					apply_access_attrs(cg, e, ld);
					apply_load_attrs(cg, fld_ty, ld);
					return ld;
				}
				if lu.kind == middle.types.TypeKind.Struct {
					let fidx = middle.types.field_index(lu, mem_name);
					if fidx >= 0 {
						let agg = expr(cg, lhs, lhs_ty);
						if !is_empty_ll.val(agg) {
							let phys = back.codegen.types.struct_phys_index(
								&cg.lc.ctx,
								&cg.lc.td,
								lu,
								fidx cast usize
							);
							return bind.llvm.ir.extract_value(
								&cg.lc.builder,
								agg,
								phys,
								c"rfld"
							);
						}
					}
				}
				return empty_ll.val();
			}
			.Index => {
				if lhs.is_valid() && a.expr_kind(lhs) == front.aosoa.ExprKind.VariadicSplice {
					let index = a.variadic_index(e);
					let frame ?*MacroFrame = cg.macro_frame;
					if frame != null && index < macro_pack_len(cg) {
						let position = frame.fixed + index;
						let arg front.aosoa.ExprId = .{ raw = a.span_get(frame.args, position) };
						return macro_argument(cg, frame, position, expr_type(cg, arg, expected));
					}
					return empty_ll.val();
				}
				let idx_low = a.expr_index_low(e);
				if idx_low.is_valid() {
					let cv_slice = cg.sema.eval_const(e);
				if cv_slice.kind == .Str {
					return string_slice(cg, cv_slice.str_val);
				}
				let base_ty *mut middle.types.StType = expr_type(cg, lhs, null);
					let bv = expr(cg, lhs, base_ty);
					let lv_raw = expr(cg, idx_low, cg.sema.tx.usize_t);
					let lv bind.llvm.core.Value = emit_util.cast_val(
						cg,
						lv_raw,
						expr_type(cg, idx_low, cg.sema.tx.usize_t),
						base_ty,
						false
					);
					let shifted bind.llvm.core.Value = bind.llvm.ir.lshr(
						&cg.lc.builder,
						bv,
						lv,
						c"bsh"
					);
					let res_ty *mut middle.types.StType = expr_type(cg, e, expected);
					let res_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						res_ty
					);
					let bu *mut middle.types.StType = middle.types.underlying(base_ty);
					let ru *mut middle.types.StType = middle.types.underlying(res_ty);
					if ru.width < bu.width {
						return bind.llvm.ir.trunc(&cg.lc.builder, shifted, res_ll, c"btr");
					}
					return shifted;
				}
				let mut elem_ty *mut middle.types.StType = cg.sema.tx.unit_t;
				let eptr = lvalue.emit(cg, e, &elem_ty);
				if !is_empty_ll.val(eptr) {
					let elem_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						elem_ty
					);
					let ld bind.llvm.core.Value = bind.llvm.ir.load(
						&cg.lc.builder,
						elem_ll,
						eptr,
						c"idxld"
					);
					apply_access_attrs(cg, e, ld);
					apply_load_attrs(cg, elem_ty, ld);
					return ld;
				}
				return empty_ll.val();
			}
			.TupleLit => {
				let ty *mut middle.types.StType = expr_type(cg, e, expected);
				let u *mut middle.types.StType = middle.types.underlying(ty);
				let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					u
				);
				let mut agg bind.llvm.core.Value = bind.llvm.core.constant.null_value(ll_ty);
				let args = a.expr_args(e);
				if u.kind == middle.types.TypeKind.Tuple && args.len > 0 {
					for let mut i usize = 0; i < (args.len cast usize); i += 1 {
						let ae front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
						let fty *mut middle.types.StType = u.fields.data[i];
						let raw_val bind.llvm.core.Value = expr(cg, ae, fty);
						let fval bind.llvm.core.Value = val_conv.coerce(
							cg,
							raw_val,
							expr_type(cg, ae, fty),
							fty
						);
						let phys_idx = u.tuple_log_to_phys.data[i];
						agg = bind.llvm.ir.insert.value(
							&cg.lc.builder,
							agg,
							fval,
							phys_idx,
							c"tupinit"
						);
					}
				}
				return agg;
			}
			.StructLit => {
				let ty *mut middle.types.StType = expr_type(cg, e, expected);
				let u *mut middle.types.StType = middle.types.underlying(ty);
				let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					u
				);
				let mut agg bind.llvm.core.Value = bind.llvm.core.constant.null_value(ll_ty);
				let fnames = a.expr_field_names(e);
				let args = a.expr_args(e);
				if u.kind == middle.types.TypeKind.Union && fnames.len > 0 {
					let fidx isize = middle.types.field_index(
						u,
						a.str(.{ raw = a.span_get(fnames, 0) })
					);
					if fidx >= 0 {
						let utmp bind.llvm.core.Value = alloca_in_entry(cg, ll_ty, c"utmp", u);
						let _ = bind.llvm.ir.store(&cg.lc.builder, agg, utmp);
						let fty *mut middle.types.StType = u.fields.data[fidx cast usize];
						let fval bind.llvm.core.Value = expr(
							cg,
							.{ raw = a.span_get(args, 0) },
							fty
						);
						let _ = bind.llvm.ir.store(&cg.lc.builder, fval, utmp);
						return bind.llvm.ir.load(&cg.lc.builder, ll_ty, utmp, c"uninit");
					}
				}
				if u.kind == middle.types.TypeKind.Struct {
					for let mut i usize = 0; i < (fnames.len cast usize); i += 1 {
						let fidx isize = middle.types.field_index(
							u,
							a.str(.{ raw = a.span_get(fnames, i) })
						);
						if fidx >= 0 {
							let fty *mut middle.types.StType = u.fields.data[fidx cast usize];
							let fval bind.llvm.core.Value = expr(
								cg,
								.{ raw = a.span_get(args, i) },
								fty
							);
							let phys = back.codegen.types.struct_phys_index(
								&cg.lc.ctx,
								&cg.lc.td,
								u,
								fidx cast usize
							);
							agg = bind.llvm.ir.insert.value(
								&cg.lc.builder,
								agg,
								fval,
								phys,
								c"stinit"
							);
						}
					}
				}
				return agg;
			}
			.VariantInit => {
				let ety *mut middle.types.StType = expr_type(cg, e, expected);
				let eu *mut middle.types.StType = middle.types.underlying(ety);
				let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					eu
				);
				if eu.kind == middle.types.TypeKind.Enum {
					let vidx = middle.types.field_index(eu, a.expr_member(e));
					if vidx >= 0 && (vidx cast usize) < eu.enum_variants.len {
						let tag_ll bind.llvm.core.Type =
							back.codegen.types.to_llvm.type_of(
								&cg.lc.ctx,
								&cg.lc.td,
								eu.base_type()
							);
						let tag_val bind.llvm.core.Value = bind.llvm.core.constant.integer(
							tag_ll,
							eu.enum_values.data[vidx cast usize],
							false
						);
						let slot bind.llvm.core.Value = alloca_in_entry(cg, ll_ty, c"evtmp", eu);
						let _ = bind.llvm.ir.store(
							&cg.lc.builder,
							bind.llvm.core.constant.null_value(ll_ty),
							slot
						);
						let ptr_bytes usize =
							bind.llvm.target.data.pointer_size(&cg.lc.td) cast usize;
						let ni = middle.types.enum_layout.niche_info(eu, ptr_bytes);
						if !ni.is_niche_packed {
							let tag_ptr bind.llvm.core.Value = bind.llvm.ir.struct_gep(
								&cg.lc.builder,
								ll_ty,
								slot,
								0,
								c"evtag"
							);
							let _ = bind.llvm.ir.store(&cg.lc.builder, tag_val, tag_ptr);
						}
						let vi = eu.enum_variants.data[vidx cast usize];
						let args = a.expr_args(e);
						let fnames = a.expr_field_names(e);
						if args.len > 0 && vi.field_types.len > 0 {
							let pay_st bind.llvm.core.Type =
								back.codegen.types.tagged_enum_payload_struct(
									&cg.lc.ctx,
									&cg.lc.td,
									&vi
								);
							let pay_ptr bind.llvm.core.Value = if ni.is_niche_packed {
								slot
							} else {
								bind.llvm.ir.struct_gep(
									&cg.lc.builder,
									ll_ty,
									slot,
									1,
									c"evpay"
								)
							};
							for let mut i usize = 0; i < (fnames.len cast usize); i += 1 {
								let fn_i []u8 = a.str(.{ raw = a.span_get(fnames, i) });
								let mut fidx isize = -1;
								for let mut k usize = 0; k < vi.field_names.len; k += 1 {
									if std.str.eq(vi.field_names.data[k], fn_i) {
										fidx = k cast isize;
										break;
									}
								}
								if fidx >= 0 && (fidx cast usize) < vi.field_types.len {
									let fty *mut middle.types.StType =
										vi.field_types.data[fidx cast usize];
									let fval bind.llvm.core.Value = expr(
										cg,
										.{ raw = a.span_get(args, i) },
										fty
									);
									let fptr bind.llvm.core.Value = bind.llvm.ir.struct_gep(
										&cg.lc.builder,
										pay_st,
										pay_ptr,
										fidx cast u32,
										c"evfld"
									);
									let _ = bind.llvm.ir.store(&cg.lc.builder, fval, fptr);
								}
							}
						}
						return bind.llvm.ir.load(&cg.lc.builder, ll_ty, slot, c"evld");
					}
				}
				return bind.llvm.core.constant.null_value(ll_ty);
			}
			.Block | .If | .Match => {
				let ty *mut middle.types.StType = expr_type(cg, e, expected);
				let u *mut middle.types.StType = middle.types.underlying(ty);
				let is_void bool = middle.types.is_ty.unit(u)
					|| u.kind == middle.types.TypeKind.Never;
				let ll_ty bind.llvm.core.Type = if is_void {
					bind.llvm.core.type.void_type(&cg.lc.ctx)
				} else {
					back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, ty)
				};
				let prev_slot = cg.yield_slot;
				let prev_ty ?*mut middle.types.StType = cg.yield_ty;
				let prev_end ?*opaque = cg.yield_end_bb;
				let prev_yd = cg.yield_scope_depth;
				let prev_yi = cg.yield_implicit;
				let res_slot bind.llvm.core.Value = if is_void {
					empty_ll.val()
				} else {
					alloca_in_entry(cg, ll_ty, c"blk.tmp", ty)
				};
				let end_bb *opaque = bind.llvm.core.basic_block.append(
					&cg.lc.ctx,
					cg.current_fn,
					c"blk.end"
				);
				cg.yield_slot = res_slot;
				cg.yield_ty = ty;
				cg.yield_end_bb = end_bb;
				cg.yield_scope_depth = cg.scope_depth;
				cg.yield_implicit = true;
				let blk = a.expr_block(e);
				if blk.is_valid() && cg.has_emit_stmt_cb {
					cg.emit_stmt_cb(cg, blk);
				}
				if !block_has_terminator(cg) {
					let _ = bind.llvm.ir.branch(&cg.lc.builder, end_bb);
				}
				bind.llvm.ir.position.at_end(&cg.lc.builder, end_bb);
				cg.yield_slot = prev_slot;
				cg.yield_ty = prev_ty;
				cg.yield_end_bb = prev_end;
				cg.yield_scope_depth = prev_yd;
				cg.yield_implicit = prev_yi;
				if is_void {
					return empty_ll.val();
				}
				return bind.llvm.ir.load(&cg.lc.builder, ll_ty, res_slot, c"blk");
			}
			.ArrayLit => {
				let ty *mut middle.types.StType = expr_type(cg, e, expected);
				let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					ty
				);
				let u *mut middle.types.StType = middle.types.underlying(ty);
				let elem_ty *mut middle.types.StType = u.base_type();
				let mut agg bind.llvm.core.Value = bind.llvm.core.constant.null_value(ll_ty);
				let args = a.expr_args(e);
				for let mut i usize = 0; i < (args.len cast usize); i += 1 {
					let v bind.llvm.core.Value = expr(
						cg,
						.{ raw = a.span_get(args, i) },
						elem_ty
					);
					agg = bind.llvm.ir.insert.value(&cg.lc.builder, agg, v, i cast u32, c"arrinit");
				}
				return agg;
			}
			.Slice => {
				let usize_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					cg.sema.tx.usize_t
				);
				// Macro variadic splice: ([mapper(...)])[..]
				let frame ?*MacroFrame = cg.macro_frame;
				if frame != null && lhs.is_valid() && a.expr_kind(lhs)
					== front.aosoa.ExprKind.ArrayLit && a.expr_args(lhs).len == 1 {
					let elem0 front.aosoa.ExprId = .{ raw = a.span_get(a.expr_args(lhs), 0) };
					if elem0.is_valid() && a.expr_kind(elem0) == front.aosoa.ExprKind.Call
						&& a.expr_args(elem0).len == 1 {
						let e0a0 front.aosoa.ExprId = .{ raw = a.span_get(a.expr_args(elem0), 0) };
						if e0a0.is_valid()
							&& a.expr_kind(e0a0) == front.aosoa.ExprKind.VariadicSplice {
							let map_ty *mut middle.types.StType = expr_type(cg, elem0, null);
							let sl_st *mut middle.types.StType =
								cg.sema.tx.slice(map_ty, false, false);
							let sl_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
								&cg.lc.ctx,
								&cg.lc.td,
								sl_st
							);
							let n_va = macro_pack_len(cg);
							if n_va == 0 {
								let ptr_bytes usize =
									bind.llvm.target.data.pointer_size(&cg.lc.td) cast usize;
								let al = middle.types.layout.align(map_ty, ptr_bytes);
								let usize_ll bind.llvm.core.Type =
									back.codegen.types.to_llvm.type_of(
									&cg.lc.ctx,
									&cg.lc.td,
									cg.sema.tx.usize_t
								);
								let ptr_ll bind.llvm.core.Type = bind.llvm.core.type.pointer(
									&cg.lc.ctx,
									0
								);
								let dptr bind.llvm.core.Value = bind.llvm.ir.inttoptr(
									&cg.lc.builder,
									bind.llvm.core.constant.integer(usize_ll, al cast u64, false),
									ptr_ll,
									c"esptr"
								);
								let mut eagg bind.llvm.core.Value =
									bind.llvm.core.constant.undef(sl_ll);
								eagg = bind.llvm.ir.insert.value(
									&cg.lc.builder,
									eagg,
									dptr,
									0,
									c"es0"
								);
								eagg = bind.llvm.ir.insert.value(
									&cg.lc.builder,
									eagg,
									bind.llvm.core.constant.integer(usize_ll, 0, false),
									1,
									c"es1"
								);
								return eagg;
							}
							let elem_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
								&cg.lc.ctx,
								&cg.lc.td,
								map_ty
							);
							let arr_ll bind.llvm.core.Type = bind.llvm.core.type.array(
								elem_ll,
								n_va cast u64
							);
							let arr_ptr bind.llvm.core.Value =
								alloca_in_entry(cg, arr_ll, c"msplice");
							let e0_lhs = a.expr_lhs(elem0);
							let m_callee_ty *mut middle.types.StType = expr_type(cg, e0_lhs, null);
							let m_u *mut middle.types.StType =
								middle.types.underlying(m_callee_ty);
							let m_fn_ll bind.llvm.core.Type = back.codegen.types.to_llvm.fn_type(
								&cg.lc.ctx,
								&cg.lc.td,
								m_u
							);
							let m_callee = expr(cg, e0_lhs, m_callee_ty);
							let mut m_pty ?*mut middle.types.StType = null;
							if m_u.fn_params.len > 0 {
								m_pty = m_u.fn_params.data[0];
							}
							let mut m_pfx []u8 = "";
							let e0_ssym ?*opaque = if e0_lhs.is_valid() {
								a.expr_sema_sym(e0_lhs)
							} else {
								null
							};
							if e0_ssym != null {
								let msym = e0_ssym cast *middle.symbol.Symbol;
								let mut plen usize = if (msym.mangled.len >= 3
									&& std.str.eq(msym.mangled[0..3], "st$")) { 3 } else { 0 };
								for plen < msym.mangled.len && msym.mangled[plen] != '$'
									&& msym.mangled[plen] != '(' && msym.mangled[plen] != '<' {
									plen += 1;
								}
								m_pfx = msym.mangled[0..plen];
							}
							for let mut vi usize = 0; vi < n_va; vi += 1 {
								let va_index = frame.fixed + vi;
								let va_e front.aosoa.ExprId = .{
									raw = a.span_get(frame.args, va_index)
								};
								let av_raw bind.llvm.core.Value =
									macro_argument(cg, frame, va_index, null);
								let av_ty *mut middle.types.StType = expr_type(cg, va_e, null);
								let mut call_fn_ll = m_fn_ll;
								let mut call_callee = m_callee;
								let mut call_pty ?*mut middle.types.StType = m_pty;
								let mut call_abi_stella bool =
									m_u.fn_abi == middle.types.AbiKind.Stella;
								let mut matched_fn = false;
								if e0_ssym != null {
									let msym_g *middle.symbol.Symbol =
										e0_ssym cast *middle.symbol.Symbol;
									let gf_len = cg.sema.generic_fns.len;
									for let mut gi usize = 0; gi < gf_len; gi += 1 {
										let ginst middle.sema.validation.GenericFnInst =
											cg.sema.generic_fns.data[gi];
										if ginst.origin_fn.is_valid()
											&& std.str.eq(a.fn_name(ginst.origin_fn), msym_g.simple)
											&& ginst.args.len == 1
											&& middle.types.eq(ginst.args.data[0], av_ty) {
											let gsym ?*mut middle.symbol.Symbol = ginst.sym;
											if gsym != null {
												let fslot ?*mut FnSlot = find.function(
													cg,
													gsym.mangled
												);
												if fslot != null {
													call_fn_ll = fslot.fn_ll_ty;
													call_callee = fslot.fn_val;
													call_pty = if fslot.st_ty.fn_params.len > 0 {
														fslot.st_ty.fn_params.data[0]
													} else {
														av_ty
													};
													call_abi_stella = fslot.st_ty.fn_abi == .Stella;
													matched_fn = true;
												}
												break;
											}
										}
									}
								}
								if !matched_fn && m_pfx.len > 0 {
									for let mut fi usize = 0; fi < cg.functions.len; fi += 1 {
										let fslot *mut FnSlot = &cg.functions.data[fi];
										let pfx_match bool = fslot.name.len >= m_pfx.len
											&& std.str.eq(fslot.name[0..m_pfx.len], m_pfx)
											&& (fslot.name.len == m_pfx.len
											|| fslot.name[m_pfx.len] == '$'
											|| fslot.name[m_pfx.len] == '('
											|| fslot.name[m_pfx.len] == '<');
										if pfx_match && fslot.st_ty.fn_params.len == 1
											&& middle.types.eq(
												fslot.st_ty.fn_params.data[0],
												av_ty
											) {
											call_fn_ll = fslot.fn_ll_ty;
											call_callee = fslot.fn_val;
											call_pty = fslot.st_ty.fn_params.data[0];
											call_abi_stella = fslot.st_ty.fn_abi
												== middle.types.AbiKind.Stella;
											break;
										}
									}
								}
								let mut av = av_raw;
								if call_pty != null {
									if !middle.types.eq(av_ty, call_pty) {
										av = emit_util.cast_val(cg, av_raw, av_ty, call_pty, false);
									}
								}
								let mut farg [1]*opaque;
								farg[0] = av.handle;
								let mv bind.llvm.core.Value = bind.llvm.ir.call(
									&cg.lc.builder,
									call_fn_ll,
									call_callee,
									&farg[0],
									1,
									c"mcall"
								);
								if call_abi_stella {
									bind.llvm.core.set.call_conv.instr(mv, 8);
								}
								let mut gidx [2]*opaque;
								let zero_u = bind.llvm.core.constant.integer(usize_ll, 0, false);
								gidx[0] = zero_u.handle;
								gidx[1] = bind.llvm.core.constant.integer(
									usize_ll,
									vi cast u64,
									false
								).handle;
								let ep bind.llvm.core.Value = bind.llvm.ir.gep(
									&cg.lc.builder,
									arr_ll,
									arr_ptr,
									&gidx[0],
									2,
									c"msp"
								);
								let _ = bind.llvm.ir.store(&cg.lc.builder, mv, ep);
							}
							let mut agg bind.llvm.core.Value =
								bind.llvm.core.constant.null_value(sl_ll);
							agg = bind.llvm.ir.insert.value(
								&cg.lc.builder,
								agg,
								arr_ptr,
								0,
								c"sl0"
							);
							agg = bind.llvm.ir.insert.value(
								&cg.lc.builder,
								agg,
								bind.llvm.core.constant.integer(usize_ll, n_va cast u64, false),
								1,
								c"sl1"
							);
							return agg;
						}
					}
				}
				let cv_slice = cg.sema.eval_const(e);
				if cv_slice.kind == .Str {
					return string_slice(cg, cv_slice.str_val);
				}
				let base_ty *mut middle.types.StType = expr_type(cg, lhs, null);
				let u *mut middle.types.StType = middle.types.underlying(base_ty);
				let mut base_ptr = empty_ll.val();
				let mut base_len bind.llvm.core.Value = bind.llvm.core.constant.integer(
					usize_ll,
					0,
					false
				);
				if u.kind == middle.types.TypeKind.Pointer {
					base_ptr = expr(cg, lhs, base_ty);
				} else if u.kind == middle.types.TypeKind.Array {
					base_ptr = lvalue.emit(cg, lhs, null);
					if is_empty_ll.val(base_ptr) {
						let arr_ll2 bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							u
						);
						let tmp_a bind.llvm.core.Value = alloca_in_entry(cg, arr_ll2, c"arrtmp");
						let av2 = expr(cg, lhs, base_ty);
						let _ = bind.llvm.ir.store(&cg.lc.builder, av2, tmp_a);
						base_ptr = tmp_a;
					}
					base_len = bind.llvm.core.constant.integer(
						usize_ll,
						u.array_len cast u64,
						false
					);
				} else if u.kind == middle.types.TypeKind.Slice {
					let sv = expr(cg, lhs, base_ty);
					base_ptr = bind.llvm.ir.extract_value(&cg.lc.builder, sv, 0, c"sptr");
					base_len = bind.llvm.ir.extract_value(&cg.lc.builder, sv, 1, c"slen");
				}
				let idx_low = a.expr_index_low(e);
				let low bind.llvm.core.Value = if rhs.is_valid() {
					expr(cg, rhs, cg.sema.tx.usize_t)
				} else {
					bind.llvm.core.constant.integer(usize_ll, 0, false)
				};
				let high bind.llvm.core.Value = if idx_low.is_valid() {
					expr(cg, idx_low, cg.sema.tx.usize_t)
				} else {
					base_len
				};
				if cg.rt_bounds_check && !is_safe {
					let has_len bool = u.kind == middle.types.TypeKind.Array
						|| u.kind == middle.types.TypeKind.Slice;
					checked.slice_bounds(cg, low, high, base_len, has_len);
				}
				let elem_ty *mut middle.types.StType = u.base_type();
				let elem_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					elem_ty
				);
				let mut idxs [1]*opaque;
				idxs[0] = low.handle;
				let ptr_out bind.llvm.core.Value = bind.llvm.ir.gep(
					&cg.lc.builder,
					elem_ll,
					base_ptr,
					&idxs[0],
					1,
					c"slptr"
				);
				let len_out bind.llvm.core.Value = bind.llvm.ir.sub(
					&cg.lc.builder,
					high,
					low,
					c"sllen"
				);
				let sl_st *mut middle.types.StType = cg.sema.tx.slice(
					elem_ty,
					u.is_mutable,
					false
				);
				let sl_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					sl_st
				);
				let mut agg bind.llvm.core.Value = bind.llvm.core.constant.null_value(sl_ll);
				agg = bind.llvm.ir.insert.value(&cg.lc.builder, agg, ptr_out, 0, c"sl0");
				agg = bind.llvm.ir.insert.value(&cg.lc.builder, agg, len_out, 1, c"sl1");
				return agg;
			}
			.VaStart => {
				let args = a.expr_args(e);
				if args.len > 0 {
					let addr bind.llvm.core.Value = lvalue.emit(
						cg,
						.{ raw = a.span_get(args, 0) },
						null
					);
					let ptr_ty = bind.llvm.core.type.pointer(&cg.lc.ctx, 0);
					let mut pt [1]*opaque;
					pt[0] = ptr_ty.handle;
					let fn_ty bind.llvm.core.Type = bind.llvm.core.type.function(
						bind.llvm.core.type.void_type(&cg.lc.ctx),
						&pt[0],
						1,
						false
					);
					let existing ?*opaque = bind.llvm.core.fn_iter.named(
						&cg.lc.mod_ref,
						c"llvm.va_start.p0"
					);
					let intr bind.llvm.core.Value = if existing != null {
						bind.llvm.core.wrap.value(existing)
					} else {
						bind.llvm.core.add.function(&cg.lc.mod_ref, c"llvm.va_start.p0", fn_ty)
					};
					let mut ca [1]*opaque;
					ca[0] = addr.handle;
					let _ = bind.llvm.ir.call(&cg.lc.builder, fn_ty, intr, &ca[0], 1, c"");
				}
				return empty_ll.val();
			}
			.VaCopy => {
				let args = a.expr_args(e);
				if args.len >= 2 {
					let dst bind.llvm.core.Value = lvalue.emit(
						cg,
						.{ raw = a.span_get(args, 0) },
						null
					);
					let a1 front.aosoa.ExprId = .{ raw = a.span_get(args, 1) };
					let src_ty *mut middle.types.StType = expr_type(cg, a1, null);
					let src_u *mut middle.types.StType = middle.types.underlying(src_ty);
					let src bind.llvm.core.Value = if src_u.kind
						== middle.types.TypeKind.Pointer {
						expr(cg, a1, src_ty)
					} else {
						lvalue.emit(cg, a1, null)
					};
					let ptr_ty = bind.llvm.core.type.pointer(&cg.lc.ctx, 0);
					let mut pt [2]*opaque;
					pt[0] = ptr_ty.handle;
					pt[1] = ptr_ty.handle;
					let fn_ty bind.llvm.core.Type = bind.llvm.core.type.function(
						bind.llvm.core.type.void_type(&cg.lc.ctx),
						&pt[0],
						2,
						false
					);
					let existing ?*opaque = bind.llvm.core.fn_iter.named(
						&cg.lc.mod_ref,
						c"llvm.va_copy.p0"
					);
					let intr bind.llvm.core.Value = if existing != null {
						bind.llvm.core.wrap.value(existing)
					} else {
						bind.llvm.core.add.function(&cg.lc.mod_ref, c"llvm.va_copy.p0", fn_ty)
					};
					let mut ca [2]*opaque;
					ca[0] = dst.handle;
					ca[1] = src.handle;
					let _ = bind.llvm.ir.call(&cg.lc.builder, fn_ty, intr, &ca[0], 2, c"");
				}
				return empty_ll.val();
			}
			.VaEnd => {
				let args = a.expr_args(e);
				if args.len > 0 {
					let a0 front.aosoa.ExprId = .{ raw = a.span_get(args, 0) };
					let arg_ty *mut middle.types.StType = expr_type(cg, a0, null);
					let arg_u *mut middle.types.StType = middle.types.underlying(arg_ty);
					let addr bind.llvm.core.Value = if arg_u.kind
						== middle.types.TypeKind.Pointer {
						expr(cg, a0, arg_ty)
					} else {
						lvalue.emit(cg, a0, null)
					};
					let ptr_ty = bind.llvm.core.type.pointer(&cg.lc.ctx, 0);
					let mut pt [1]*opaque;
					pt[0] = ptr_ty.handle;
					let fn_ty bind.llvm.core.Type = bind.llvm.core.type.function(
						bind.llvm.core.type.void_type(&cg.lc.ctx),
						&pt[0],
						1,
						false
					);
					let existing ?*opaque = bind.llvm.core.fn_iter.named(
						&cg.lc.mod_ref,
						c"llvm.va_end.p0"
					);
					let intr bind.llvm.core.Value = if existing != null {
						bind.llvm.core.wrap.value(existing)
					} else {
						bind.llvm.core.add.function(&cg.lc.mod_ref, c"llvm.va_end.p0", fn_ty)
					};
					let mut ca [1]*opaque;
					ca[0] = addr.handle;
					let _ = bind.llvm.ir.call(&cg.lc.builder, fn_ty, intr, &ca[0], 1, c"");
				}
				return empty_ll.val();
			}
			.RtTrap => {
				emit_util.trap(cg);
				return finish_divergent(cg, expected);
			}
			.AtomicLoad | .AtomicStore | .AtomicSwap | .AtomicCas | .AtomicCasWeak
				| .AtomicFetchAdd | .AtomicFetchSub | .AtomicFetchAnd | .AtomicFetchOr
				| .AtomicFetchXor | .AtomicFence => {
				return atomic_builtin(cg, e, ek);
			}
			.VaArg => {
				let vat = a.expr_va_arg_ty(e);
				let arg_ty *mut middle.types.StType = if vat.is_valid() {
					cg.sema.resolve_type(vat)
				} else if expected != null {
					expected
				} else {
					cg.sema.tx.unit_t
				};
				let val_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					arg_ty
				);
				let a0 front.aosoa.ExprId = .{ raw = a.span_get(a.expr_args(e), 0) };
				let cur_ty *mut middle.types.StType = expr_type(cg, a0, null);
				let cur_u *mut middle.types.StType = middle.types.underlying(cur_ty);
				let cursor bind.llvm.core.Value = if cur_u.kind
					== middle.types.TypeKind.Pointer {
					expr(cg, a0, cur_ty)
				} else {
					lvalue.emit(cg, a0, null)
				};
				let ptr_ty = bind.llvm.core.type.pointer(&cg.lc.ctx, 0);
				let layout bind.llvm.core.Type = back.codegen.types.va_list_llvm_type(
					&cg.lc.ctx,
					cg.va_arch
				);
				let i8_ty = bind.llvm.core.type.int8(&cg.lc.ctx);
				let i32_ty = bind.llvm.core.type.int32(&cg.lc.ctx);
				let i64_ty = bind.llvm.core.type.int64(&cg.lc.ctx);
				let sz = bind.llvm.target.data.abi.size(&cg.lc.td, val_ll);
				let align = bind.llvm.target.data.abi.alignment(&cg.lc.td, val_ll) cast u64;
				let sz_rounded u64 = (sz + 7) & (~(7 cast u64));
				let val_u *mut middle.types.StType = middle.types.underlying(arg_ty);
				let floating = val_u.kind == middle.types.TypeKind.Float;
				let arch = cg.va_arch;
				if arch == 2 {
					// riscv64: { ptr }
					let slot bind.llvm.core.Value = bind.llvm.ir.struct_gep(
						&cg.lc.builder,
						layout,
						cursor,
						0,
						c"va.slot"
					);
					let mut p bind.llvm.core.Value = bind.llvm.ir.load(
						&cg.lc.builder,
						ptr_ty,
						slot,
						c"va.p"
					);
					if align > 8 {
						let pi bind.llvm.core.Value = bind.llvm.ir.ptrtoint(
							&cg.lc.builder,
							p,
							i64_ty,
							c"va.pi"
						);
						let pa bind.llvm.core.Value = bind.llvm.ir.add(
							&cg.lc.builder,
							pi,
							bind.llvm.core.constant.integer(i64_ty, align - 1, false),
							c"va.pa"
						);
						let pm bind.llvm.core.Value = bind.llvm.ir.bit.band(
							&cg.lc.builder,
							pa,
							bind.llvm.core.constant.integer(i64_ty, ~(align - 1), false),
							c"va.pm"
						);
						p = bind.llvm.ir.inttoptr(&cg.lc.builder, pm, ptr_ty, c"va.ap");
					}
					let mut gidx [1]*opaque;
					gidx[0] = bind.llvm.core.constant.integer(i64_ty, sz_rounded, false).handle;
					let nxt bind.llvm.core.Value = bind.llvm.ir.gep(
						&cg.lc.builder,
						i8_ty,
						p,
						&gidx[0],
						1,
						c"va.nxt"
					);
					let _ = bind.llvm.ir.store(&cg.lc.builder, nxt, slot);
					let mut ld bind.llvm.core.Value = bind.llvm.ir.load(
						&cg.lc.builder,
						val_ll,
						p,
						c"va.ld"
					);
					bind.llvm.core.set.alignment(&ld, 1);
					return ld;
				}
				let reg_bb *opaque = bind.llvm.core.basic_block.append(
					&cg.lc.ctx,
					cg.current_fn,
					c"va.reg"
				);
				let stk_bb *opaque = bind.llvm.core.basic_block.append(
					&cg.lc.ctx,
					cg.current_fn,
					c"va.stk"
				);
				let mrg_bb *opaque = bind.llvm.core.basic_block.append(
					&cg.lc.ctx,
					cg.current_fn,
					c"va.mrg"
				);
				let mut off_slot = empty_ll.val();
				let mut off = empty_ll.val();
				let mut next_off = empty_ll.val();
				let mut top_idx u32 = 3;
				let mut stk_idx u32 = 2;
				if arch == 1 {
					// aarch64: { ptr stack, ptr gr_top, ptr vr_top, i32 gr_offs, i32 vr_offs }
					off_slot = bind.llvm.ir.struct_gep(
						&cg.lc.builder,
						layout,
						cursor,
						if floating { (4 cast u32) } else { (3 cast u32) },
						c"va.os"
					);
					off = bind.llvm.ir.load(&cg.lc.builder, i32_ty, off_slot, c"va.off");
					if !floating && align > 8 {
						let oa bind.llvm.core.Value = bind.llvm.ir.add(
							&cg.lc.builder,
							off,
							bind.llvm.core.constant.integer(i32_ty, 15, false),
							c"va.oa"
						);
						off = bind.llvm.ir.bit.band(
							&cg.lc.builder,
							oa,
							bind.llvm.core.constant.integer(i32_ty, 0xFFFFFFF0, false),
							c"va.om"
						);
					}
					let step u64 = if floating { (16 cast u64) } else { sz_rounded };
					next_off = bind.llvm.ir.add(
						&cg.lc.builder,
						off,
						bind.llvm.core.constant.integer(i32_ty, step, false),
						c"va.no"
					);
					let _ = bind.llvm.ir.store(&cg.lc.builder, next_off, off_slot);
					let cond bind.llvm.core.Value = bind.llvm.ir.compare.integer(
						&cg.lc.builder,
						bind.llvm.IntPredicate.SignedLessOrEqual,
						next_off,
						bind.llvm.core.constant.integer(i32_ty, 0, false),
						c"va.inreg"
					);
					let _ = bind.llvm.ir.cond_branch(&cg.lc.builder, cond, reg_bb, stk_bb);
					top_idx = if floating { (2 cast u32) } else { (1 cast u32) };
					stk_idx = 0;
				} else {
					// x86_64: { i32 gp_offset, i32 fp_offset, ptr overflow_arg_area, ptr
					// reg_save_area
					// }
					off_slot = bind.llvm.ir.struct_gep(
						&cg.lc.builder,
						layout,
						cursor,
						if floating { (1 cast u32) } else { (0 cast u32) },
						c"va.os"
					);
					off = bind.llvm.ir.load(&cg.lc.builder, i32_ty, off_slot, c"va.off");
					let step u64 = if floating { (16 cast u64) } else { sz_rounded };
					next_off = bind.llvm.ir.add(
						&cg.lc.builder,
						off,
						bind.llvm.core.constant.integer(i32_ty, step, false),
						c"va.no"
					);
					let limit u64 = (if floating { 176 cast u64 } else { 48 cast u64 }) - step;
					let cond bind.llvm.core.Value = bind.llvm.ir.compare.integer(
						&cg.lc.builder,
						bind.llvm.IntPredicate.UnsignedLessOrEqual,
						off,
						bind.llvm.core.constant.integer(i32_ty, limit, false),
						c"va.inreg"
					);
					let _ = bind.llvm.ir.cond_branch(&cg.lc.builder, cond, reg_bb, stk_bb);
					top_idx = 3;
					stk_idx = 2;
				}
				bind.llvm.ir.position.at_end(&cg.lc.builder, reg_bb);
				let top_slot bind.llvm.core.Value = bind.llvm.ir.struct_gep(
					&cg.lc.builder,
					layout,
					cursor,
					top_idx,
					c"va.ts"
				);
				let top bind.llvm.core.Value = bind.llvm.ir.load(
					&cg.lc.builder,
					ptr_ty,
					top_slot,
					c"va.top"
				);
				let wide_off bind.llvm.core.Value = if arch == 1 {
					bind.llvm.ir.sext(&cg.lc.builder, off, i64_ty, c"va.wo")
				} else {
					bind.llvm.ir.zext(&cg.lc.builder, off, i64_ty, c"va.wo")
				};
				let mut ridx [1]*opaque;
				ridx[0] = wide_off.handle;
				let reg_ptr bind.llvm.core.Value = bind.llvm.ir.gep(
					&cg.lc.builder,
					i8_ty,
					top,
					&ridx[0],
					1,
					c"va.rp"
				);
				if arch == 0 {
					let _ = bind.llvm.ir.store(&cg.lc.builder, next_off, off_slot);
				}
				let _ = bind.llvm.ir.branch(&cg.lc.builder, mrg_bb);
				bind.llvm.ir.position.at_end(&cg.lc.builder, stk_bb);
				let s_slot bind.llvm.core.Value = bind.llvm.ir.struct_gep(
					&cg.lc.builder,
					layout,
					cursor,
					stk_idx,
					c"va.ss"
				);
				let mut stk_ptr bind.llvm.core.Value = bind.llvm.ir.load(
					&cg.lc.builder,
					ptr_ty,
					s_slot,
					c"va.sp"
				);
				if align > 8 {
					let pi bind.llvm.core.Value = bind.llvm.ir.ptrtoint(
						&cg.lc.builder,
						stk_ptr,
						i64_ty,
						c"va.pi"
					);
					let pa bind.llvm.core.Value = bind.llvm.ir.add(
						&cg.lc.builder,
						pi,
						bind.llvm.core.constant.integer(i64_ty, align - 1, false),
						c"va.pa"
					);
					let pm bind.llvm.core.Value = bind.llvm.ir.bit.band(
						&cg.lc.builder,
						pa,
						bind.llvm.core.constant.integer(i64_ty, ~(align - 1), false),
						c"va.pm"
					);
					stk_ptr = bind.llvm.ir.inttoptr(&cg.lc.builder, pm, ptr_ty, c"va.ap");
				}
				let mut sidx [1]*opaque;
				sidx[0] = bind.llvm.core.constant.integer(i64_ty, sz_rounded, false).handle;
				let nxt_s bind.llvm.core.Value = bind.llvm.ir.gep(
					&cg.lc.builder,
					i8_ty,
					stk_ptr,
					&sidx[0],
					1,
					c"va.ns"
				);
				let _ = bind.llvm.ir.store(&cg.lc.builder, nxt_s, s_slot);
				let _ = bind.llvm.ir.branch(&cg.lc.builder, mrg_bb);
				bind.llvm.ir.position.at_end(&cg.lc.builder, mrg_bb);
				let phi bind.llvm.core.Value = bind.llvm.ir.phi(&cg.lc.builder, ptr_ty, c"va.arg");
				let mut pvals [2]*opaque;
				let mut pblks [2]*opaque;
				pvals[0] = reg_ptr.handle;
				pvals[1] = stk_ptr.handle;
				pblks[0] = reg_bb;
				pblks[1] = stk_bb;
				bind.llvm.ir.add.incoming(phi, &pvals[0], &pblks[0], 2);
				let mut ld bind.llvm.core.Value = bind.llvm.ir.load(
					&cg.lc.builder,
					val_ll,
					phi,
					c"va.ld"
				);
				bind.llvm.core.set.alignment(&ld, 1);
				return ld;
			}
			.Offsetof => {
				let lsty ?*opaque = if lhs.is_valid() { a.expr_sema_ty(lhs) } else { null };
				let op_ty *mut middle.types.StType = if lsty != null {
					(lsty mutcast) cast *mut middle.types.StType
				} else if lhs.is_valid() && a.expr_kind(lhs) == .TypeValue {
					cg.sema.resolve_type(a.expr_layout_type(lhs))
				} else {
					expr_type(cg, lhs, null)
				};
				let op_u *mut middle.types.StType = middle.types.underlying(op_ty);
				let mut res_val u64 = 0;
				if op_u.kind == middle.types.TypeKind.Struct {
					let fidx = middle.types.field_index(op_u, a.expr_offsetof_member(e));
					if fidx >= 0 {
						let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							op_u
						);
						let phys = back.codegen.types.struct_phys_index(
							&cg.lc.ctx,
							&cg.lc.td,
							op_u,
							fidx cast usize
						);
						res_val = bind.llvm.target.data.offset_of_element(
							&cg.lc.td,
							ll_ty,
							phys
						);
					}
				}
				let usize_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					cg.sema.tx.usize_t
				);
				return bind.llvm.core.constant.integer(usize_ll, res_val, false);
			}
			.Sizeof | .Alignof | .Bitsof => {
				let lsty ?*opaque = if lhs.is_valid() { a.expr_sema_ty(lhs) } else { null };
				let op_ty *mut middle.types.StType = if lsty != null {
					(lsty mutcast) cast *mut middle.types.StType
				} else if lhs.is_valid() && a.expr_kind(lhs) == .TypeValue {
					cg.sema.resolve_type(a.expr_layout_type(lhs))
				} else {
					expr_type(cg, lhs, null)
				};
				let op_u *mut middle.types.StType = middle.types.underlying(op_ty);
				let mut res_val u64 = 0;
				if middle.types.is_ty.unit(op_u) || op_u.kind == middle.types.TypeKind.Never {
					if ek == front.aosoa.ExprKind.Alignof {
						res_val = 1;
					}
				} else {
					let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						op_u
					);
					if ek == front.aosoa.ExprKind.Sizeof {
						res_val = bind.llvm.target.data.abi.size(&cg.lc.td, ll_ty);
					} else if ek == front.aosoa.ExprKind.Alignof {
						res_val = back.codegen.types.effective_align(
							&cg.lc.ctx,
							&cg.lc.td,
							op_u
						) cast u64;
					} else if op_u.kind == middle.types.TypeKind.UInt
						|| op_u.kind == middle.types.TypeKind.SInt
						|| op_u.kind == middle.types.TypeKind.Float {
						res_val = op_u.width cast u64;
					} else {
						res_val = bind.llvm.target.data.abi.size(&cg.lc.td, ll_ty) * 8;
					}
				}
				let usize_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					cg.sema.tx.usize_t
				);
				return bind.llvm.core.constant.integer(usize_ll, res_val, false);
			}
			.NameOfType => {
				let lsty ?*opaque = if lhs.is_valid() { a.expr_sema_ty(lhs) } else { null };
				let op_ty *mut middle.types.StType = if lsty != null {
					(lsty mutcast) cast *mut middle.types.StType
				} else if lhs.is_valid() && a.expr_kind(lhs) == .TypeValue {
					cg.sema.resolve_type(a.expr_layout_type(lhs))
				} else {
					expr_type(cg, lhs, null)
				};
				let mut buf [512]u8;
				let name_slice []u8 = middle.types.format(op_ty, &buf[0], 512);
				return string_slice(cg, name_slice);
			}
			.NameOfTag => {
				let lty *mut middle.types.StType = expr_type(cg, lhs, null);
				let lu *mut middle.types.StType = middle.types.underlying(lty);
				if lu.kind != middle.types.TypeKind.Enum {
					return string_slice(cg, "");
				}
				let val = expr(cg, lhs, lu);
				let tag_ll bind.llvm.core.Type = if lu.is_tagged_enum {
					back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, lu.base_type())
				} else {
					back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, lu)
				};
				let tag_val bind.llvm.core.Value = if lu.is_tagged_enum {
					let scr_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						lu
					);
					let scr_tmp bind.llvm.core.Value = alloca_in_entry(cg, scr_ll, c"nttmp");
					let _ = bind.llvm.ir.store(&cg.lc.builder, val, scr_tmp);
					tagged_enum_tag(cg, lu, scr_ll, scr_tmp, val, false, tag_ll)
				} else {
					val
				};
				let mut res bind.llvm.core.Value = string_slice(cg, "");
				for let mut i usize = 0; i < lu.field_names.len && i < lu.enum_values.len; i += 1 {
					let v_const bind.llvm.core.Value = bind.llvm.core.constant.integer(
						tag_ll,
						lu.enum_values.data[i],
						false
					);
					let eq_val bind.llvm.core.Value = bind.llvm.ir.compare.integer(
						&cg.lc.builder,
						bind.llvm.IntPredicate.Equal,
						tag_val,
						v_const,
						c"teq"
					);
					let s_val = string_slice(cg, lu.field_names.data[i]);
					res = bind.llvm.ir.select(&cg.lc.builder, eq_val, s_val, res, c"ts");
				}
				return res;
			}
			.LenOf => {
				let usize_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					cg.sema.tx.usize_t
				);
				if lhs.is_valid() && a.expr_kind(lhs) == front.aosoa.ExprKind.VariadicSplice {
					return bind.llvm.core.constant.integer(
						usize_ll,
						macro_pack_len(cg) cast u64,
						false
					);
				}
				let lsty ?*opaque = if lhs.is_valid() { a.expr_sema_ty(lhs) } else { null };
				let op_ty *mut middle.types.StType = if lsty != null {
					(lsty mutcast) cast *mut middle.types.StType
				} else if lhs.is_valid() && a.expr_kind(lhs) == .TypeValue {
					cg.sema.resolve_type(a.expr_layout_type(lhs))
				} else {
					expr_type(cg, lhs, null)
				};
				let op_u *mut middle.types.StType = middle.types.underlying(op_ty);
				let len_val u64 = if op_u.kind == middle.types.TypeKind.Array {
					op_u.array_len cast u64
				} else {
					0
				};
				return bind.llvm.core.constant.integer(usize_ll, len_val, false);
			}
			.ModDecl => {
				let ssym ?*opaque = a.expr_sema_sym(e);
				if ssym != null {
					let sym = (ssym mutcast) cast *middle.symbol.Symbol;
					if sym.kind == middle.symbol.SymKind.Fn {
						let fn_slot ?*mut FnSlot = find.function(cg, sym.mangled);
						if fn_slot != null {
							return fn_slot.fn_val;
						}
					} else if sym.kind == middle.symbol.SymKind.Const && sym.has_const_value {
						if sym.const_value_is_str {
							return string_slice(cg, sym.comptime_str_val);
						}
						let cty ?*mut middle.types.StType = sym.ty;
						if cty != null {
							let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
								&cg.lc.ctx,
								&cg.lc.td,
								cty
							);
							if sym.const_value_is_float {
								return bind.llvm.core.constant.real(ll_ty, sym.const_flt_val);
							}
							let is_signed bool = middle.types.underlying(cty).kind
								== middle.types.TypeKind.SInt;
							return bind.llvm.core.constant.integer(
								ll_ty,
								sym.const_int_val,
								is_signed
							);
						}
					} else if sym.kind == middle.symbol.SymKind.Var
						|| sym.kind == middle.symbol.SymKind.Const {
						let glob_slot ?*mut GlobalSlot = find.global(cg, sym.mangled);
						if glob_slot != null {
							let ld = bind.llvm.ir.load(
								&cg.lc.builder,
								glob_slot.ll_ty,
								glob_slot.ptr,
								c"gld"
							);
							apply_load_attrs(cg, glob_slot.st_ty, ld);
							return ld;
						}
					}
				}
				return empty_ll.val();
			}
			_ => {
				let ty *mut middle.types.StType = if expected != null {
					expected
				} else {
					cg.sema.tx.unit_t
				};
				return bind.llvm.core.constant.null_value(
					back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, ty)
				);
			}
		}
		empty_ll.val()
	}
}

fn enum_niche_ptr(
	cg *mut CodegenState,
	ty *middle.types.StType,
	ni middle.types.EnumNicheInfo,
	slot bind.llvm.core.Value
) bind.llvm.core.Value {
	let payload bind.llvm.core.Type = back.codegen.types.tagged_enum_payload_struct(
		&cg.lc.ctx,
		&cg.lc.td,
		&ty.enum_variants.data[ni.payload_variant]
	);
	let field bind.llvm.core.Value = bind.llvm.ir.struct_gep(
		&cg.lc.builder,
		payload,
		slot,
		ni.payload_field_idx cast u32,
		c"nfld"
	);
	if ni.niche.byte_offset == 0 {
		return field;
	}
	let byte_ty = bind.llvm.core.type.int8(&cg.lc.ctx);
	let offset bind.llvm.core.Value = bind.llvm.core.constant.integer(
		bind.llvm.core.type.int64(&cg.lc.ctx),
		ni.niche.byte_offset cast u64,
		false
	);
	let mut indices [1]*opaque = [offset.handle];
	bind.llvm.ir.gep(&cg.lc.builder, byte_ty, field, &indices[0], 1, c"noff")
}

fn llvm_atomic_ordering(ord front.aosoa.AtomicOrdering) bind.llvm.AtomicOrdering {
	match ord {
		.Relaxed => bind.llvm.AtomicOrdering.Monotonic,
		.Acquire => bind.llvm.AtomicOrdering.Acquire,
		.Release => bind.llvm.AtomicOrdering.Release,
		.AcqRel => bind.llvm.AtomicOrdering.AcquireRelease,
		.SeqCst => bind.llvm.AtomicOrdering.SequentiallyConsistent,
		_ => bind.llvm.AtomicOrdering.SequentiallyConsistent
	}
}
