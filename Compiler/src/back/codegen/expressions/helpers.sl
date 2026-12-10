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

/// Value conversion and ABI coercion helpers.
pub mod val_conv {
	/// Reinterprets a C ABI value through storage large enough for both LLVM types.
	pub fn reinterpret_c_abi(
		cg *mut CodegenState,
		value bind.llvm.core.Value,
		dest_ty bind.llvm.core.Type
	) bind.llvm.core.Value {
		let src_ty = bind.llvm.core.type_of(&value);
		let src_size = bind.llvm.target.data.abi.size(&cg.lc.td, src_ty);
		let dest_size = bind.llvm.target.data.abi.size(&cg.lc.td, dest_ty);
		let storage_ty = if dest_size > src_size { dest_ty } else { src_ty };
		let slot = alloca_in_entry(cg, storage_ty, c"abi.tmp");
		if dest_size > src_size {
			let zero = bind.llvm.core.constant.null_value(dest_ty);
			let _ = bind.llvm.ir.store(&cg.lc.builder, zero, slot);
		}
		let store = bind.llvm.ir.store(&cg.lc.builder, value, slot);
		bind.llvm.core.set.alignment(&store, 1);
		let load = bind.llvm.ir.load(&cg.lc.builder, dest_ty, slot, c"abi.value");
		bind.llvm.core.set.alignment(&load, 1);
		load
	}

	/// Loads a declared parameter in its source representation.
	pub fn function_param(
		cg *mut CodegenState,
		index u32,
		ty *mut middle.types.StType
	) bind.llvm.core.Value {
		if cg.current_fn_abi != .C {
			return bind.llvm.core.param(&cg.current_fn, index);
		}
		let ret_abi = back.codegen.types.classify_c_abi(
			&cg.lc.ctx,
			&cg.lc.td,
			cg.current_fn_ret,
			true
		);
		let offset u32 = if ret_abi.kind == .SRet { 1 } else { 0 };
		let param = bind.llvm.core.param(&cg.current_fn, index + offset);
		let abi = back.codegen.types.classify_c_abi(&cg.lc.ctx, &cg.lc.td, ty, false);
		match abi.kind {
			.ByVal | .Indirect => bind.llvm.ir.load(
				&cg.lc.builder,
				abi.storage_ty,
				param,
				c"abi.arg"
			),
			.Coerce => reinterpret_c_abi(cg, param, abi.storage_ty),
			_ => param
		}
	}

	/// Executes `coerce_value` (coerce value).
	pub fn coerce(
		cg *mut CodegenState,
		val bind.llvm.core.Value,
		src_ty *mut middle.types.StType,
		dst_ty *mut middle.types.StType
	) bind.llvm.core.Value {
		let du *mut middle.types.StType = middle.types.underlying(dst_ty);
		let su *mut middle.types.StType = middle.types.underlying(src_ty);
		if du.kind == middle.types.TypeKind.Slice && su.kind == middle.types.TypeKind.Pointer {
			let sb *mut middle.types.StType = middle.types.underlying(su.base_type());
			if sb.kind == middle.types.TypeKind.Array {
				let slice_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					du
				);
				let len_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					cg.sema.tx.usize_t
				);
				let len_val bind.llvm.core.Value = bind.llvm.core.constant.integer(
					len_ll,
					sb.array_len cast u64,
					false
				);
				let mut agg = bind.llvm.core.constant.undef(slice_ll);
				agg = bind.llvm.ir.insert.value(&cg.lc.builder, agg, val, 0, c"as0");
				agg = bind.llvm.ir.insert.value(&cg.lc.builder, agg, len_val, 1, c"as1");
				return agg;
			}
		}
		val
	}
}

/// Represents the `LocalSlot` data structure.

/// Marks an LLVM `sdiv`, `udiv`, `ashr`, or `lshr` instruction as `exact`.
pub fn mark_exact(inst bind.llvm.core.Value) {
	if !is_empty_ll.val(inst) {
		let mut v = inst;
		bind.llvm.core.set.exact(&v, true);
	}
}

/// Marks an LLVM `call` instruction as a tail call when `inst` is a `CallInst`.
pub fn tag_tail_call(inst bind.llvm.core.Value) {
	let mut v = inst;
	if !is_empty_ll.val(v) && bind.llvm.core.inspect.call_inst(&v) {
		bind.llvm.core.set.tail_call(&v, true);
	}
}

/// Emits `llvm.lifetime.start.p0(ptr)` or `llvm.lifetime.end.p0(ptr)` for a stack slot.
pub fn emit_lifetime(cg *mut CodegenState, is_end bool, ptr bind.llvm.core.Value) {
	if is_empty_ll.val(ptr) {
		return;
	}
	let void_t = bind.llvm.core.type.void_type(&cg.lc.ctx);
	let ptr_t = bind.llvm.core.type.pointer(&cg.lc.ctx, 0);
	let mut param_ts [1]*opaque = [ptr_t.handle];
	let fn_ty = bind.llvm.core.type.function(void_t, &param_ts[0], 1, false);
	let name [*]u8 = if is_end {
		c"llvm.lifetime.end.p0"
	} else {
		c"llvm.lifetime.start.p0"
	};
	let existing ?*opaque = bind.llvm.core.fn_iter.named(&cg.lc.mod_ref, name);
	let lt_fn = if existing != null {
		bind.llvm.core.wrap.value(existing)
	} else {
		bind.llvm.core.add.function(&cg.lc.mod_ref, name, fn_ty)
	};
	let mut args [1]*opaque = [ptr.handle];
	let _ = bind.llvm.ir.call(&cg.lc.builder, fn_ty, lt_fn, &args[0], 1, c"");
}

/// Sets the volatile flag on an LLVM load or store instruction.
pub fn set_volatile(inst bind.llvm.core.Value, is_volatile bool) {
	if !is_empty_ll.val(inst) {
		let mut v = inst;
		bind.llvm.core.set.volatile_flag(&v, is_volatile);
	}
}

/// Attaches `!noundef !{}` and `!nonnull !{}` metadata to a `load` instruction when applicable.
pub fn apply_load_attrs(
	cg *mut CodegenState,
	ty ?*mut middle.types.StType,
	ld bind.llvm.core.Value
) {
	let is_nd = back.codegen.types.param_ty.is_noundef(ty);
	let is_nn = back.codegen.types.param_ty.is_nonnull_ptr(ty);
	if is_empty_ll.val(ld) {
		return;
	}
	let mut ldv = ld;
	if is_nd || is_nn {
		let empty_md = bind.llvm.core.md.node(&cg.lc.ctx, null, 0);
		let md_val = bind.llvm.core.md.val.to(&cg.lc.ctx, empty_md);
		if is_nd {
			let k_nd = bind.llvm.core.md.kind_id(&cg.lc.ctx, c"noundef", 7);
			if k_nd != 0 {
				bind.llvm.core.set.metadata(&ldv, k_nd, md_val);
			}
		}
		if is_nn {
			let k_nn = bind.llvm.core.md.kind_id(&cg.lc.ctx, c"nonnull", 7);
			if k_nn != 0 {
				bind.llvm.core.set.metadata(&ldv, k_nn, md_val);
			}
		}
	}
	if ty != null {
		let u *mut middle.types.StType = middle.types.underlying(ty);
		if u.kind == middle.types.TypeKind.Enum && !u.is_tagged_enum
			&& u.width > 1 && u.width <= 64 && u.enum_values.len > 0 {
			let mut min_v u64 = ~(0 cast u64);
			let mut max_v u64 = 0;
			let mut all_nonneg = true;
			for let mut i usize = 0; i < u.enum_values.len; i += 1 {
				let ev = u.enum_values.data[i];
				if ev < 0 {
					all_nonneg = false;
					break;
				}
				let uv = ev cast u64;
				if uv < min_v {
					min_v = uv;
				}
				if uv > max_v {
					max_v = uv;
				}
			}
			let width_max u64 = if u.width == 64 {
				~(0 cast u64)
			} else {
				((1 cast u64) << (u.width cast u64)) - 1
			};
			if all_nonneg && max_v < width_max {
				let k_rng = bind.llvm.core.md.kind_id(&cg.lc.ctx, c"range", 5);
				if k_rng != 0 {
					let int_ll = back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, u);
					let lo_c = bind.llvm.core.constant.integer(int_ll, min_v, false);
					let hi_c = bind.llvm.core.constant.integer(int_ll, max_v + 1, false);
					let mut rmds [2]*opaque = [
						bind.llvm.core.md.val.from(lo_c).handle,
						bind.llvm.core.md.val.from(hi_c).handle
					];
					let rmd = bind.llvm.core.md.node(&cg.lc.ctx, &rmds[0], 2);
					let rmd_val = bind.llvm.core.md.val.to(&cg.lc.ctx, rmd);
					bind.llvm.core.set.metadata(&ldv, k_rng, rmd_val);
				}
			}
		}
	}
}

/// Expression codegen utility helpers.
pub mod emit_util {
	/// Executes `cast_val`.
	pub fn cast_val(
		cg *mut CodegenState,
		val bind.llvm.core.Value,
		src_ty *mut middle.types.StType,
		dst_ty *mut middle.types.StType,
		is_bitcast bool
	) bind.llvm.core.Value {
		nonneg_cast(cg, val, src_ty, dst_ty, is_bitcast, false)
	}

	/// Executes `nonneg_cast`, using `zext`/`uitofp` when `src_nonneg` is proven.
	pub fn nonneg_cast(
		cg *mut CodegenState,
		val bind.llvm.core.Value,
		src_ty *mut middle.types.StType,
		dst_ty *mut middle.types.StType,
		is_bitcast bool,
		src_nonneg bool
	) bind.llvm.core.Value {
		let su *mut middle.types.StType = middle.types.underlying(src_ty);
		let du *mut middle.types.StType = middle.types.underlying(dst_ty);
		let dst_ll = back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, du);
		if middle.types.eq(su, du) {
			return val;
		}
		if is_bitcast {
			return bind.llvm.ir.bit.bcast(&cg.lc.builder, val, dst_ll, c"bcast");
		}
		let s_int bool =
			su.kind == middle.types.TypeKind.UInt || su.kind == middle.types.TypeKind.SInt
			|| su.kind == middle.types.TypeKind.Bool || su.kind == middle.types.TypeKind.Enum
			|| su.kind == middle.types.TypeKind.IntLit;
		let d_int bool =
			du.kind == middle.types.TypeKind.UInt || du.kind == middle.types.TypeKind.SInt
			|| du.kind == middle.types.TypeKind.Bool || du.kind == middle.types.TypeKind.Enum;
		let s_signed = su.kind == middle.types.TypeKind.SInt;
		let d_signed = du.kind == middle.types.TypeKind.SInt;
		let s_flt bool =
			su.kind == middle.types.TypeKind.Float || su.kind == middle.types.TypeKind.FloatLit;
		let d_flt = du.kind == middle.types.TypeKind.Float;

		if s_int && d_int {
			let sw i32 = if su.kind == .Bool {
				1
			} else if su.kind == .IntLit {
				64
			} else {
				su.width
			};
			let dw i32 = if du.kind == middle.types.TypeKind.Bool { 1 } else { du.width };
			if dw < sw {
				return bind.llvm.ir.trunc(&cg.lc.builder, val, dst_ll, c"trunc");
			}
			if dw > sw {
				if s_signed && !src_nonneg {
					return bind.llvm.ir.sext(&cg.lc.builder, val, dst_ll, c"sext");
				}
				return bind.llvm.ir.zext(&cg.lc.builder, val, dst_ll, c"zext");
			}
			return val;
		}
		if s_flt && d_flt {
			let sw i32 = if su.kind == middle.types.TypeKind.FloatLit { 64 } else { su.width };
			if du.width < sw {
				return bind.llvm.ir.fptrunc(&cg.lc.builder, val, dst_ll, c"fptrunc");
			}
			if du.width > sw {
				return bind.llvm.ir.fpext(&cg.lc.builder, val, dst_ll, c"fpext");
			}
			return val;
		}
		if s_int && d_flt {
			if s_signed && !src_nonneg {
				return bind.llvm.ir.sitofp(&cg.lc.builder, val, dst_ll, c"sitofp");
			}
			return bind.llvm.ir.uitofp(&cg.lc.builder, val, dst_ll, c"uitofp");
		}
		if s_flt && d_int {
			if d_signed {
				return bind.llvm.ir.fptosi(&cg.lc.builder, val, dst_ll, c"fptosi");
			}
			return bind.llvm.ir.fptoui(&cg.lc.builder, val, dst_ll, c"fptoui");
		}
		if (su.kind == middle.types.TypeKind.Pointer || su.kind == middle.types.TypeKind.Function)
			&& d_int {
			return bind.llvm.ir.ptrtoint(&cg.lc.builder, val, dst_ll, c"ptoi");
		}
		if s_int
			&& (du.kind == middle.types.TypeKind.Pointer
				|| du.kind == middle.types.TypeKind.Function) {
			return bind.llvm.ir.inttoptr(&cg.lc.builder, val, dst_ll, c"itop");
		}
		bind.llvm.ir.bit.bcast(&cg.lc.builder, val, dst_ll, c"cast")
	}

	/// Emits an unconditional trap (`llvm.trap` + `unreachable`) in the current block.
	pub fn trap(cg *mut CodegenState) {
		let void_t = bind.llvm.core.type.void_type(&cg.lc.ctx);
		let fn_ty bind.llvm.core.Type = bind.llvm.core.type.function(void_t, null, 0, false);
		let existing ?*opaque = bind.llvm.core.fn_iter.named(&cg.lc.mod_ref, c"llvm.trap");
		let trap_fn bind.llvm.core.Value = if existing != null {
			bind.llvm.core.wrap.value(existing)
		} else {
			bind.llvm.core.add.function(&cg.lc.mod_ref, c"llvm.trap", fn_ty)
		};
		let _ = bind.llvm.ir.call(&cg.lc.builder, fn_ty, trap_fn, null, 0, c"");
		let _ = bind.llvm.ir.inst.br.unreach(&cg.lc.builder);
	}

	/// Attaches `!prof` branch weights (`1 : 2000`) to a conditional branch whose
	/// `cold_is_then` target is a cold trap/unreachable path.
	pub fn mark_cold_branch(
		cg *mut CodegenState,
		br bind.llvm.core.Value,
		cold_is_then bool
	) {
		if is_empty_ll.val(br) {
			return;
		}
		let k_prof = bind.llvm.core.md.kind_id(&cg.lc.ctx, c"prof", 4);
		if k_prof == 0 {
			return;
		}
		let i32_t = bind.llvm.core.type.int32(&cg.lc.ctx);
		let w_cold = bind.llvm.core.constant.integer(i32_t, 1, false);
		let w_hot = bind.llvm.core.constant.integer(i32_t, 2000, false);
		let mut mds [3]*opaque = [
			bind.llvm.core.md.string(&cg.lc.ctx, c"branch_weights", 14).handle,
			bind.llvm.core.md.val.from(
				if cold_is_then { w_cold } else { w_hot }
			).handle,
			bind.llvm.core.md.val.from(
				if cold_is_then { w_hot } else { w_cold }
			).handle
		];
		let md = bind.llvm.core.md.node(&cg.lc.ctx, &mds[0], 3);
		let md_val = bind.llvm.core.md.val.to(&cg.lc.ctx, md);
		let mut brv = br;
		bind.llvm.core.set.metadata(&brv, k_prof, md_val);
	}

	/// Emits a cold conditional trap (`llvm.trap` + `unreachable`) when `cond` is true.
	pub fn trap_on(cg *mut CodegenState, cond bind.llvm.core.Value) {
		let trap_bb *opaque =
			bind.llvm.core.basic_block.append(&cg.lc.ctx, cg.current_fn, c"ub.trap");
		let ok_bb *opaque = bind.llvm.core.basic_block.append(&cg.lc.ctx, cg.current_fn, c"ub.ok");
		let br = bind.llvm.ir.cond_branch(&cg.lc.builder, cond, trap_bb, ok_bb);
		mark_cold_branch(cg, br, true);
		bind.llvm.ir.position.at_end(&cg.lc.builder, trap_bb);
		trap(cg);
		bind.llvm.ir.position.at_end(&cg.lc.builder, ok_bb);
	}
}

/// Executes `const_int_val`.
pub fn const_int_val(
	a *front.aosoa.AoSoAContext,
	e front.aosoa.ExprId,
	out_v *mut i64
) bool {
	if e.is_null() {
		return false;
	}
	let ek = a.expr_kind(e);
	if ek == front.aosoa.ExprKind.IntLit {
		*out_v = a.expr_int_val(e) cast i64;
		return true;
	}
	let rhs = a.expr_rhs(e);
	if ek == front.aosoa.ExprKind.Unary && std.str.eq(a.expr_unary_op(e), "-") && rhs.is_valid()
		&& a.expr_kind(rhs) == front.aosoa.ExprKind.IntLit {
		*out_v = -(a.expr_int_val(rhs) cast i64);
		return true;
	}
	false
}

/// Saturating arithmetic emitters.
pub mod sat {
	/// Executes `intrinsic`.
	pub fn intrinsic(
		cg *mut CodegenState,
		is_sub bool,
		is_signed bool,
		width i32,
		ty_ll bind.llvm.core.Type,
		lv bind.llvm.core.Value,
		rv bind.llvm.core.Value
	) bind.llvm.core.Value {
		let mut buf [64]u8;
		let pfx []u8 = if is_sub {
			if is_signed { "llvm.ssub.sat.i" } else { "llvm.usub.sat.i" }
		} else {
			if is_signed { "llvm.sadd.sat.i" } else { "llvm.uadd.sat.i" }
		};
		std.mem.copy((&buf[0]) cast [*]mut u8, pfx.ptr, pfx.len);
		let mut pos = pfx.len;
		let mut w i32 = if width > 0 { width } else { 32 };
		let mut digits [16]u8;
		let mut dlen usize = 0;
		for w > 0 {
			digits[dlen] = ('0' cast u8) + ((w % 10) cast u8);
			dlen += 1;
			w /= 10;
		}
		for dlen > 0 {
			dlen -= 1;
			buf[pos] = digits[dlen];
			pos += 1;
		}
		buf[pos] = 0;
		let mut ptys [2]*opaque;
		ptys[0] = ty_ll.handle;
		ptys[1] = ty_ll.handle;
		let fn_ty = bind.llvm.core.type.function(ty_ll, &ptys[0], 2, false);
		let existing ?*opaque = bind.llvm.core.fn_iter.named(
			&cg.lc.mod_ref,
			(&buf[0]) cast [*]u8
		);
		let fn_v bind.llvm.core.Value = if existing != null {
			bind.llvm.core.wrap.value(existing)
		} else {
			bind.llvm.core.add.function(&cg.lc.mod_ref, (&buf[0]) cast [*]u8, fn_ty)
		};
		let mut args [2]*opaque;
		args[0] = lv.handle;
		args[1] = rv.handle;
		bind.llvm.ir.call(&cg.lc.builder, fn_ty, fn_v, &args[0], 2, c"sat")
	}

	/// Executes `mul`.
	pub fn mul(
		cg *mut CodegenState,
		is_signed bool,
		width i32,
		ty_ll bind.llvm.core.Type,
		lv bind.llvm.core.Value,
		rv bind.llvm.core.Value
	) bind.llvm.core.Value {
		let mut buf [64]u8;
		let pfx []u8 = if is_signed {
			"llvm.smul.with.overflow.i"
		} else {
			"llvm.umul.with.overflow.i"
		};
		std.mem.copy((&buf[0]) cast [*]mut u8, pfx.ptr, pfx.len);
		let mut pos = pfx.len;
		let mut w i32 = if width > 0 { width } else { 32 };
		let mut digits [16]u8;
		let mut dlen usize = 0;
		for w > 0 {
			digits[dlen] = ('0' cast u8) + ((w % 10) cast u8);
			dlen += 1;
			w /= 10;
		}
		for dlen > 0 {
			dlen -= 1;
			buf[pos] = digits[dlen];
			pos += 1;
		}
		buf[pos] = 0;
		let i1_t = bind.llvm.core.type.int1(&cg.lc.ctx);
		let mut ret_elems [2]*opaque;
		ret_elems[0] = ty_ll.handle;
		ret_elems[1] = i1_t.handle;
		let ret_st bind.llvm.core.Type = bind.llvm.core.type.st.make(
			&cg.lc.ctx,
			&ret_elems[0],
			2,
			false
		);
		let mut ptys [2]*opaque;
		ptys[0] = ty_ll.handle;
		ptys[1] = ty_ll.handle;
		let fn_ty = bind.llvm.core.type.function(ret_st, &ptys[0], 2, false);
		let existing ?*opaque = bind.llvm.core.fn_iter.named(
			&cg.lc.mod_ref,
			(&buf[0]) cast [*]u8
		);
		let fn_v bind.llvm.core.Value = if existing != null {
			bind.llvm.core.wrap.value(existing)
		} else {
			bind.llvm.core.add.function(&cg.lc.mod_ref, (&buf[0]) cast [*]u8, fn_ty)
		};
		let mut args [2]*opaque;
		args[0] = lv.handle;
		args[1] = rv.handle;
		let res bind.llvm.core.Value = bind.llvm.ir.call(
			&cg.lc.builder,
			fn_ty,
			fn_v,
			&args[0],
			2,
			c"smul"
		);
		let prod bind.llvm.core.Value = bind.llvm.ir.extract_value(
			&cg.lc.builder,
			res,
			0,
			c"mprod"
		);
		let ovf bind.llvm.core.Value = bind.llvm.ir.extract_value(&cg.lc.builder, res, 1, c"movf");
		if !is_signed {
			let max_u bind.llvm.core.Value = bind.llvm.core.constant.integer(
				ty_ll,
				0xFFFFFFFFFFFFFFFF,
				true
			);
			return bind.llvm.ir.select(&cg.lc.builder, ovf, max_u, prod, c"usatmul");
		}
		let zero = bind.llvm.core.constant.integer(ty_ll, 0, false);
		let xsign bind.llvm.core.Value = bind.llvm.ir.bit.bxor(&cg.lc.builder, lv, rv, c"xsign");
		let is_neg bind.llvm.core.Value = bind.llvm.ir.compare.integer(
			&cg.lc.builder,
			bind.llvm.IntPredicate.SignedLessThan,
			xsign,
			zero,
			c"isneg"
		);
		let min_u u64 = if (width > 0 && width <= 64) {
			((1 cast u64) << ((width - 1) cast u64))
		} else {
			0x8000000000000000
		};
		let max_u = min_u - 1;
		let min_v = bind.llvm.core.constant.integer(ty_ll, min_u, true);
		let max_v = bind.llvm.core.constant.integer(ty_ll, max_u, true);
		let sat_v bind.llvm.core.Value = bind.llvm.ir.select(
			&cg.lc.builder,
			is_neg,
			min_v,
			max_v,
			c"satlim"
		);
		bind.llvm.ir.select(&cg.lc.builder, ovf, sat_v, prod, c"ssatmul")
	}
}

/// Terminates the current block as unreachable after a diverging operation (`llvm.trap` or
/// `never` call), creating a dead continuation block if a value of `expected` type is needed.
pub fn finish_divergent(
	cg *mut CodegenState,
	expected ?*mut middle.types.StType
) bind.llvm.core.Value {
	if !block_has_terminator(cg) {
		let _ = bind.llvm.ir.inst.br.unreach(&cg.lc.builder);
	}
	if expected != null {
		let eu *mut middle.types.StType = middle.types.underlying(expected);
		if !middle.types.is_ty.unit(eu) && eu.kind != middle.types.TypeKind.Never {
			let cont_bb *opaque = bind.llvm.core.basic_block.append(
				&cg.lc.ctx,
				cg.current_fn,
				c"div.cont"
			);
			bind.llvm.ir.position.at_end(&cg.lc.builder, cont_bb);
			return bind.llvm.core.constant.undef(
				back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, expected)
			);
		}
	}
	empty_ll.val()
}

/// Runtime UB/bounds-checked arithmetic and indexing emitters.
pub mod checked {
	/// Emits runtime overflow-checked integer +, -, * via
	/// `llvm.{s,u}{add,sub,mul}.with.overflow.iN`.
	pub fn overflow_arith(
		cg *mut CodegenState,
		op front.token.Op,
		is_signed bool,
		width i32,
		ty_ll bind.llvm.core.Type,
		lv bind.llvm.core.Value,
		rv bind.llvm.core.Value
	) bind.llvm.core.Value {
		let mut buf [64]u8;
		let pfx []u8 = if op == .Add {
			if is_signed { "llvm.sadd.with.overflow.i" } else { "llvm.uadd.with.overflow.i" }
		} else if op == .Sub {
			if is_signed { "llvm.ssub.with.overflow.i" } else { "llvm.usub.with.overflow.i" }
		} else {
			if is_signed { "llvm.smul.with.overflow.i" } else { "llvm.umul.with.overflow.i" }
		};
		std.mem.copy((&buf[0]) cast [*]mut u8, pfx.ptr, pfx.len);
		let mut pos = pfx.len;
		let mut w i32 = if width > 0 { width } else { 32 };
		let mut digits [16]u8;
		let mut dlen usize = 0;
		for w > 0 {
			digits[dlen] = ('0' cast u8) + ((w % 10) cast u8);
			dlen += 1;
			w /= 10;
		}
		for dlen > 0 {
			dlen -= 1;
			buf[pos] = digits[dlen];
			pos += 1;
		}
		buf[pos] = 0;
		let i1_t = bind.llvm.core.type.int1(&cg.lc.ctx);
		let mut ret_elems [2]*opaque;
		ret_elems[0] = ty_ll.handle;
		ret_elems[1] = i1_t.handle;
		let ret_st bind.llvm.core.Type = bind.llvm.core.type.st.make(
			&cg.lc.ctx,
			&ret_elems[0],
			2,
			false
		);
		let mut ptys [2]*opaque;
		ptys[0] = ty_ll.handle;
		ptys[1] = ty_ll.handle;
		let fn_ty = bind.llvm.core.type.function(ret_st, &ptys[0], 2, false);
		let existing ?*opaque = bind.llvm.core.fn_iter.named(
			&cg.lc.mod_ref,
			(&buf[0]) cast [*]u8
		);
		let fn_v bind.llvm.core.Value = if existing != null {
			bind.llvm.core.wrap.value(existing)
		} else {
			bind.llvm.core.add.function(&cg.lc.mod_ref, (&buf[0]) cast [*]u8, fn_ty)
		};
		let mut args [2]*opaque;
		args[0] = lv.handle;
		args[1] = rv.handle;
		let res bind.llvm.core.Value = bind.llvm.ir.call(
			&cg.lc.builder,
			fn_ty,
			fn_v,
			&args[0],
			2,
			c"ovfop"
		);
		let val bind.llvm.core.Value = bind.llvm.ir.extract_value(
			&cg.lc.builder,
			res,
			0,
			c"ovfval"
		);
		let ovf bind.llvm.core.Value = bind.llvm.ir.extract_value(
			&cg.lc.builder,
			res,
			1,
			c"ovfbit"
		);
		back.codegen.expressions.emit_util.trap_on(cg, ovf);
		val
	}

	/// Emits runtime-checked signed negation (traps on MIN_INT).
	pub fn neg(
		cg *mut CodegenState,
		width i32,
		ty_ll bind.llvm.core.Type,
		v bind.llvm.core.Value
	) bind.llvm.core.Value {
		let zero = bind.llvm.core.constant.integer(ty_ll, 0, false);
		overflow_arith(cg, front.token.Op.Sub, true, width, ty_ll, zero, v)
	}

	/// Emits runtime-checked division or remainder (traps on /0, %0, or signed MIN / -1).
	pub fn div_rem(
		cg *mut CodegenState,
		is_rem bool,
		is_signed bool,
		width i32,
		ty_ll bind.llvm.core.Type,
		lv bind.llvm.core.Value,
		rv bind.llvm.core.Value
	) bind.llvm.core.Value {
		let zero = bind.llvm.core.constant.integer(ty_ll, 0, false);
		let is_z bind.llvm.core.Value = bind.llvm.ir.compare.integer(
			&cg.lc.builder,
			bind.llvm.IntPredicate.Equal,
			rv,
			zero,
			c"divz"
		);
		if is_signed && width > 0 && width <= 64 {
			let min_u = (1 cast u64) << ((width - 1) cast u64);
			let min_v = bind.llvm.core.constant.integer(ty_ll, min_u, true);
			let neg1_v bind.llvm.core.Value = bind.llvm.core.constant.integer(
				ty_ll,
				0xFFFFFFFFFFFFFFFF,
				true
			);
			let is_min bind.llvm.core.Value = bind.llvm.ir.compare.integer(
				&cg.lc.builder,
				bind.llvm.IntPredicate.Equal,
				lv,
				min_v,
				c"ismin"
			);
			let is_neg1 bind.llvm.core.Value = bind.llvm.ir.compare.integer(
				&cg.lc.builder,
				bind.llvm.IntPredicate.Equal,
				rv,
				neg1_v,
				c"isneg1"
			);
			let is_ovf bind.llvm.core.Value = bind.llvm.ir.bit.band(
				&cg.lc.builder,
				is_min,
				is_neg1,
				c"divovf"
			);
			let bad bind.llvm.core.Value = bind.llvm.ir.bit.bor(
				&cg.lc.builder,
				is_z,
				is_ovf,
				c"divbad"
			);
			back.codegen.expressions.emit_util.trap_on(cg, bad);
		} else {
			back.codegen.expressions.emit_util.trap_on(cg, is_z);
		}
		if is_rem {
			return if is_signed {
				bind.llvm.ir.srem(&cg.lc.builder, lv, rv, c"srem")
			} else {
				bind.llvm.ir.urem(&cg.lc.builder, lv, rv, c"urem")
			};
		}
		return if is_signed {
			bind.llvm.ir.sdiv(&cg.lc.builder, lv, rv, c"sdiv")
		} else {
			bind.llvm.ir.udiv(&cg.lc.builder, lv, rv, c"udiv")
		};
	}

	/// Emits runtime-checked shift (traps when shift count >= width or < 0).
	pub fn shift(
		cg *mut CodegenState,
		is_shr bool,
		is_signed bool,
		width i32,
		ty_ll bind.llvm.core.Type,
		lv bind.llvm.core.Value,
		rv bind.llvm.core.Value
	) bind.llvm.core.Value {
		let w_u64 u64 = if width > 0 { width cast u64 } else { 32 };
		let w_v = bind.llvm.core.constant.integer(ty_ll, w_u64, false);
		let bad bind.llvm.core.Value = bind.llvm.ir.compare.integer(
			&cg.lc.builder,
			bind.llvm.IntPredicate.UnsignedGreaterOrEqual,
			rv,
			w_v,
			c"shbad"
		);
		back.codegen.expressions.emit_util.trap_on(cg, bad);
		if is_shr {
			return if is_signed {
				bind.llvm.ir.ashr(&cg.lc.builder, lv, rv, c"ashr")
			} else {
				bind.llvm.ir.lshr(&cg.lc.builder, lv, rv, c"lshr")
			};
		}
		bind.llvm.ir.shl(&cg.lc.builder, lv, rv, c"shl")
	}

	/// Emits a runtime bounds check for `idx < len` (unsigned), trapping otherwise.
	pub fn bounds(
		cg *mut CodegenState,
		idx bind.llvm.core.Value,
		len bind.llvm.core.Value
	) {
		let bad bind.llvm.core.Value = bind.llvm.ir.compare.integer(
			&cg.lc.builder,
			bind.llvm.IntPredicate.UnsignedGreaterOrEqual,
			idx,
			len,
			c"idxoob"
		);
		back.codegen.expressions.emit_util.trap_on(cg, bad);
	}

	/// Emits a runtime bounds check for slicing `0 <= low <= high <= len` (unsigned).
	pub fn slice_bounds(
		cg *mut CodegenState,
		low bind.llvm.core.Value,
		high bind.llvm.core.Value,
		len bind.llvm.core.Value,
		check_len bool
	) {
		let bad_ord bind.llvm.core.Value = bind.llvm.ir.compare.integer(
			&cg.lc.builder,
			bind.llvm.IntPredicate.UnsignedGreaterThan,
			low,
			high,
			c"sloob"
		);
		if check_len {
			let bad_hi bind.llvm.core.Value = bind.llvm.ir.compare.integer(
				&cg.lc.builder,
				bind.llvm.IntPredicate.UnsignedGreaterThan,
				high,
				len,
				c"shoob"
			);
			let bad bind.llvm.core.Value = bind.llvm.ir.bit.bor(
				&cg.lc.builder,
				bad_ord,
				bad_hi,
				c"slbad"
			);
			back.codegen.expressions.emit_util.trap_on(cg, bad);
		} else {
			back.codegen.expressions.emit_util.trap_on(cg, bad_ord);
		}
	}
}

/// Helpers for attaching call-site LLVM attributes.
pub mod call_site {
	/// Enum attribute helpers for call sites.
	pub mod enum_attr {
		/// Attaches an enum attribute `name` of length `len` and value `val` at `attr_idx` of
		/// `call_val`.
		pub fn with_val(
			cg *mut CodegenState,
			call_val bind.llvm.core.Value,
			attr_idx u32,
			name [*]u8,
			len usize,
			val u64
		) {
			let k = bind.llvm.core.enum_attr_kind(name, len);
			if k != 0 {
				let attr = bind.llvm.core.create.attr.enum_kind(&cg.lc.ctx, k, val);
				bind.llvm.core.add.attr.call_site(call_val, attr_idx, attr);
			}
		}

		/// Attaches an enum attribute `name` of length `len` at `attr_idx` of `call_val`.
		pub fn basic(
			cg *mut CodegenState,
			call_val bind.llvm.core.Value,
			attr_idx u32,
			name [*]u8,
			len usize
		) {
			with_val(cg, call_val, attr_idx, name, len, 0);
		}
	}

	/// Attaches LLVM's `noalias` attribute to argument `attr_idx` (1-based) of `call_val`.
	pub fn noalias(
		cg *mut CodegenState,
		call_val bind.llvm.core.Value,
		attr_idx u32
	) {
		enum_attr.basic(cg, call_val, attr_idx, c"noalias", 7);
	}

	/// Attaches LLVM's `nonnull` attribute at `attr_idx` (`0` = return, 1-based = arg) of
	/// `call_val`.
	pub fn nonnull(
		cg *mut CodegenState,
		call_val bind.llvm.core.Value,
		attr_idx u32
	) {
		enum_attr.basic(cg, call_val, attr_idx, c"nonnull", 7);
	}

	/// Attaches LLVM's `noundef` attribute at `attr_idx` (`0` = return, 1-based = arg) of
	/// `call_val`.
	pub fn noundef(
		cg *mut CodegenState,
		call_val bind.llvm.core.Value,
		attr_idx u32
	) {
		enum_attr.basic(cg, call_val, attr_idx, c"noundef", 7);
	}

	/// Attaches `dereferenceable(N)` or `dereferenceable_or_null(N)` for single-item pointers.
	pub fn ptr_deref(
		cg *mut CodegenState,
		call_val bind.llvm.core.Value,
		attr_idx u32,
		ty ?*mut middle.types.StType
	) {
		let sz = back.codegen.types.ptr_deref_bytes(&cg.lc.td, ty);
		if sz == 0 {
			return;
		}
		if back.codegen.types.param_ty.is_nonnull_ptr(ty) {
			enum_attr.with_val(cg, call_val, attr_idx, c"dereferenceable", 15, sz);
		} else {
			enum_attr.with_val(cg, call_val, attr_idx, c"dereferenceable_or_null", 23, sz);
		}
	}

	/// Attaches `align(A)` and `dereferenceable(S)` for an ABI storage pointer
	/// (`sret`/`byval`/`Indirect`).
	pub fn storage_ptr_attrs(
		cg *mut CodegenState,
		call_val bind.llvm.core.Value,
		attr_idx u32,
		storage_ty bind.llvm.core.Type
	) {
		let sz = bind.llvm.target.data.abi.size(&cg.lc.td, storage_ty);
		if sz > 0 {
			enum_attr.with_val(cg, call_val, attr_idx, c"dereferenceable", 15, sz);
		}
		let al = bind.llvm.target.data.abi.alignment(&cg.lc.td, storage_ty) cast u64;
		if al > 0 {
			enum_attr.with_val(cg, call_val, attr_idx, c"align", 5, al);
		}
	}

	/// Attaches the C ABI integer extension attribute (`zeroext`/`signext`) if applicable.
	pub fn c_abi_ext(
		cg *mut CodegenState,
		call_val bind.llvm.core.Value,
		attr_idx u32,
		ty ?*mut middle.types.StType
	) {
		let ext = back.codegen.types.c_abi.ext_attr(&cg.lc.td, ty);
		if ext != null {
			enum_attr.basic(cg, call_val, attr_idx, ext, 7);
		}
	}
}

/// Per-function local address-escape analysis for call-site `noalias`.
pub mod escape {
	pub fn is_escaped(cg *CodegenState, sym *opaque) bool {
		for let mut i usize = 0; i < cg.escaped_syms.len; i += 1 {
			if cg.escaped_syms.data[i] == sym {
				return true;
			}
		}
		false
	}

	pub fn is_local_slot(cg *mut CodegenState, e front.aosoa.ExprId) bool {
		let a = cg.sema.aosoa;
		let mut cur = e;
		for cur.is_valid() {
			match a.expr_kind(cur) {
				.Member | .TupleIndex | .Index => {
					cur = a.expr_lhs(cur);
				}
				.Ident => {
					let p = a.expr_path(cur);
					if p.len != 1 {
						return false;
					}
					let name = a.str(.{ raw = a.span_get(p, 0) });
					return find.local(cg, name) != null;
				}
				_ => {
					return false;
				}
			}
		}
		false
	}

	pub fn is_macro_call(cg *mut CodegenState, lhs front.aosoa.ExprId) bool {
		if !lhs.is_valid() {
			return false;
		}
		let a = cg.sema.aosoa;
		let ssym = a.expr_sema_sym(lhs);
		if ssym == null {
			return false;
		}
		let sym = ssym cast *middle.symbol.Symbol;
		sym.kind == .Fn
			&& sym.fn_decl.is_valid()
			&& a.fn_flag(sym.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO)
	}

	mod mark {
		pub fn sym(cg *mut CodegenState, s *opaque) {
			if is_escaped(cg, s) {
				return;
			}
			let _ = cg.escaped_syms.push(&cg.sema.aosoa.arena, s);
		}

		pub fn lvalue(cg *mut CodegenState, e front.aosoa.ExprId) {
			let s = local_lvalue_sym(cg, e);
			if s != null {
				sym(cg, s);
			}
		}
	}

	/// Returns the root local `Symbol` pointer of lvalue `e` if it is a non-static
	/// stack variable (or direct struct/tuple/array projection of one).
	pub fn local_lvalue_sym(cg *mut CodegenState, e front.aosoa.ExprId) ?*opaque {
		let a = cg.sema.aosoa;
		let mut cur = e;
		for cur.is_valid() {
			match a.expr_kind(cur) {
				.Member | .TupleIndex | .Index => {
					let lhs = a.expr_lhs(cur);
					let lhs_ty = expr_type(cg, lhs, null);
					let lu = middle.types.underlying(lhs_ty);
					if lu.kind == .Pointer || lu.kind == .Slice {
						return null;
					}
					cur = lhs;
				}
				.Ident => {
					let p = a.expr_path(cur);
					if p.len != 1 {
						return null;
					}
					let ssym = a.expr_sema_sym(cur);
					if ssym == null {
						return null;
					}
					let sym = ssym cast *middle.symbol.Symbol;
					if (sym.kind != .Var && sym.kind != .Param) || sym.is_static {
						return null;
					}
					return ssym;
				}
				_ => {
					return null;
				}
			}
		}
		null
	}

	/// Statement and expression walkers that record escaping local addresses.
	pub mod scan {
		mod span {
			pub fn exprs(cg *mut CodegenState, sp front.aosoa.SpanU32) {
				let a = cg.sema.aosoa;
				for let mut i usize = 0; i < (sp.len cast usize); i += 1 {
					expr(cg, .{ raw = a.span_get(sp, i) });
				}
			}

			pub fn stmts(cg *mut CodegenState, sp front.aosoa.SpanU32) {
				let a = cg.sema.aosoa;
				for let mut i usize = 0; i < (sp.len cast usize); i += 1 {
					stmt(cg, .{ raw = a.span_get(sp, i) });
				}
			}
		}

		fn asm_ops(cg *mut CodegenState, sp front.aosoa.SpanU32) {
			let a = cg.sema.aosoa;
			for let mut i usize = 0; i < (sp.len cast usize); i += 1 {
				let op front.aosoa.AsmOperandId = .{ raw = a.span_get(sp, i) };
				expr(cg, a.asm_op_expr(op));
			}
		}

		fn expr(cg *mut CodegenState, e front.aosoa.ExprId) {
			if !e.is_valid() {
				return;
			}
			let a = cg.sema.aosoa;
			match a.expr_kind(e) {
				.AddrOf => {
					let lhs = a.expr_lhs(e);
					mark.lvalue(cg, lhs);
					expr(cg, lhs);
				}
				.Call => {
					let lhs = a.expr_lhs(e);
					expr(cg, lhs);
					let args = a.expr_args(e);
					if is_macro_call(cg, lhs) {
						span.exprs(cg, args);
						return;
					}
					for let mut i usize = 0; i < (args.len cast usize); i += 1 {
						let ae front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
						if ae.is_valid() && a.expr_kind(ae) == .AddrOf {
							expr(cg, a.expr_lhs(ae));
						} else {
							expr(cg, ae);
						}
					}
				}
				.Unary => expr(cg, a.expr_rhs(e)),
				.Binary | .Assign | .ModDecl => {
					expr(cg, a.expr_lhs(e));
					expr(cg, a.expr_rhs(e));
				}
				.Index | .Slice => {
					expr(cg, a.expr_lhs(e));
					expr(cg, a.expr_rhs(e));
					expr(cg, a.expr_index_low(e));
				}
				.Member | .TupleIndex | .Cast | .Offsetof | .VaArg
					| .Sizeof | .Alignof | .Bitsof | .NameOfType
					| .NameOfTag | .LenOf | .FnParams | .FnRet => {
					expr(cg, a.expr_lhs(e));
				}
				.Mutcast | .Deref | .VaStart | .VaCopy | .VaEnd => {
					expr(cg, a.expr_lhs(e));
					expr(cg, a.expr_rhs(e));
				}
				.VariantInit | .StructLit | .TupleLit | .ArrayLit
					| .SrcEmbed | .Stringify | .DiagWarn | .DiagErr
					| .AtomicLoad | .AtomicStore | .AtomicSwap
					| .AtomicCas | .AtomicCasWeak | .AtomicFetchAdd
					| .AtomicFetchSub | .AtomicFetchAnd | .AtomicFetchOr
					| .AtomicFetchXor => {
					expr(cg, a.expr_lhs(e));
					span.exprs(cg, a.expr_args(e));
				}
				.Block | .If | .Match => {
					stmt(cg, a.expr_block(e));
				}
				_ => {}
			}
		}

		/// Scans `s` for `AddrOf` expressions that escape local variables outside direct calls.
		pub fn stmt(cg *mut CodegenState, s front.aosoa.StmtId) {
			if !s.is_valid() {
				return;
			}
			let a = cg.sema.aosoa;
			match a.stmt_kind(s) {
				.Block => {
					span.stmts(cg, a.stmt_body(s));
					expr(cg, a.stmt_tail_expr(s));
					let exp = a.expansion(s);
					if exp.is_valid() {
						stmt(cg, exp);
					}
				}
				.If => {
					expr(cg, a.stmt_cond(s));
					stmt(cg, a.stmt_then_block(s));
					stmt(cg, a.stmt_else_block(s));
					let exp = a.expansion(s);
					if exp.is_valid() {
						stmt(cg, exp);
					}
				}
				.For => {
					span.stmts(cg, a.stmt_for_inits(s));
					expr(cg, a.stmt_for_cond(s));
					span.exprs(cg, a.stmt_for_steps(s));
					stmt(cg, a.stmt_loop_body(s));
					let exp = a.expansion(s);
					if exp.is_valid() {
						stmt(cg, exp);
					}
				}
				.VarDecl | .ConstDecl => {
					let vars = a.stmt_vars(s);
					for let mut i usize = 0; i < (vars.len cast usize); i += 1 {
						let v front.aosoa.VarDeclId = .{ raw = a.span_get(vars, i) };
						expr(cg, a.var_init(v));
					}
				}
				.Match => {
					expr(cg, a.stmt_scrutinee(s));
					let arms = a.stmt_arms(s);
					for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
						let arm front.aosoa.MatchArmId = .{ raw = a.span_get(arms, i) };
						stmt(cg, a.match_arm_body(arm));
					}
				}
				.ExprStmt => expr(cg, a.stmt_expr(s)),
				.Return | .Yield => expr(cg, a.stmt_ret_val(s)),
				.Defer => stmt(cg, a.stmt_defer_body(s)),
				.Asm => {
					asm_ops(cg, a.stmt_asm_inputs(s));
					asm_ops(cg, a.stmt_asm_outputs(s));
				}
				_ => {}
			}
		}
	}

	/// Returns true if pointer parameter `pname` may escape `body`
	/// (stored, returned, cast, or passed to a call).
	pub fn ptr_param_escapes(
		a *front.aosoa.AoSoAContext,
		body front.aosoa.StmtId,
		pname []u8
	) bool {
		stmt_uses_arg(a, body, pname)
	}

	fn is_param_ident(a *front.aosoa.AoSoAContext, e front.aosoa.ExprId, pname []u8) bool {
		if !e.is_valid() || a.expr_kind(e) != front.aosoa.ExprKind.Ident {
			return false;
		}
		let p = a.expr_path(e);
		p.len == 1 && std.str.eq(a.str(.{ raw = a.span_get(p, 0) }), pname)
	}

	fn arg_escapes_expr(a *front.aosoa.AoSoAContext, e front.aosoa.ExprId, pname []u8) bool {
		if !e.is_valid() {
			return false;
		}
		let ek = a.expr_kind(e);
		let lhs = a.expr_lhs(e);
		let rhs = a.expr_rhs(e);
		match ek {
			.Ident => return is_param_ident(a, e, pname),
			.Deref => return !is_param_ident(a, lhs, pname) && arg_escapes_expr(a, lhs, pname),
			.Member => {
				return !is_param_ident(a, lhs, pname) && arg_escapes_expr(a, lhs, pname);
			}
			.Index => {
				return (!is_param_ident(a, lhs, pname) && arg_escapes_expr(a, lhs, pname))
					|| arg_escapes_expr(a, rhs, pname);
			}
			.Binary => {
				let op = a.expr_op(e);
				if op == .Eq || op == .Ne || op == .Lt || op == .Le || op == .Gt || op == .Ge {
					let l_ok = is_param_ident(a, lhs, pname)
						|| !arg_escapes_expr(a, lhs, pname);
					let r_ok = is_param_ident(a, rhs, pname)
						|| !arg_escapes_expr(a, rhs, pname);
					return !l_ok || !r_ok;
				}
				return arg_escapes_expr(a, lhs, pname) || arg_escapes_expr(a, rhs, pname);
			}
			.Assign => {
				let l_esc = !is_param_ident(a, lhs, pname) && arg_escapes_expr(a, lhs, pname);
				return l_esc || arg_escapes_expr(a, rhs, pname);
			}
			.Call => {
				if arg_escapes_expr(a, lhs, pname) {
					return true;
				}
				let args = a.expr_args(e);
				for let mut i usize = 0; i < (args.len cast usize); i += 1 {
					if arg_escapes_expr(a, .{ raw = a.span_get(args, i) }, pname) {
						return true;
					}
				}
				return false;
			}
			.Unary => return arg_escapes_expr(a, rhs, pname),
			.Mutcast => return arg_escapes_expr(a, lhs, pname) || arg_escapes_expr(a, rhs, pname),
			.If | .Block | .Match => return stmt_uses_arg(a, a.expr_block(e), pname),
			.Cast | .AddrOf | .TupleIndex => {
				return arg_escapes_expr(a, lhs, pname);
			}
			.Slice => {
				return arg_escapes_expr(a, lhs, pname)
					|| arg_escapes_expr(a, rhs, pname)
					|| arg_escapes_expr(a, a.expr_index_low(e), pname);
			}
			.StructLit | .ArrayLit | .TupleLit | .VariantInit => {
				let args = a.expr_args(e);
				for let mut i usize = 0; i < (args.len cast usize); i += 1 {
					if arg_escapes_expr(a, .{ raw = a.span_get(args, i) }, pname) {
						return true;
					}
				}
				return false;
			}
			_ => return false
		}
	}

	fn stmt_uses_arg(a *front.aosoa.AoSoAContext, s front.aosoa.StmtId, pname []u8) bool {
		if !s.is_valid() {
			return false;
		}
		match a.stmt_kind(s) {
			.Block => {
				let body = a.stmt_body(s);
				for let mut i usize = 0; i < (body.len cast usize); i += 1 {
					if stmt_uses_arg(a, .{ raw = a.span_get(body, i) }, pname) {
						return true;
					}
				}
				if arg_escapes_expr(a, a.stmt_tail_expr(s), pname) {
					return true;
				}
				let exp = a.expansion(s);
				return exp.is_valid() && stmt_uses_arg(a, exp, pname);
			}
			.If => {
				if arg_escapes_expr(a, a.stmt_cond(s), pname)
					|| stmt_uses_arg(a, a.stmt_then_block(s), pname)
					|| stmt_uses_arg(a, a.stmt_else_block(s), pname) {
					return true;
				}
				let exp = a.expansion(s);
				return exp.is_valid() && stmt_uses_arg(a, exp, pname);
			}
			.For => {
				let fis = a.stmt_for_inits(s);
				for let mut i usize = 0; i < (fis.len cast usize); i += 1 {
					if stmt_uses_arg(a, .{ raw = a.span_get(fis, i) }, pname) {
						return true;
					}
				}
				if arg_escapes_expr(a, a.stmt_for_cond(s), pname) {
					return true;
				}
				let fss = a.stmt_for_steps(s);
				for let mut i usize = 0; i < (fss.len cast usize); i += 1 {
					if arg_escapes_expr(a, .{ raw = a.span_get(fss, i) }, pname) {
						return true;
					}
				}
				if stmt_uses_arg(a, a.stmt_loop_body(s), pname) {
					return true;
				}
				let exp = a.expansion(s);
				return exp.is_valid() && stmt_uses_arg(a, exp, pname);
			}
			.VarDecl | .ConstDecl => {
				let vars = a.stmt_vars(s);
				for let mut i usize = 0; i < (vars.len cast usize); i += 1 {
					let v front.aosoa.VarDeclId = .{ raw = a.span_get(vars, i) };
					if arg_escapes_expr(a, a.var_init(v), pname) {
						return true;
					}
				}
				return false;
			}
			.Match => {
				if arg_escapes_expr(a, a.stmt_scrutinee(s), pname) {
					return true;
				}
				let arms = a.stmt_arms(s);
				for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
					let arm front.aosoa.MatchArmId = .{ raw = a.span_get(arms, i) };
					if stmt_uses_arg(a, a.match_arm_body(arm), pname) {
						return true;
					}
				}
				return false;
			}
			.ExprStmt => return arg_escapes_expr(a, a.stmt_expr(s), pname),
			.Return | .Yield => return arg_escapes_expr(a, a.stmt_ret_val(s), pname),
			.Defer => return stmt_uses_arg(a, a.stmt_defer_body(s), pname),
			.Asm => return true,
			_ => return false
		}
	}

	/// Returns true if call argument `arg_e` (`&local`) is provably non-aliasing at this call site.
	pub fn can_mark_arg_noalias(
		cg *mut CodegenState,
		arg_e front.aosoa.ExprId,
		all_args front.aosoa.SpanU32,
		self_idx usize,
		extra_sym ?*opaque
	) bool {
		let a = cg.sema.aosoa;
		if !arg_e.is_valid() || a.expr_kind(arg_e) != .AddrOf {
			return false;
		}
		let lv = a.expr_lhs(arg_e);
		let sym_opt = local_lvalue_sym(cg, lv);
		if sym_opt == null || !is_local_slot(cg, lv) {
			return false;
		}
		if is_escaped(cg, sym_opt) {
			return false;
		}
		if extra_sym != null && extra_sym == sym_opt {
			return false;
		}
		for let mut j usize = 0; j < (all_args.len cast usize); j += 1 {
			if j == self_idx {
				continue;
			}
			let other front.aosoa.ExprId = .{ raw = a.span_get(all_args, j) };
			if other.is_valid() && a.expr_kind(other) == .AddrOf {
				let other_sym = local_lvalue_sym(cg, a.expr_lhs(other));
				if other_sym != null && other_sym == sym_opt {
					return false;
				}
			}
		}
		true
	}
}
