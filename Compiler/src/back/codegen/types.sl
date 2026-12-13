mod back.codegen.types;
import "front/aosoa.sl";
import "llvm/core.sl";
import "llvm/target.sl";
import "middle/types.sl";
import "std/mem.sl";
import "std/proc.sl";

mod type_elems {
	pub fn alloc(count usize, stack_buf *mut *opaque, stack_cap usize) [*]mut *opaque {
		if count <= stack_cap {
			return stack_buf cast [*]mut *opaque;
		}
		if count > std.mem.MAX_USIZE / @of.size(usize) {
			std.proc.abort();
			unreachable;
		}
		let mut pa = std.mem.page.Allocator.init();
		match pa.alloc(count * @of.size(usize), @of.align(usize)) {
			.Ok(raw) => return raw cast [*]mut *opaque,
			.Err(_) => {
				std.proc.abort();
				unreachable;
			}
		}
	}

	pub fn free(elems [*]mut *opaque, count usize, stack_buf *mut *opaque, stack_cap usize) {
		if count > stack_cap {
			let mut pa = std.mem.page.Allocator.init();
			pa.free(elems cast *u8, count * @of.size(usize), @of.align(usize));
		}
	}
}

/// Executes `va_list_llvm_type` (va list llvm type) for `va_arch` (0 = x86_64, 1 = aarch64, 2 =
/// riscv64).
pub fn va_list_llvm_type(ctx *mut bind.llvm.core.Context, va_arch u8) bind.llvm.core.Type {
	let existing ?*opaque = bind.llvm.core.type.by_name(ctx, c"va_list");
	if existing != null {
		return bind.llvm.core.wrap.ty(existing);
	}
	let st bind.llvm.core.Type = bind.llvm.core.type.st.create_named(ctx, c"va_list");
	let i32_ty = bind.llvm.core.type.int32(ctx);
	let ptr_ty = bind.llvm.core.type.pointer(ctx, 0);
	if va_arch == 1 {
		let mut elems [5]*opaque;
		elems[0] = ptr_ty.handle;
		elems[1] = ptr_ty.handle;
		elems[2] = ptr_ty.handle;
		elems[3] = i32_ty.handle;
		elems[4] = i32_ty.handle;
		bind.llvm.core.type.st.set_body(st, &elems[0], 5, false);
	} else if va_arch == 2 {
		let mut elems [1]*opaque;
		elems[0] = ptr_ty.handle;
		bind.llvm.core.type.st.set_body(st, &elems[0], 1, false);
	} else {
		let mut elems [4]*opaque;
		elems[0] = i32_ty.handle;
		elems[1] = i32_ty.handle;
		elems[2] = ptr_ty.handle;
		elems[3] = ptr_ty.handle;
		bind.llvm.core.type.st.set_body(st, &elems[0], 4, false);
	}
	st
}

/// Executes `tagged_enum_payload_struct` (tagged enum payload struct).
pub fn tagged_enum_payload_struct(
	ctx *mut bind.llvm.core.Context,
	td *bind.llvm.target.TargetData,
	vi *middle.types.EnumVariantInfo
) bind.llvm.core.Type {
	if vi.field_types.len == 0 {
		return bind.llvm.core.type.st.make(ctx, null, 0, false);
	}
	let count = vi.field_types.len;
	let mut stack_elems [64]*opaque;
	let elems [*]mut *opaque = type_elems.alloc(count, &stack_elems[0], 64);
	for let mut i usize = 0; i < count; i += 1 {
		elems[i] = to_llvm.type_of(ctx, td, vi.field_types.data[i]).handle;
	}
	let res bind.llvm.core.Type = bind.llvm.core.type.st.make(
		ctx,
		elems cast *mut *opaque,
		count cast u32,
		false
	);
	type_elems.free(elems, count, &stack_elems[0], 64);
	res
}

/// Rounds `val` up to a multiple of `align`.
fn align_up_u64(val u64, align u64) u64 {
	if align <= 1 {
		return val;
	}
	let rem = val % align;
	if rem == 0 { val } else { val + (align - rem) }
}

/// Computes the target ABI alignment of `st` in bytes, honoring `$mem.align`.
pub fn effective_align(
	ctx *mut bind.llvm.core.Context,
	td *bind.llvm.target.TargetData,
	st ?*mut middle.types.StType
) u32 {
	if st == null {
		return 1;
	}
	let u = middle.types.underlying(st);
	let mut al u32 = 1;
	match u.kind {
		.Struct => {
			if !u.is_packed {
				for let mut i usize = 0; i < u.fields.len; i += 1 {
					let fa = effective_align(ctx, td, u.fields.data[i]);
					if fa > al {
						al = fa;
					}
				}
			}
		}
		.Union => {
			for let mut i usize = 0; i < u.fields.len; i += 1 {
				let fa = effective_align(ctx, td, u.fields.data[i]);
				if fa > al {
					al = fa;
				}
			}
		}
		.Array => {
			al = effective_align(ctx, td, u.base_type());
		}
		.Tuple => {
			for let mut i usize = 0; i < u.fields.len; i += 1 {
				let fa = effective_align(ctx, td, u.fields.data[i]);
				if fa > al {
					al = fa;
				}
			}
		}
		.Enum => {
			let ll_ty = to_llvm.type_of(ctx, td, u);
			al = bind.llvm.target.data.abi.alignment(td, ll_ty);
			for let mut i usize = 0; i < u.enum_variants.len; i += 1 {
				let v = &u.enum_variants.data[i];
				for let mut fi usize = 0; fi < v.field_types.len; fi += 1 {
					let fa = effective_align(ctx, td, v.field_types.data[fi]);
					if fa > al {
						al = fa;
					}
				}
			}
		}
		_ => {
			if !middle.types.is_ty.unit(u) && u.kind != middle.types.TypeKind.Never {
				let ll_ty = to_llvm.type_of(ctx, td, u);
				al = bind.llvm.target.data.abi.alignment(td, ll_ty);
			}
		}
	}
	if (u.explicit_align cast u32) > al {
		al = u.explicit_align cast u32;
	}
	if al == 0 { 1 } else { al }
}

/// Maps a logical struct field index to its physical LLVM struct element index.
pub fn struct_phys_index(
	ctx *mut bind.llvm.core.Context,
	td *bind.llvm.target.TargetData,
	u *mut middle.types.StType,
	log_idx usize
) u32 {
	let _ = to_llvm.type_of(ctx, td, u);
	if !u.has_pad_fields {
		return log_idx cast u32;
	}
	let mut phys u32 = 0;
	let mut off u64 = 0;
	for let mut i usize = 0; i <= log_idx && i < u.fields.len; i += 1 {
		let f_st = u.fields.data[i];
		let f_ll = to_llvm.type_of(ctx, td, f_st);
		let f_ll_al u64 = if u.is_packed {
			1
		} else {
			bind.llvm.target.data.abi.alignment(td, f_ll) cast u64
		};
		let f_req_al u64 = if u.is_packed {
			1
		} else {
			effective_align(ctx, td, f_st) cast u64
		};
		let llvm_off = align_up_u64(off, f_ll_al);
		let target_off = align_up_u64(off, f_req_al);
		if target_off > llvm_off {
			phys += 1;
			off = target_off;
		} else {
			off = llvm_off;
		}
		if i == log_idx {
			return phys;
		}
		phys += 1;
		off += bind.llvm.target.data.abi.size(td, f_ll);
	}
	phys
}

/// LLVM type lowering helpers.
pub mod to_llvm {
	/// Executes `type_of` (to llvm type).
	pub fn type_of(
		ctx *mut bind.llvm.core.Context,
		td *bind.llvm.target.TargetData,
		st ?*mut middle.types.StType
	) bind.llvm.core.Type {
		if st == null {
			return bind.llvm.core.type.void_type(ctx);
		}
		let u *mut middle.types.StType = middle.types.underlying(st);
		let cached ?*opaque = u.ll_ty;
		if cached != null {
			return bind.llvm.core.wrap.ty(cached);
		}
		match u.kind {
			.Never => return bind.llvm.core.type.void_type(ctx),
			.Bool => return bind.llvm.core.type.int1(ctx),
			.IntLit => return bind.llvm.core.type.int64(ctx),
			.FloatLit => return bind.llvm.core.type.double(ctx),
			.UInt | .SInt => {
				let w u32 = if u.width > 0 { (u.width cast u32) } else { 64 };
				return bind.llvm.core.type.integer(ctx, w);
			}
			.Float => {
				if u.width == 16 {
					return bind.llvm.core.type.half(ctx);
				}
				if u.width == 32 {
					return bind.llvm.core.type.float(ctx);
				}
				if u.width == 128 {
					return bind.llvm.core.type.fp128(ctx);
				}
				return bind.llvm.core.type.double(ctx);
			}
			.Pointer => return bind.llvm.core.type.pointer(ctx, 0),
			.VaList => return va_list_llvm_type(ctx, 0),
			.Array => {
				let elem = type_of(ctx, td, u.base_type());
				return bind.llvm.core.type.array(elem, u.array_len cast u64);
			}
			.Slice => {
				let ptr_bits = bind.llvm.target.data.pointer_size(td) * 8;
				let mut elems [2]*opaque;
				elems[0] = bind.llvm.core.type.pointer(ctx, 0).handle;
				elems[1] = bind.llvm.core.type.integer(ctx, ptr_bits).handle;
				return bind.llvm.core.type.st.make(ctx, &elems[0], 2, false);
			}
			.Enum => {
				let tag_ll = type_of(ctx, td, u.base_type());
				if !u.is_tagged_enum {
					return tag_ll;
				}
				let ptr_bytes = bind.llvm.target.data.pointer_size(td) cast usize;
				let ni = middle.types.enum_layout.niche_info(u, ptr_bytes);
				if ni.is_niche_packed {
					let payload bind.llvm.core.Type = tagged_enum_payload_struct(
						ctx,
						td,
						&u.enum_variants.data[ni.payload_variant]
					);
					// Preserve the full object representation, including unused bits of an i1.
					let size = bind.llvm.target.data.abi.size(td, payload);
					let bytes bind.llvm.core.Type = bind.llvm.core.type.array(
						bind.llvm.core.type.int8(ctx),
						size
					);
					// The zero-length field contributes the payload alignment without any bytes.
					let alignment = bind.llvm.core.type.array(payload, 0);
					let mut elems [2]*opaque = [bytes.handle, alignment.handle];
					return bind.llvm.core.type.st.make(ctx, &elems[0], 2, false);
				}
				let mut max_bytes u64 = 0;
				let mut max_align u64 = if (u.explicit_align > 1) {
					(u.explicit_align cast u64)
				} else {
					1
				};
				for let mut i usize = 0; i < u.enum_variants.len; i += 1 {
					if u.enum_variants.data[i].field_types.len > 0 {
						let pay_st bind.llvm.core.Type = tagged_enum_payload_struct(
							ctx,
							td,
							&u.enum_variants.data[i]
						);
						let sz = bind.llvm.target.data.abi.size(td, pay_st);
						let al = bind.llvm.target.data.abi.alignment(td, pay_st) cast u64;
						if sz > max_bytes {
							max_bytes = sz;
						}
						if al > max_align {
							max_align = al;
						}
						for let mut fi usize = 0; fi
							< u.enum_variants.data[i].field_types.len; fi += 1 {
							let fu *mut middle.types.StType = middle.types.underlying(
								u.enum_variants.data[i].field_types.data[fi]
							);
							if (fu.explicit_align cast u64) > max_align {
								max_align = fu.explicit_align cast u64;
							}
						}
					}
				}
				let mut unit_ty = bind.llvm.core.type.int8(ctx);
				let mut unit_sz u64 = 1;
				if max_align >= 16 {
					unit_ty = bind.llvm.core.type.vector(
						bind.llvm.core.type.int8(ctx),
						max_align cast u32
					);
					unit_sz = max_align;
				} else if max_align >= 8 {
					unit_ty = bind.llvm.core.type.int64(ctx);
					unit_sz = 8;
				} else if max_align >= 4 {
					unit_ty = bind.llvm.core.type.int32(ctx);
					unit_sz = 4;
				} else if max_align >= 2 {
					unit_ty = bind.llvm.core.type.int16(ctx);
					unit_sz = 2;
				}
				let count = (max_bytes + unit_sz - 1) / unit_sz;
				let pay_arr = bind.llvm.core.type.array(unit_ty, count);
				let mut elems [2]*opaque;
				elems[0] = tag_ll.handle;
				elems[1] = pay_arr.handle;
				return bind.llvm.core.type.st.make(ctx, &elems[0], 2, false);
			}
			.Tuple => {
				if u.fields.len == 0 {
					let res = bind.llvm.core.type.st.make(ctx, null, 0, false);
					u.ll_ty = res.handle;
					return res;
				}
				let count = u.tuple_phys_to_log.len;
				let max_elems = count + 1;
				let mut stack_elems [65]*opaque;
				let elems [*]mut *opaque = type_elems.alloc(max_elems, &stack_elems[0], 65);
				let mut off u64 = 0;
				let mut max_ll_al u64 = 1;
				let mut tup_al u64 = 1;
				for let mut p usize = 0; p < count; p += 1 {
					let li = u.tuple_phys_to_log.data[p] cast usize;
					let f_st = u.fields.data[li];
					let f_ll = type_of(ctx, td, f_st);
					let f_ll_al = bind.llvm.target.data.abi.alignment(td, f_ll) cast u64;
					let f_req_al = effective_align(ctx, td, f_st) cast u64;
					if f_ll_al > max_ll_al {
						max_ll_al = f_ll_al;
					}
					if f_req_al > tup_al {
						tup_al = f_req_al;
					}
					off = align_up_u64(off, f_ll_al);
					elems[p] = f_ll.handle;
					off += bind.llvm.target.data.abi.size(td, f_ll);
				}
				let mut out_len = count;
				let llvm_end = align_up_u64(off, max_ll_al);
				let target_end = align_up_u64(off, tup_al);
				if target_end > llvm_end {
					let pad_ty = bind.llvm.core.type.array(
						bind.llvm.core.type.int8(ctx),
						target_end - off
					);
					elems[out_len] = pad_ty.handle;
					out_len += 1;
				}
				let res bind.llvm.core.Type = bind.llvm.core.type.st.make(
					ctx,
					elems cast *mut *opaque,
					out_len cast u32,
					false
				);
				type_elems.free(elems, max_elems, &stack_elems[0], 65);
				u.ll_ty = res.handle;
				return res;
			}
			.Struct => {
				if u.is_opaque || u.fields.len == 0 {
					return bind.llvm.core.type.st.make(ctx, null, 0, u.is_packed);
				}
				let count = u.fields.len;
				let max_elems = count * 2 + 1;
				let mut stack_elems [129]*opaque;
				let elems [*]mut *opaque = type_elems.alloc(max_elems, &stack_elems[0], 129);
				let mut out_len usize = 0;
				let mut off u64 = 0;
				let mut max_ll_al u64 = 1;
				let mut struct_al u64 = if u.explicit_align > 1 { u.explicit_align } else { 1 };
				let mut inserted_pre_pad = false;
				for let mut i usize = 0; i < count; i += 1 {
					let f_st = u.fields.data[i];
					let f_ll = type_of(ctx, td, f_st);
					let f_ll_al u64 = if u.is_packed {
						1
					} else {
						bind.llvm.target.data.abi.alignment(td, f_ll) cast u64
					};
					let f_req_al u64 = if u.is_packed {
						1
					} else {
						effective_align(ctx, td, f_st) cast u64
					};
					if f_ll_al > max_ll_al {
						max_ll_al = f_ll_al;
					}
					if f_req_al > struct_al {
						struct_al = f_req_al;
					}
					let llvm_off = align_up_u64(off, f_ll_al);
					let target_off = align_up_u64(off, f_req_al);
					if target_off > llvm_off {
						let pad_ty = bind.llvm.core.type.array(
							bind.llvm.core.type.int8(ctx),
							target_off - off
						);
						elems[out_len] = pad_ty.handle;
						out_len += 1;
						off = target_off;
						inserted_pre_pad = true;
					} else {
						off = llvm_off;
					}
					elems[out_len] = f_ll.handle;
					out_len += 1;
					off += bind.llvm.target.data.abi.size(td, f_ll);
				}
				let llvm_end = align_up_u64(off, max_ll_al);
				let target_end = align_up_u64(off, struct_al);
				if target_end > llvm_end {
					let pad_ty = bind.llvm.core.type.array(
						bind.llvm.core.type.int8(ctx),
						target_end - off
					);
					elems[out_len] = pad_ty.handle;
					out_len += 1;
				}
				u.has_pad_fields = inserted_pre_pad;
				let res bind.llvm.core.Type = bind.llvm.core.type.st.make(
					ctx,
					elems cast *mut *opaque,
					out_len cast u32,
					u.is_packed
				);
				type_elems.free(elems, max_elems, &stack_elems[0], 129);
				u.ll_ty = res.handle;
				return res;
			}
			.Union => {
				let ptr_bytes = bind.llvm.target.data.pointer_size(td) cast usize;
				let sz = middle.types.layout.size(u, ptr_bytes);
				let elem = bind.llvm.core.type.int8(ctx);
				return bind.llvm.core.type.array(
					elem,
					(if sz > 0 { sz } else { 1 cast usize }) cast u64
				);
			}
			.Function => return bind.llvm.core.type.pointer(ctx, 0),
			_ => return bind.llvm.core.type.pointer(ctx, 0)
		}
	}

	/// Executes `fn_type` (to llvm fn type).
	pub fn fn_type(
		ctx *mut bind.llvm.core.Context,
		td *bind.llvm.target.TargetData,
		st *mut middle.types.StType
	) bind.llvm.core.Type {
		let u *mut middle.types.StType = middle.types.underlying(st);
		if u.kind != middle.types.TypeKind.Function {
			return bind.llvm.core.type.function(bind.llvm.core.type.void_type(ctx), null, 0, false);
		}
		if u.fn_abi == middle.types.AbiKind.C {
			let ret_abi = classify_c_abi(ctx, td, u.return_type(), true);
			let has_sret = ret_abi.kind == CAbiKind.SRet;
			let llvm_ret bind.llvm.core.Type = if has_sret {
				bind.llvm.core.type.void_type(ctx)
			} else {
				ret_abi.coerced_ty
			};
			let total usize = u.fn_params.len + (if has_sret { 1 } else { 0 });
			if total == 0 {
				return bind.llvm.core.type.function(llvm_ret, null, 0, u.fn_variadic);
			}
			let mut stack_params [64]*opaque;
			let params [*]mut *opaque = type_elems.alloc(total, &stack_params[0], 64);
			let mut out_i usize = 0;
			if has_sret {
				params[out_i] = bind.llvm.core.type.pointer(ctx, 0).handle;
				out_i += 1;
			}
			for let mut i usize = 0; i < u.fn_params.len; i += 1 {
				let pa = classify_c_abi(ctx, td, u.fn_params.data[i], false);
				params[out_i] = pa.coerced_ty.handle;
				out_i += 1;
			}
			let res bind.llvm.core.Type = bind.llvm.core.type.function(
				llvm_ret,
				params cast *mut *opaque,
				total cast u32,
				u.fn_variadic
			);
			type_elems.free(params, total, &stack_params[0], 64);
			return res;
		}
		let ret_st *mut middle.types.StType = u.return_type();
		let ret = if middle.types.is_ty.unit(ret_st) {
			bind.llvm.core.type.void_type(ctx)
		} else {
			type_of(ctx, td, ret_st)
		};
		let count = u.fn_params.len;
		if count == 0 {
			return bind.llvm.core.type.function(ret, null, 0, u.fn_variadic);
		}
		let mut stack_params [64]*opaque;
		let params [*]mut *opaque = type_elems.alloc(count, &stack_params[0], 64);
		for let mut i usize = 0; i < count; i += 1 {
			params[i] = type_of(ctx, td, u.fn_params.data[i]).handle;
		}
		let res bind.llvm.core.Type = bind.llvm.core.type.function(
			ret,
			params cast *mut *opaque,
			count cast u32,
			u.fn_variadic
		);
		type_elems.free(params, count, &stack_params[0], 64);
		res
	}
}

/// Enumerates `CAbiKind` variants.
pub enum CAbiKind u8 {
	Direct,
	Coerce,
	ByVal,
	Indirect,
	SRet
}

/// Represents the `CAbiArg` data structure.
pub struct CAbiArg {
	/// Stores the `kind` field (kind).
	pub kind CAbiKind,
	/// Stores the `storage_ty` field (storage ty).
	pub storage_ty bind.llvm.core.Type,
	/// Stores the `coerced_ty` field (coerced ty).
	pub coerced_ty bind.llvm.core.Type
}

// The SysV ABI passes aggregates with unaligned fields in memory.
mod sysv {
	pub fn has_unaligned_field(
		ctx *mut bind.llvm.core.Context,
		td *bind.llvm.target.TargetData,
		st *mut middle.types.StType,
		off u64
	) bool {
		let u = middle.types.underlying(st);
		let ll_ty = to_llvm.type_of(ctx, td, u);
		let align = effective_align(ctx, td, u) cast u64;
		if off % align != 0 {
			return true;
		}
		match u.kind {
			.Struct | .Union => {
				for let mut i usize = 0; i < u.fields.len; i += 1 {
					let field_off = if u.kind == .Struct {
						let phys = struct_phys_index(ctx, td, u, i);
						bind.llvm.target.data.offset_of_element(td, ll_ty, phys)
					} else {
						0
					};
					if has_unaligned_field(ctx, td, u.fields.data[i], off + field_off) {
						return true;
					}
				}
			}
			.Array => {
				let elem_ty = to_llvm.type_of(ctx, td, u.base_type());
				let elem_size = bind.llvm.target.data.abi.size(td, elem_ty);
				for let mut i usize = 0; elem_size > 0 && i < u.array_len; i += 1 {
					let elem_off = off + (i cast u64) * elem_size;
					if has_unaligned_field(ctx, td, u.base_type(), elem_off) {
						return true;
					}
				}
			}
			_ => {}
		}
		false
	}

	pub fn check_float_only(
		ctx *mut bind.llvm.core.Context,
		td *bind.llvm.target.TargetData,
		st *mut middle.types.StType,
		off u64,
		lo u64,
		hi u64
	) (bool, bool) {
		let u = middle.types.underlying(st);
		let ll_ty = to_llvm.type_of(ctx, td, u);
		let mut has_int = false;
		let mut has_flt = false;
		match u.kind {
			.Tuple => {
				for let mut p usize = 0; p < u.tuple_phys_to_log.len; p += 1 {
					let li = u.tuple_phys_to_log.data[p] cast usize;
					let field_off = bind.llvm.target.data.offset_of_element(td, ll_ty, p cast u32);
					let (ci, cf) = check_float_only(
						ctx,
						td,
						u.fields.data[li],
						off + field_off,
						lo,
						hi
					);
					has_int = has_int || ci;
					has_flt = has_flt || cf;
				}
			}
			.Struct => {
				for let mut i usize = 0; i < u.fields.len; i += 1 {
					let phys = struct_phys_index(ctx, td, u, i);
					let field_off = bind.llvm.target.data.offset_of_element(td, ll_ty, phys);
					let (ci, cf) = check_float_only(
						ctx,
						td,
						u.fields.data[i],
						off + field_off,
						lo,
						hi
					);
					has_int = has_int || ci;
					has_flt = has_flt || cf;
				}
			}
			.Array => {
				let elem_ty = to_llvm.type_of(ctx, td, u.base_type());
				let elem_size = bind.llvm.target.data.abi.size(td, elem_ty);
				for let mut i usize = 0; elem_size > 0 && i < u.array_len; i += 1 {
					let elem_off = off + (i cast u64) * elem_size;
					let (ci, cf) = check_float_only(ctx, td, u.base_type(), elem_off, lo, hi);
					has_int = has_int || ci;
					has_flt = has_flt || cf;
				}
			}
			_ => {
				let sz = bind.llvm.target.data.abi.size(td, ll_ty);
				if off + sz > lo && off < hi {
					if u.kind == .Float {
						has_flt = true;
					} else {
						has_int = true;
					}
				}
			}
		}
		(has_int, has_flt)
	}
}

/// Executes `classify_c_abi` (classify c abi).
pub fn classify_c_abi(
	ctx *mut bind.llvm.core.Context,
	td *bind.llvm.target.TargetData,
	st *mut middle.types.StType,
	is_return bool
) CAbiArg {
	let u *mut middle.types.StType = middle.types.underlying(st);
	if middle.types.is_ty.unit(u) || u.kind == middle.types.TypeKind.Never {
		let vt = bind.llvm.core.type.void_type(ctx);
		return .{ kind = CAbiKind.Direct, storage_ty = vt, coerced_ty = vt };
	}
	let storage_ty = to_llvm.type_of(ctx, td, u);
	if u.kind == middle.types.TypeKind.VaList {
		let va_sz = bind.llvm.target.data.abi.size(td, storage_ty);
		if !is_return && va_sz > 16 {
			let ptr_ty = bind.llvm.core.type.pointer(ctx, 0);
			return .{
				kind = CAbiKind.Indirect,
				storage_ty = storage_ty,
				coerced_ty = ptr_ty
			};
		}
		return .{ kind = CAbiKind.Direct, storage_ty = storage_ty, coerced_ty = storage_ty };
	}
	if u.kind != middle.types.TypeKind.Struct && u.kind != middle.types.TypeKind.Union && u.kind
		!= middle.types.TypeKind.Array
		&& !(u.kind == middle.types.TypeKind.Enum && u.is_tagged_enum) {
		return .{ kind = CAbiKind.Direct, storage_ty = storage_ty, coerced_ty = storage_ty };
	}
	let sz = bind.llvm.target.data.abi.size(td, storage_ty);
	if sz == 0 {
		return .{ kind = CAbiKind.Direct, storage_ty = storage_ty, coerced_ty = storage_ty };
	}
	if sz > 16 || sysv.has_unaligned_field(ctx, td, u, 0) {
		let ptr_ty = bind.llvm.core.type.pointer(ctx, 0);
		return .{
			kind = if is_return { CAbiKind.SRet } else { CAbiKind.ByVal },
			storage_ty = storage_ty,
			coerced_ty = ptr_ty
		};
	}
	let (hi0, hf0) = sysv.check_float_only(ctx, td, u, 0, 0, 8);
	let sz0 u64 = if sz < 8 { sz } else { (8 cast u64) };
	let t0 bind.llvm.core.Type = if !hi0 && hf0 {
		if sz <= 4 { bind.llvm.core.type.float(ctx) } else { bind.llvm.core.type.double(ctx) }
	} else {
		c_abi.int_for_bytes(ctx, sz0)
	};
	if sz <= 8 {
		return .{ kind = CAbiKind.Coerce, storage_ty = storage_ty, coerced_ty = t0 };
	}
	let (hi1, hf1) = sysv.check_float_only(ctx, td, u, 0, 8, 16);
	let rem = sz - 8;
	let t1 bind.llvm.core.Type = if !hi1 && hf1 {
		if rem <= 4 { bind.llvm.core.type.float(ctx) } else { bind.llvm.core.type.double(ctx) }
	} else {
		c_abi.int_for_bytes(ctx, rem)
	};
	let mut pair [2]*opaque;
	pair[0] = t0.handle;
	pair[1] = t1.handle;
	let pair_ty = bind.llvm.core.type.st.make(ctx, &pair[0], 2, false);
	.{ kind = CAbiKind.Coerce, storage_ty = storage_ty, coerced_ty = pair_ty }
}

/// Returns the dereferenceable byte count for a single-item non-volatile pointer, or `0`.
pub fn ptr_deref_bytes(
	td *bind.llvm.target.TargetData,
	ty ?*mut middle.types.StType
) u64 {
	if ty == null {
		return 0;
	}
	let u = middle.types.underlying(ty);
	if u.kind != middle.types.TypeKind.Pointer || u.is_many || u.is_volatile {
		return 0;
	}
	let base = middle.types.underlying(u.base_type());
	if base.kind == middle.types.TypeKind.Opaque
		|| base.kind == middle.types.TypeKind.Function
		|| base.kind == middle.types.TypeKind.Never
		|| base.kind == middle.types.TypeKind.Poison {
		return 0;
	}
	let ptr_bytes = bind.llvm.target.data.pointer_size(td) cast usize;
	middle.types.layout.size(base, ptr_bytes) cast u64
}

/// C ABI integer helpers.
pub mod c_abi {
	pub fn int_for_bytes(ctx *mut bind.llvm.core.Context, nbytes u64) bind.llvm.core.Type {
		if nbytes <= 1 {
			return bind.llvm.core.type.int8(ctx);
		}
		if nbytes <= 2 {
			return bind.llvm.core.type.int16(ctx);
		}
		if nbytes <= 4 {
			return bind.llvm.core.type.int32(ctx);
		}
		bind.llvm.core.type.int64(ctx)
	}

	/// Returns the C ABI integer extension attribute name (`zeroext` or `signext`) for `ty`, if
	/// any.
	pub fn ext_attr(
		td *bind.llvm.target.TargetData,
		ty ?*mut middle.types.StType
	) ?[*]u8 {
		if ty == null {
			return null;
		}
		let mut u = middle.types.underlying(ty);
		if u.kind == middle.types.TypeKind.Enum && !u.is_tagged_enum {
			u = middle.types.underlying(u.base_type());
		}
		if u.kind == middle.types.TypeKind.Bool {
			return c"zeroext";
		}
		if u.kind == middle.types.TypeKind.UInt {
			let sz = middle.types.layout.size(u, bind.llvm.target.data.pointer_size(td) cast usize);
			if sz == 1 || sz == 2 {
				return c"zeroext";
			}
		}
		if u.kind == middle.types.TypeKind.SInt {
			let sz = middle.types.layout.size(u, bind.llvm.target.data.pointer_size(td) cast usize);
			if sz == 1 || sz == 2 {
				return c"signext";
			}
		}
		null
	}
}

/// Parameter attribute predicates.
pub mod param_ty {
	/// Returns true if `ty` lowers to a non-nullable LLVM pointer.
	pub fn is_nonnull_ptr(ty ?*mut middle.types.StType) bool {
		if ty == null {
			return false;
		}
		let u = middle.types.underlying(ty);
		if u.kind == middle.types.TypeKind.Pointer {
			return !u.is_nullable;
		}
		u.kind == middle.types.TypeKind.Function
	}

	/// Returns true if `ty` is a scalar or pointer type guaranteed to be defined (`noundef`).
	pub fn is_noundef(ty ?*mut middle.types.StType) bool {
		if ty == null {
			return false;
		}
		let u = middle.types.underlying(ty);
		match u.kind {
			.Bool | .UInt | .SInt | .Float | .Pointer | .Function => true,
			.Enum => !u.is_tagged_enum,
			_ => false
		}
	}
}
