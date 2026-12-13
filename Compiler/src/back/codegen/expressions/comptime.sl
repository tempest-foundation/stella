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
			for let mut i usize = 0; i < u.fields.len; i += 1 {
				let fv bind.llvm.core.Value = ct_to_llvm_const(
					cg,
					&val.fields.data[i],
					u.fields.data[i]
				);
				if is_empty_ll.val(fv) {
					fvals.free_array();
					return empty_ll.val();
				}
				let _ = fvals.push(&cg.sema.aosoa.arena, fv.handle);
			}
			let res bind.llvm.core.Value = bind.llvm.core.constant.composite.record(
				&cg.lc.ctx,
				fvals.data cast **opaque,
				u.fields.len cast u32,
				false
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
