mod back.codegen.expressions;
import "back/codegen/types.sl";
import "front/aosoa.sl";
import "llvm/core.sl";
import "middle/sema/validation.sl";
import "middle/symbol.sl";
import "middle/types.sl";

/// Converts a `CtVal` into an LLVM constant `Value`.
pub fn ct_to_llvm_const(
	cg *mut CodegenState,
	val ?*middle.sema.validation.CtVal,
	st_ty *mut middle.types.StType
) bind.llvm.core.Value {
	if val == null || val.kind == middle.sema.validation.CtKind.Invalid {
		return empty_ll.val();
	}
	let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
		&cg.lc.ctx,
		&cg.lc.td,
		st_ty
	);
	let u *mut middle.types.StType = middle.types.underlying(st_ty);
	match val.kind {
		.Int => {
			let is_signed = u.kind == middle.types.TypeKind.SInt;
			return bind.llvm.core.constant.integer(ll_ty, val.int_val, is_signed);
		}
		.Float => return bind.llvm.core.constant.real(ll_ty, val.flt_val),
		.Bool => {
			return bind.llvm.core.constant.integer(
				ll_ty,
				if val.bool_val { (1 cast u64) } else { (0 cast u64) },
				false
			);
		}
		.Str => return emit.string_slice(cg, val.str_val),
		.Null => return bind.llvm.core.constant.null_value(ll_ty),
		.GlobalAddr => {
			let sym = val.sym;
			if sym != null {
				if sym.kind == .Fn {
					let fs = find.function(cg, sym.mangled);
					if fs != null {
						return fs.fn_val;
					}
					return empty_ll.val();
				}
				let gs = find.global(cg, sym.mangled);
				if gs != null {
					return gs.ptr;
				}
			}
			return empty_ll.val();
		}
		.Struct => {
			if u.kind != middle.types.TypeKind.Struct
				|| val.fields.len != u.fields.len {
				return empty_ll.val();
			}
			if u.fields.len == 0 {
				return bind.llvm.core.constant.null_value(ll_ty);
			}
			let mut fvals front.aosoa.ValList<*opaque> =
				front.aosoa.ValList<*opaque>.empty();
			let mut off u64 = 0;
			let mut max_ll_al u64 = 1;
			let mut struct_al u64 = if u.explicit_align > 1 { u.explicit_align } else { 1 };
			for let mut i usize = 0; i < u.fields.len; i += 1 {
				let f_st = u.fields.data[i];
				let f_ll = back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, f_st);
				let f_ll_al u64 = if u.is_packed {
					1
				} else {
					bind.llvm.target.data.abi.alignment(&cg.lc.td, f_ll) cast u64
				};
				let f_req_al u64 = if u.is_packed {
					1
				} else {
					back.codegen.types.effective_align(&cg.lc.ctx, &cg.lc.td, f_st) cast u64
				};
				if f_ll_al > max_ll_al {
					max_ll_al = f_ll_al;
				}
				if f_req_al > struct_al {
					struct_al = f_req_al;
				}
				let lrem = if f_ll_al > 1 { off % f_ll_al } else { 0 };
				let llvm_off = if lrem == 0 { off } else { off + (f_ll_al - lrem) };
				let trem = if f_req_al > 1 { off % f_req_al } else { 0 };
				let target_off = if trem == 0 { off } else { off + (f_req_al - trem) };
				if target_off > llvm_off {
					let pad_ty = bind.llvm.core.type.array(
						bind.llvm.core.type.int8(&cg.lc.ctx),
						target_off - off
					);
					let pad_val = bind.llvm.core.constant.null_value(pad_ty);
					let _ = fvals.push(&cg.sema.aosoa.arena, pad_val.handle);
					off = target_off;
				} else {
					off = llvm_off;
				}
				let fv bind.llvm.core.Value = ct_to_llvm_const(
					cg,
					&val.fields.data[i],
					f_st
				);
				if is_empty_ll.val(fv) {
					fvals.free_array();
					return empty_ll.val();
				}
				let _ = fvals.push(&cg.sema.aosoa.arena, fv.handle);
				off += bind.llvm.target.data.abi.size(&cg.lc.td, f_ll);
			}
			let erem = if max_ll_al > 1 { off % max_ll_al } else { 0 };
			let llvm_end = if erem == 0 { off } else { off + (max_ll_al - erem) };
			let srem = if struct_al > 1 { off % struct_al } else { 0 };
			let target_end = if srem == 0 { off } else { off + (struct_al - srem) };
			if target_end > llvm_end {
				let pad_ty = bind.llvm.core.type.array(
					bind.llvm.core.type.int8(&cg.lc.ctx),
					target_end - off
				);
				let pad_val = bind.llvm.core.constant.null_value(pad_ty);
				let _ = fvals.push(&cg.sema.aosoa.arena, pad_val.handle);
			}
			let res bind.llvm.core.Value = bind.llvm.core.constant.composite.record(
				&cg.lc.ctx,
				fvals.data cast **opaque,
				fvals.len cast u32,
				u.is_packed
			);
			fvals.free_array();
			return res;
		}
		.Array => {
			if u.kind != middle.types.TypeKind.Array {
				return empty_ll.val();
			}
			let elem_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
				&cg.lc.ctx,
				&cg.lc.td,
				u.base_type()
			);
			if val.fields.len == 0 {
				return bind.llvm.core.constant.null_value(ll_ty);
			}
			let mut evals front.aosoa.ValList<*opaque> =
				front.aosoa.ValList<*opaque>.empty();
			for let mut i usize = 0; i < val.fields.len; i += 1 {
				let ev bind.llvm.core.Value = ct_to_llvm_const(
					cg,
					&val.fields.data[i],
					u.base_type()
				);
				if is_empty_ll.val(ev) {
					evals.free_array();
					return empty_ll.val();
				}
				let _ = evals.push(&cg.sema.aosoa.arena, ev.handle);
			}
			let res bind.llvm.core.Value = bind.llvm.core.constant.composite.array(
				elem_ll,
				evals.data cast **opaque,
				val.fields.len cast u64
			);
			evals.free_array();
			return res;
		}
		_ => return empty_ll.val()
	}
}
