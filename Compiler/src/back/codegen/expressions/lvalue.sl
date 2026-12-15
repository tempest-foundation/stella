mod back.codegen.expressions;
import "back/codegen/types.sl";
import "back/llvm_ctx.sl";
import "front/aosoa.sl";
import "front/token.sl";
import "llvm/core.sl";
import "llvm/ir.sl";
import "llvm/llvm.sl";
import "llvm/target.sl";
import "middle/sema/validation.sl";
import "middle/symbol.sl";
import "middle/types.sl";
import "std/mem.sl";
import "std/str.sl";

/// L-value emission and volatility helpers.
pub mod lvalue {
	/// Returns true if `e` designates a volatile memory access.
	pub fn is_volatile(cg *mut CodegenState, e front.aosoa.ExprId) bool {
		if e.is_null() {
			return false;
		}
		let a *front.aosoa.AoSoAContext = cg.sema.aosoa;
		let lhs = a.expr_lhs(e);
		match a.expr_kind(e) {
			.Deref => {
				let ptr_ty *mut middle.types.StType = expr_type(cg, lhs, null);
				let u *mut middle.types.StType = middle.types.underlying(ptr_ty);
				return u.is_volatile;
			}
			.Member | .TupleIndex => {
				if a.expr_kind(e) == front.aosoa.ExprKind.Member {
					let ssym ?*opaque = a.expr_sema_sym(e);
					if ssym != null {
						let sym = ssym cast *middle.symbol.Symbol;
						if sym.kind == middle.symbol.SymKind.Var
							|| sym.kind == middle.symbol.SymKind.Const {
							return false;
						}
					}
				}
				let lhs_ty *mut middle.types.StType = expr_type(cg, lhs, null);
				let lu *mut middle.types.StType = middle.types.underlying(lhs_ty);
				if lu.kind == middle.types.TypeKind.Pointer {
					return lu.is_volatile;
				}
				return is_volatile(cg, lhs);
			}
			.Index => {
				let base_ty *mut middle.types.StType = expr_type(cg, lhs, null);
				let u *mut middle.types.StType = middle.types.underlying(base_ty);
				if u.kind == middle.types.TypeKind.Pointer || u.kind
					== middle.types.TypeKind.Slice {
					return u.is_volatile;
				}
				if u.kind == middle.types.TypeKind.Array {
					return is_volatile(cg, lhs);
				}
				return false;
			}
			_ => return false
		}
	}

	/// Executes `emit_lvalue`.
	pub fn emit(
		cg *mut CodegenState,
		e front.aosoa.ExprId,
		out_ty ?*mut *mut middle.types.StType
	) bind.llvm.core.Value {
		if e.is_null() {
			return empty_ll.val();
		}
		let a *front.aosoa.AoSoAContext = cg.sema.aosoa;
		let lhs = a.expr_lhs(e);
		let rhs = a.expr_rhs(e);
		match a.expr_kind(e) {
			.Ident => {
				let p = a.expr_path(e);
				if p.len == 1 {
					let loc_slot ?*mut LocalSlot =
						find.local(cg, a.str(.{ raw = a.span_get(p, 0) }));
					if loc_slot != null {
						if out_ty != null {
							*out_ty = loc_slot.st_ty;
						}
						return loc_slot.ptr;
					}
				}
				let ssym ?*opaque = a.expr_sema_sym(e);
				if ssym != null {
					let sym = ssym cast *middle.symbol.Symbol;
					if sym.kind == middle.symbol.SymKind.Var || sym.kind
						== middle.symbol.SymKind.Const {
						let glob_slot ?*mut GlobalSlot = find.global(cg, sym.mangled);
						if glob_slot != null {
							if out_ty != null {
								*out_ty = glob_slot.st_ty;
							}
							return glob_slot.ptr;
						}
					}
				}
				if p.len == 1 {
					let glob_slot ?*mut GlobalSlot = find.global(
						cg,
						a.str(.{ raw = a.span_get(p, 0) })
					);
					if glob_slot != null {
						if out_ty != null {
							*out_ty = glob_slot.st_ty;
						}
						return glob_slot.ptr;
					}
				}
				return empty_ll.val();
			}
			.Deref => {
				let ptr_ty *mut middle.types.StType = expr_type(cg, lhs, null);
				let ptr_val = emit.expr(cg, lhs, ptr_ty);
				let u *mut middle.types.StType = middle.types.underlying(ptr_ty);
				if out_ty != null {
					*out_ty = u.base_type();
				}
				return ptr_val;
			}
			.TupleIndex => {
				let mut base_st *mut middle.types.StType = cg.sema.tx.unit_t;
				let mut base_ptr = empty_ll.val();
				let lhs_ty *mut middle.types.StType = expr_type(cg, lhs, null);
				let lu *mut middle.types.StType = middle.types.underlying(lhs_ty);
				if lu.kind == middle.types.TypeKind.Pointer {
					base_ptr = emit.expr(cg, lhs, lhs_ty);
					base_st = middle.types.underlying(lu.base_type());
				} else {
					base_ptr = emit(cg, lhs, &base_st);
					base_st = middle.types.underlying(base_st);
				}
				let log_idx = a.expr_int_val(e) cast usize;
				if base_st.kind == middle.types.TypeKind.Tuple && log_idx < base_st.fields.len {
					let phys_idx = base_st.tuple_log_to_phys.data[log_idx];
					if out_ty != null {
						*out_ty = base_st.fields.data[log_idx];
					}
					let ll_st bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						base_st
					);
					return bind.llvm.ir.struct_gep(
						&cg.lc.builder,
						ll_st,
						base_ptr,
						phys_idx,
						c"tfld"
					);
				}
				return empty_ll.val();
			}
			.Member => {
				let ssym ?*opaque = a.expr_sema_sym(e);
				if ssym != null {
					let sym = ssym cast *middle.symbol.Symbol;
					if sym.kind == middle.symbol.SymKind.Var
						|| sym.kind == middle.symbol.SymKind.Const {
						let glob_slot ?*mut GlobalSlot = find.global(cg, sym.mangled);
						if glob_slot != null {
							if out_ty != null {
								*out_ty = glob_slot.st_ty;
							}
							return glob_slot.ptr;
						}
					}
				}
				let mut base_st *mut middle.types.StType = cg.sema.tx.unit_t;
				let mut base_ptr = empty_ll.val();
				let lhs_ty *mut middle.types.StType = expr_type(cg, lhs, null);
				let lu *mut middle.types.StType = middle.types.underlying(lhs_ty);
				if lu.kind == middle.types.TypeKind.Pointer {
					base_ptr = emit.expr(cg, lhs, lhs_ty);
					base_st = middle.types.underlying(lu.base_type());
				} else {
					base_ptr = emit(cg, lhs, &base_st);
					base_st = middle.types.underlying(base_st);
				}
				let mem_name []u8 = a.expr_member(e);
				if base_st.kind == middle.types.TypeKind.Union {
					let fidx = middle.types.field_index(base_st, mem_name);
					if fidx >= 0 {
						if out_ty != null {
							*out_ty = base_st.fields.data[fidx cast usize];
						}
						return base_ptr;
					}
				}
				if base_st.kind == middle.types.TypeKind.Struct {
					let fidx = middle.types.field_index(base_st, mem_name);
					if fidx >= 0 {
						if out_ty != null {
							*out_ty = base_st.fields.data[fidx cast usize];
						}
						let ll_st bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							base_st
						);
						let phys = back.codegen.types.struct_phys_index(
							&cg.lc.ctx,
							&cg.lc.td,
							base_st,
							fidx cast usize
						);
						return bind.llvm.ir.struct_gep(
							&cg.lc.builder,
							ll_st,
							base_ptr,
							phys,
							c"fld"
						);
					}
				}
				return empty_ll.val();
			}
			.Index => {
				let base_ty *mut middle.types.StType = expr_type(cg, lhs, null);
				let idx_val = emit.expr(cg, rhs, cg.sema.tx.usize_t);
				let u *mut middle.types.StType = middle.types.underlying(base_ty);
				let is_safe = a.expr_flag(e, front.aosoa.expr_flag.PROVEN_SAFE);
				if u.kind == middle.types.TypeKind.Pointer {
					let base_ptr = emit.expr(cg, lhs, base_ty);
					let elem_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						u.base_type()
					);
					if out_ty != null {
						*out_ty = u.base_type();
					}
					let mut idxs [1]*opaque;
					idxs[0] = idx_val.handle;
					return bind.llvm.ir.gep(&cg.lc.builder, elem_ll, base_ptr, &idxs[0], 1, c"idx");
				}
				if u.kind == middle.types.TypeKind.Array {
					let mut arr_ty *mut middle.types.StType = cg.sema.tx.unit_t;
					let arr_ptr = emit(cg, lhs, &arr_ty);
					let arr_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						u
					);
					if out_ty != null {
						*out_ty = u.base_type();
					}
					let i64_ty = bind.llvm.core.type.int64(&cg.lc.ctx);
					if cg.rt_bounds_check && !is_safe {
						let usize_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							cg.sema.tx.usize_t
						);
						let len_v bind.llvm.core.Value = bind.llvm.core.constant.integer(
							usize_ll,
							u.array_len cast u64,
							false
						);
						checked.bounds(cg, idx_val, len_v);
					}
					let mut idxs [2]*opaque;
					idxs[0] = bind.llvm.core.constant.integer(i64_ty, 0, false).handle;
					idxs[1] = idx_val.handle;
					return bind.llvm.ir.gep(&cg.lc.builder, arr_ll, arr_ptr, &idxs[0], 2, c"aidx");
				}
				if u.kind == middle.types.TypeKind.Slice {
					let slice_val = emit.expr(cg, lhs, base_ty);
					let slice_ptr bind.llvm.core.Value = bind.llvm.ir.extract_value(
						&cg.lc.builder,
						slice_val,
						0,
						c"sptr"
					);
					if cg.rt_bounds_check && !is_safe {
						let slice_len bind.llvm.core.Value = bind.llvm.ir.extract_value(
							&cg.lc.builder,
							slice_val,
							1,
							c"slen"
						);
						checked.bounds(cg, idx_val, slice_len);
					}
					let elem_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						u.base_type()
					);
					if out_ty != null {
						*out_ty = u.base_type();
					}
					let mut idxs [1]*opaque;
					idxs[0] = idx_val.handle;
					return bind.llvm.ir.gep(
						&cg.lc.builder,
						elem_ll,
						slice_ptr,
						&idxs[0],
						1,
						c"sidx"
					);
				}
				return empty_ll.val();
			}
			_ => return empty_ll.val()
		}
		empty_ll.val()
	}
}

/// Represents the `LocalSlot` data structure.

/// Applies the alignment and volatility guarantees of a source memory access.
pub fn apply_access_attrs(
	cg *mut CodegenState,
	e front.aosoa.ExprId,
	inst bind.llvm.core.Value
) {
	if may_be_unaligned(cg, e) {
		bind.llvm.core.set.alignment(&inst, 1);
	}
	if lvalue.is_volatile(cg, e) {
		set_volatile(inst, true);
	}
}

// A pointer or slice may carry the address of a packed field.
fn may_be_unaligned(cg *mut CodegenState, e front.aosoa.ExprId) bool {
	let a = cg.sema.aosoa;
	let lhs = a.expr_lhs(e);
	match a.expr_kind(e) {
		.Deref => return true,
		.Member | .Index => {
			let base = middle.types.underlying(expr_type(cg, lhs, null));
			if base.kind == .Pointer || base.kind == .Slice || base.is_packed {
				return true;
			}
			if base.kind == .Struct || base.kind == .Union || base.kind == .Array {
				return may_be_unaligned(cg, lhs);
			}
		}
		_ => {}
	}
	false
}
