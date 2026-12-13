mod back.codegen.statements;
import "back/codegen/expressions.sl";
import "back/codegen/types.sl";
import "front/aosoa.sl";
import "llvm/core.sl";
import "llvm/ir.sl";
import "llvm/llvm.sl";
import "llvm/target.sl";
import "middle/sema/validation.sl";
import "middle/types.sl";
import "std/mem.sl";
import "std/str.sl";

mod append {
	pub fn str_buf(
		arena *mut front.aosoa.NodeArena,
		buf *mut [*]mut u8,
		len *mut usize,
		cap *mut usize,
		s []u8
	) {
		for *len + s.len + 1 > *cap {
			let nc = *cap * 2;
			let nb [*]mut u8 = front.aosoa.arena_mem.alloc(arena, nc) cast [*]mut u8;
			std.mem.copy(nb, *buf, *len);
			*buf = nb;
			*cap = nc;
		}
		if s.len > 0 {
			std.mem.copy((&((*buf)[*len])) cast [*]mut u8, s.ptr, s.len);
			*len += s.len;
		}
	}

	/// Scope lifetime helpers.
	pub mod lifetime {
		/// Emits `llvm.lifetime.end` for all scoped locals at or above `min_depth`.
		pub fn end(
			cg *mut back.codegen.expressions.CodegenState,
			min_depth u32
		) {
			if back.codegen.expressions.block_has_terminator(cg) {
				return;
			}
			let mut i = cg.locals.len;
			for i > 0 {
				i -= 1;
				if cg.locals.data[i].scope_depth < min_depth {
					break;
				}
				if cg.locals.data[i].has_lifetime {
					back.codegen.expressions.emit_lifetime(cg, true, cg.locals.data[i].ptr);
				}
			}
		}
	}

	pub fn asm_constraint(
		arena *mut front.aosoa.NodeArena,
		buf *mut [*]mut u8,
		len *mut usize,
		cap *mut usize,
		c []u8
	) {
		if c.len >= 2 && c[0] == ('=' cast u8) && c[1] != ('{' cast u8) && c.len > 2 {
			append.str_buf(arena, buf, len, cap, "={");
			append.str_buf(arena, buf, len, cap, c[1..c.len]);
			append.str_buf(arena, buf, len, cap, "}");
			return;
		}
		append.str_buf(arena, buf, len, cap, c);
	}
}

fn emit_static_const_init(
	cg *mut back.codegen.expressions.CodegenState,
	vinit front.aosoa.ExprId,
	st_ty *mut middle.types.StType,
	ll_ty bind.llvm.core.Type
) bind.llvm.core.Value {
	if vinit.is_null() {
		return bind.llvm.core.constant.null_value(ll_ty);
	}
	let a = cg.sema.aosoa;
	let ek = a.expr_kind(vinit);
	if ek == .StringLit || ek == .SrcEmbed || ek == .Stringify {
		let s = a.expr_str_val(vinit);
		let st_u = middle.types.underlying(st_ty);
		if st_u.kind == .Array {
			return bind.llvm.core.constant.string(
				&cg.lc.ctx,
				if s.len > 0 { s.ptr } else { c"" },
				s.len,
				!a.expr_flag(vinit, front.aosoa.expr_flag.is_kind.CSTRING)
			);
		}
		let arr_ty = bind.llvm.core.type.array(
			bind.llvm.core.type.int8(&cg.lc.ctx),
			(s.len + 1) cast u64
		);
		let mut gstr = bind.llvm.core.add.global(&cg.lc.mod_ref, arr_ty, c".lstr");
		let cstr_val = bind.llvm.core.constant.string(
			&cg.lc.ctx,
			if s.len > 0 { s.ptr } else { c"" },
			s.len,
			false
		);
		bind.llvm.core.set.initializer(&gstr, cstr_val);
		bind.llvm.core.set.global_constant(&gstr, true);
		bind.llvm.core.set.linkage(&gstr, .Private);
		if st_u.kind == .Pointer {
			return gstr;
		}
		if st_u.kind == .Slice {
			let len_ll = back.codegen.types.to_llvm.type_of(
				&cg.lc.ctx,
				&cg.lc.td,
				cg.sema.tx.usize_t
			);
			let len_v = bind.llvm.core.constant.integer(len_ll, s.len cast u64, false);
			let mut elems [2]*opaque;
			elems[0] = gstr.handle;
			elems[1] = len_v.handle;
			return bind.llvm.core.constant.composite.record(&cg.lc.ctx, &elems[0], 2, false);
		}
	}
	let cv = middle.sema.validation.ct.eval.expr(cg.sema, vinit, null, st_ty, 0);
	if cv.kind != .Invalid {
		let ll_c = back.codegen.expressions.ct_to_llvm_const(cg, &cv, st_ty);
		if !back.codegen.expressions.is_empty_ll.val(ll_c) {
			return ll_c;
		}
	}
	let cev = cg.sema.eval_const(vinit, st_ty);
	if cev.kind == .Int {
		let is_signed = middle.types.underlying(st_ty).kind == .SInt;
		return bind.llvm.core.constant.integer(ll_ty, cev.int_val, is_signed);
	}
	if cev.kind == .Float {
		return bind.llvm.core.constant.real(ll_ty, cev.flt_val);
	}
	if cev.kind == .Bool {
		return bind.llvm.core.constant.integer(
			ll_ty,
			if cev.bool_val { 1 } else { 0 },
			false
		);
	}
	bind.llvm.core.constant.null_value(ll_ty)
}

/// Statement and function body codegen.
pub mod emit {
	/// Helper `defers_from_depth`.
	pub fn defers_from_depth(cg *mut back.codegen.expressions.CodegenState, min_depth u32) {
		let mut i = cg.defers.len;
		for i > 0 {
			i -= 1;
			if cg.defers.data[i].scope_depth < min_depth {
				break;
			}
			if !back.codegen.expressions.block_has_terminator(cg) {
				stmt(cg, cg.defers.data[i].stmt);
			}
		}
	}

	/// Scope lifetime helpers.
	pub mod lifetime {
		/// Emits `llvm.lifetime.end` for all scoped locals at or above `min_depth`.
		pub fn end(
			cg *mut back.codegen.expressions.CodegenState,
			min_depth u32
		) {
			if back.codegen.expressions.block_has_terminator(cg) {
				return;
			}
			let mut i = cg.locals.len;
			for i > 0 {
				i -= 1;
				if cg.locals.data[i].scope_depth < min_depth {
					break;
				}
				if cg.locals.data[i].has_lifetime {
					back.codegen.expressions.emit_lifetime(cg, true, cg.locals.data[i].ptr);
				}
			}
		}
	}

	/// Helper `return_value`.
	pub fn return_value(
		cg *mut back.codegen.expressions.CodegenState,
		value bind.llvm.core.Value
	) {
		if cg.current_fn_abi == .C {
			let abi = back.codegen.types.classify_c_abi(
				&cg.lc.ctx,
				&cg.lc.td,
				cg.current_fn_ret,
				true
			);
			if abi.kind == .SRet {
				let slot = bind.llvm.core.param(&cg.current_fn, 0);
				let _ = bind.llvm.ir.store(&cg.lc.builder, value, slot);
				let _ = bind.llvm.ir.ret_void(&cg.lc.builder);
				return;
			}
			if abi.kind == .Coerce {
				let result = back.codegen.expressions.val_conv.reinterpret_c_abi(
					cg,
					value,
					abi.coerced_ty
				);
				let _ = bind.llvm.ir.ret(&cg.lc.builder, result);
				return;
			}
		}
		let _ = bind.llvm.ir.ret(&cg.lc.builder, value);
	}

	/// Executes `fn_body` (emit function body with trailing-expression return support).
	pub fn fn_body(
		cg *mut back.codegen.expressions.CodegenState,
		body front.aosoa.StmtId,
		is_naked bool
	) {
		if is_naked {
			stmt(cg, body);
			if !back.codegen.expressions.block_has_terminator(cg) {
				let _ = bind.llvm.ir.inst.br.unreach(&cg.lc.builder);
			}
			return;
		}
		cg.escaped_syms.len = 0;
		back.codegen.expressions.escape.scan.stmt(cg, body);
		let mut fn_res_slot = back.codegen.expressions.empty_ll.val();
		let mut fn_ret_bb ?*opaque = null;
		let fn_ret_u *mut middle.types.StType = middle.types.underlying(cg.current_fn_ret);
		let fn_non_void bool = !middle.types.is_ty.unit(fn_ret_u)
			&& fn_ret_u.kind != middle.types.TypeKind.Never;
		if fn_non_void {
			let ret_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
				&cg.lc.ctx,
				&cg.lc.td,
				cg.current_fn_ret
			);
			fn_res_slot = back.codegen.expressions.alloca_in_entry(
				cg,
				ret_ll,
				c"fn.ret",
				cg.current_fn_ret
			);
			fn_ret_bb = bind.llvm.core.basic_block.append(
				&cg.lc.ctx,
				cg.current_fn,
				c"fn.ret.bb"
			);
			cg.yield_slot = fn_res_slot;
			cg.yield_ty = cg.current_fn_ret;
			cg.yield_end_bb = fn_ret_bb;
			cg.yield_scope_depth = cg.scope_depth;
			cg.yield_implicit = true;
		}
		stmt(cg, body);
		if fn_non_void {
			let rbb ?*opaque = fn_ret_bb;
			if rbb != null {
				if !back.codegen.expressions.block_has_terminator(cg) {
					let _ = bind.llvm.ir.branch(&cg.lc.builder, rbb);
				}
				bind.llvm.ir.position.at_end(&cg.lc.builder, rbb);
			}
			let ret_ll bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
				&cg.lc.ctx,
				&cg.lc.td,
				cg.current_fn_ret
			);
			let rv bind.llvm.core.Value = bind.llvm.ir.load(
				&cg.lc.builder,
				ret_ll,
				fn_res_slot,
				c"retval"
			);
			return_value(cg, rv);
			cg.yield_slot = back.codegen.expressions.empty_ll.val();
			cg.yield_ty = null;
			cg.yield_end_bb = null;
			cg.yield_implicit = false;
		} else if !back.codegen.expressions.block_has_terminator(cg) {
			if fn_ret_u.kind == middle.types.TypeKind.Never {
				let _ = bind.llvm.ir.inst.br.unreach(&cg.lc.builder);
			} else {
				let _ = bind.llvm.ir.ret_void(&cg.lc.builder);
			}
		}
	}

	/// Scope lifetime helpers.
	pub mod lifetime {
		/// Emits `llvm.lifetime.end` for all scoped locals at or above `min_depth`.
		pub fn end(
			cg *mut back.codegen.expressions.CodegenState,
			min_depth u32
		) {
			if back.codegen.expressions.block_has_terminator(cg) {
				return;
			}
			let mut i = cg.locals.len;
			for i > 0 {
				i -= 1;
				if cg.locals.data[i].scope_depth < min_depth {
					break;
				}
				if cg.locals.data[i].has_lifetime {
					back.codegen.expressions.emit_lifetime(cg, true, cg.locals.data[i].ptr);
				}
			}
		}
	}

	/// Helper `tuple_pattern_bind`.
	pub fn tuple_pattern_bind(
		cg *mut back.codegen.expressions.CodegenState,
		pat front.aosoa.TuplePatternId,
		val bind.llvm.core.Value,
		ty *mut middle.types.StType
	) {
		let a *front.aosoa.AoSoAContext = cg.sema.aosoa;
		match front.aosoa.tuple_pattern.kind(a, pat) {
			.Wildcard => {}
			.Binding => {
				let bname = front.aosoa.tuple_pattern.name(a, pat);
				let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
					&cg.lc.ctx,
					&cg.lc.td,
					ty
				);
				let cname [*]mut u8 = back.codegen.expressions.cstr_from_slice(
					&cg.sema.aosoa.arena,
					bname
				);
				let ptr bind.llvm.core.Value = back.codegen.expressions.alloca_in_entry(
					cg,
					ll_ty,
					cname cast [*]u8,
					ty
				);
				back.codegen.expressions.emit_lifetime(cg, false, ptr);
				let _ = bind.llvm.ir.store(&cg.lc.builder, val, ptr);
				let slot back.codegen.expressions.LocalSlot = .{
					name = bname,
					ptr = ptr,
					st_ty = ty,
					ll_ty = ll_ty,
					scope_depth = cg.scope_depth,
					has_lifetime = true
				};
				let _ = cg.locals.push(&cg.sema.aosoa.arena, slot);
			}
			.Tuple => {
				let u *mut middle.types.StType = middle.types.underlying(ty);
				if u.kind != middle.types.TypeKind.Tuple {
					return;
				}
				let children = front.aosoa.tuple_pattern.children(a, pat);
				for let mut i usize = 0; i < (children.len cast usize) && i < u.fields.len; i += 1 {
					let ch front.aosoa.TuplePatternId = .{ raw = a.span_get(children, i) };
					if front.aosoa.tuple_pattern.kind(a, ch)
						== front.aosoa.TuplePatternKind.Wildcard {
						continue;
					}
					let phys_idx = u.tuple_log_to_phys.data[i];
					let elem_val bind.llvm.core.Value = bind.llvm.ir.extract_value(
						&cg.lc.builder,
						val,
						phys_idx,
						c"tbind"
					);
					tuple_pattern_bind(cg, ch, elem_val, u.fields.data[i]);
				}
			}
		}
	}

	/// Scope lifetime helpers.
	pub mod lifetime {
		/// Emits `llvm.lifetime.end` for all scoped locals at or above `min_depth`.
		pub fn end(
			cg *mut back.codegen.expressions.CodegenState,
			min_depth u32
		) {
			if back.codegen.expressions.block_has_terminator(cg) {
				return;
			}
			let mut i = cg.locals.len;
			for i > 0 {
				i -= 1;
				if cg.locals.data[i].scope_depth < min_depth {
					break;
				}
				if cg.locals.data[i].has_lifetime {
					back.codegen.expressions.emit_lifetime(cg, true, cg.locals.data[i].ptr);
				}
			}
		}
	}

	/// Executes `stmt` (emit stmt).
	pub fn stmt(cg *mut back.codegen.expressions.CodegenState, s front.aosoa.StmtId) {
		if s.is_null() || back.codegen.expressions.block_has_terminator(cg) {
			return;
		}
		let a *front.aosoa.AoSoAContext = cg.sema.aosoa;
		let kind = a.stmt_kind(s);
		if a.stmt_expands(s) {
			stmt(cg, a.expansion(s));
			return;
		}
		match kind {
			.Block => {
				cg.scope_depth += 1;
				let saved_yi = cg.yield_implicit;
				cg.yield_implicit = false;
				let body = a.stmt_body(s);
				let tail = a.stmt_tail_expr(s);
				for let mut i usize = 0; i < (body.len cast usize); i += 1 {
					if back.codegen.expressions.block_has_terminator(cg) {
						break;
					}
					if tail.is_null() && i + 1 == (body.len cast usize) {
						cg.yield_implicit = saved_yi;
					}
					stmt(cg, .{ raw = a.span_get(body, i) });
				}
				cg.yield_implicit = saved_yi;
				if tail.is_valid() && !back.codegen.expressions.block_has_terminator(cg) {
					let yt ?*mut middle.types.StType = cg.yield_ty;
					if cg.yield_implicit
						&& !back.codegen.expressions.is_empty_ll.val(cg.yield_slot)
						&& yt != null {
						let yv bind.llvm.core.Value = back.codegen.expressions.emit.expr(
							cg,
							tail,
							yt
						);
						if back.codegen.expressions.block_has_terminator(cg) {
							pop_scope(cg);
							return;
						}
						let _ = bind.llvm.ir.store(&cg.lc.builder, yv, cg.yield_slot);
						pop_scope(cg);
						defers_from_depth(cg, cg.yield_scope_depth + 1);
				lifetime.end(cg, cg.yield_scope_depth + 1);
						let ybb ?*opaque = cg.yield_end_bb;
						if ybb != null {
							let _ = bind.llvm.ir.branch(&cg.lc.builder, ybb);
						}
						return;
					} else {
						let _ = back.codegen.expressions.emit.expr(cg, tail, null);
					}
				}
				pop_scope(cg);
			}
			.ExprStmt => {
				let _ = back.codegen.expressions.emit.expr(cg, a.stmt_expr(s), null);
			}
			.VarDecl | .ConstDecl => {
				let vars = a.stmt_vars(s);
				for let mut i usize = 0; i < (vars.len cast usize); i += 1 {
					let v front.aosoa.VarDeclId = .{ raw = a.span_get(vars, i) };
					let vty = a.var_ty(v);
					let vinit = a.var_init(v);
					let vname []u8 = a.var_name(v);
					let pat = a.var_pattern(v);
					let inf ?*opaque = a.var_inferred_ty(v);
					let mut st_ty *mut middle.types.StType = if inf != null {
						(inf mutcast) cast *mut middle.types.StType
					} else {
						cg.sema.resolve_type(vty)
					};
					if inf == null && (vty.is_null()
						|| a.typeref_flag(vty, front.aosoa.typeref_flag.ARRAY_LEN_INFERRED)
						&& vinit.is_valid()) {
						let est ?*opaque = a.expr_sema_ty(vinit);
						if est != null {
							st_ty = (est mutcast) cast *mut middle.types.StType;
						}
					}
					if pat.is_valid() {
						if vinit.is_valid() {
							let init_val bind.llvm.core.Value = back.codegen.expressions.emit.expr(
								cg,
								vinit,
								st_ty
							);
							if back.codegen.expressions.block_has_terminator(cg) {
								break;
							}
							let coerced bind.llvm.core.Value =
								back.codegen.expressions.val_conv.coerce(
								cg,
								init_val,
								back.codegen.expressions.expr_type(cg, vinit, st_ty),
								st_ty
							);
							tuple_pattern_bind(cg, pat, coerced, st_ty);
						}
						continue;
					}
					let ll_ty bind.llvm.core.Type = back.codegen.types.to_llvm.type_of(
						&cg.lc.ctx,
						&cg.lc.td,
						st_ty
					);
					let cname = back.codegen.expressions.cstr_from_slice(
						&cg.sema.aosoa.arena,
						vname
					);
					let is_static = a.var_flag(v, front.aosoa.attr_flag.var.STATIC);
					let is_tls = a.var_flag(v, front.aosoa.attr_flag.var.THREAD_LOCAL);
					if is_static || is_tls {
						let mut gv = bind.llvm.core.add.global(&cg.lc.mod_ref, ll_ty, cname cast _);
						let init_val = emit_static_const_init(cg, vinit, st_ty, ll_ty);
						bind.llvm.core.set.initializer(&gv, init_val);
						if !a.var_flag(v, front.aosoa.attr_flag.var.MUTABLE) {
							bind.llvm.core.set.global_constant(&gv, true);
						}
						bind.llvm.core.set.linkage(&gv, .Internal);
						if is_tls {
							bind.llvm.core.set.tls.enable(&gv, true);
							bind.llvm.core.set.tls.mode(&gv, .InitialExec);
						}
						back.codegen.expressions.apply_type_align(cg, &gv, st_ty, ll_ty);
						let slot back.codegen.expressions.LocalSlot = .{
							name = vname,
							ptr = gv,
							st_ty = st_ty,
							ll_ty = ll_ty,
							scope_depth = cg.scope_depth,
							has_lifetime = false
						};
						let _ = cg.locals.push(&cg.sema.aosoa.arena, slot);
						continue;
					}
					let ptr bind.llvm.core.Value = back.codegen.expressions.alloca_in_entry(
						cg,
						ll_ty,
						cname cast [*]u8,
						st_ty
					);
					back.codegen.expressions.emit_lifetime(cg, false, ptr);
					if vinit.is_valid() {
						let init_val bind.llvm.core.Value = back.codegen.expressions.emit.expr(
							cg,
							vinit,
							st_ty
						);
						if back.codegen.expressions.block_has_terminator(cg) {
							break;
						}
						let coerced bind.llvm.core.Value = back.codegen.expressions.val_conv.coerce(
							cg,
							init_val,
							back.codegen.expressions.expr_type(cg, vinit, st_ty),
							st_ty
						);
						let _ = bind.llvm.ir.store(&cg.lc.builder, coerced, ptr);
					}
					let slot back.codegen.expressions.LocalSlot = .{
						name = vname,
						ptr = ptr,
						st_ty = st_ty,
						ll_ty = ll_ty,
						scope_depth = cg.scope_depth,
						has_lifetime = true
					};
					let _ = cg.locals.push(&cg.sema.aosoa.arena, slot);
				}
			}
			.If => {
				let cond_val bind.llvm.core.Value = back.codegen.expressions.emit.expr(
					cg,
					a.stmt_cond(s),
					cg.sema.tx.bool_t
				);
				let then_b = a.stmt_then_block(s);
				let else_b = a.stmt_else_block(s);
				let prune_then = a.stmt_flag(s, front.aosoa.stmt_flag.prune.THEN);
				let prune_else = a.stmt_flag(s, front.aosoa.stmt_flag.prune.ELSE);
				if prune_then && prune_else {
					let _ = bind.llvm.ir.inst.br.unreach(&cg.lc.builder);
					return;
				}
				if prune_then {
					if else_b.is_valid() {
						stmt(cg, else_b);
					}
					return;
				}
				if prune_else {
					stmt(cg, then_b);
					return;
				}
				let then_bb *opaque = bind.llvm.core.basic_block.append(
					&cg.lc.ctx,
					cg.current_fn,
					c"if.then"
				);
				let else_bb ?*opaque = if else_b.is_valid() {
					bind.llvm.core.basic_block.append(&cg.lc.ctx, cg.current_fn, c"if.else")
						cast ?*opaque
				} else {
					null
				};
				let merge_bb *opaque = bind.llvm.core.basic_block.append(
					&cg.lc.ctx,
					cg.current_fn,
					c"if.end"
				);

				let br = bind.llvm.ir.cond_branch(
					&cg.lc.builder,
					cond_val,
					then_bb,
					if else_bb != null { else_bb } else { merge_bb }
				);
				let then_cold = branch_ends_in_trap(a, then_b);
				let else_cold = else_b.is_valid() && branch_ends_in_trap(a, else_b);
				if then_cold && !else_cold {
					back.codegen.expressions.emit_util.mark_cold_branch(cg, br, true);
				} else if !then_cold && else_cold {
					back.codegen.expressions.emit_util.mark_cold_branch(cg, br, false);
				}

				bind.llvm.ir.position.at_end(&cg.lc.builder, then_bb);
				stmt(cg, then_b);
				if !back.codegen.expressions.block_has_terminator(cg) {
					let _ = bind.llvm.ir.branch(&cg.lc.builder, merge_bb);
				}

				if else_bb != null {
					bind.llvm.ir.position.at_end(&cg.lc.builder, else_bb);
					stmt(cg, else_b);
					if !back.codegen.expressions.block_has_terminator(cg) {
						let _ = bind.llvm.ir.branch(&cg.lc.builder, merge_bb);
					}
				}

				bind.llvm.ir.position.at_end(&cg.lc.builder, merge_bb);
			}
			.For => {
				cg.scope_depth += 1;
				let finits = a.stmt_for_inits(s);
				let fcond = a.stmt_for_cond(s);
				let fsteps = a.stmt_for_steps(s);
				let lbody = a.stmt_loop_body(s);
				for let mut i usize = 0; i < (finits.len cast usize); i += 1 {
					stmt(cg, .{ raw = a.span_get(finits, i) });
				}
				let cond_bb *opaque = bind.llvm.core.basic_block.append(
					&cg.lc.ctx,
					cg.current_fn,
					c"for.cond"
				);
				let body_bb *opaque = bind.llvm.core.basic_block.append(
					&cg.lc.ctx,
					cg.current_fn,
					c"for.body"
				);
				let step_bb *opaque = bind.llvm.core.basic_block.append(
					&cg.lc.ctx,
					cg.current_fn,
					c"for.step"
				);
				let exit_bb *opaque = bind.llvm.core.basic_block.append(
					&cg.lc.ctx,
					cg.current_fn,
					c"for.end"
				);

				let _ = bind.llvm.ir.branch(&cg.lc.builder, cond_bb);
				bind.llvm.ir.position.at_end(&cg.lc.builder, cond_bb);
				if fcond.is_valid() {
					let cv bind.llvm.core.Value = back.codegen.expressions.emit.expr(
						cg,
						fcond,
						cg.sema.tx.bool_t
					);
					let _ = bind.llvm.ir.cond_branch(&cg.lc.builder, cv, body_bb, exit_bb);
				} else {
					let _ = bind.llvm.ir.branch(&cg.lc.builder, body_bb);
				}

				let lt back.codegen.expressions.LoopTarget = .{
					break_bb = exit_bb,
					continue_bb = step_bb,
					scope_depth = cg.scope_depth
				};
				let _ = cg.loop_stack.push(&cg.sema.aosoa.arena, lt);

				bind.llvm.ir.position.at_end(&cg.lc.builder, body_bb);
				stmt(cg, lbody);
				if !back.codegen.expressions.block_has_terminator(cg) {
					let _ = bind.llvm.ir.branch(&cg.lc.builder, step_bb);
				}

				bind.llvm.ir.position.at_end(&cg.lc.builder, step_bb);
				for let mut i usize = 0; i < (fsteps.len cast usize); i += 1 {
					let _ = back.codegen.expressions.emit.expr(
						cg,
						.{ raw = a.span_get(fsteps, i) },
						null
					);
				}
				let _ = bind.llvm.ir.branch(&cg.lc.builder, cond_bb);

				cg.loop_stack.len -= 1;
				bind.llvm.ir.position.at_end(&cg.lc.builder, exit_bb);
				pop_scope(cg);
			}
			.Match => {
				let scr = a.stmt_scrutinee(s);
				let scr_ty *mut middle.types.StType = back.codegen.expressions.expr_type(
					cg,
					scr,
					null
				);
				let scr_u *mut middle.types.StType = middle.types.underlying(scr_ty);
				let scr_is_ptr = scr_u.kind == middle.types.TypeKind.Pointer;
				let scr_is_mut = scr_is_ptr && scr_u.is_mutable;
				let enum_u *mut middle.types.StType = if scr_is_ptr {
					middle.types.underlying(scr_u.base_type())
				} else {
					scr_u
				};
				let scr_val bind.llvm.core.Value = back.codegen.expressions.emit.expr(
					cg,
					scr,
					scr_ty
				);
				let is_tagged bool = enum_u.kind == middle.types.TypeKind.Enum
					&& enum_u.is_tagged_enum;
				let mut scr_ll_ty = back.codegen.expressions.empty_ll.ty();
				let mut scr_ptr = back.codegen.expressions.empty_ll.val();
				let mut scr_tag = scr_val;
				let mut tag_ll = back.codegen.expressions.empty_ll.ty();
				if is_tagged {
					scr_ll_ty = back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, enum_u);
					tag_ll = if enum_u.base_type() != cg.sema.tx.unit_t {
						back.codegen.types.to_llvm.type_of(
							&cg.lc.ctx,
							&cg.lc.td,
							enum_u.base_type()
						)
					} else {
						bind.llvm.core.type.int32(&cg.lc.ctx)
					};
					if scr_is_ptr {
						scr_ptr = scr_val;
					} else {
						scr_ptr = back.codegen.expressions.alloca_in_entry(
							cg,
							scr_ll_ty,
							c"mscr",
							enum_u
						);
						let _ = bind.llvm.ir.store(&cg.lc.builder, scr_val, scr_ptr);
					}
					scr_tag = back.codegen.expressions.emit.tagged_enum_tag(
						cg,
						enum_u,
						scr_ll_ty,
						scr_ptr,
						scr_val,
						scr_is_ptr,
						tag_ll
					);
				}
				let merge_bb *opaque = bind.llvm.core.basic_block.append(
					&cg.lc.ctx,
					cg.current_fn,
					c"match.end"
				);
				let can_switch bool = !is_tagged
					&& (scr_u.kind == middle.types.TypeKind.UInt || scr_u.kind
					== middle.types.TypeKind.SInt
					|| scr_u.kind == middle.types.TypeKind.Bool || scr_u.kind
					== middle.types.TypeKind.Enum);
				let arms = a.stmt_arms(s);
				if can_switch {
					let mut default_idx isize = -1;
					let mut num_cases u32 = 0;
					for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
						let arm front.aosoa.MatchArmId = .{ raw = a.span_get(arms, i) };
						let pats = a.match_arm_patterns(arm);
						let mut is_wild = false;
						for let mut j usize = 0; j < (pats.len cast usize); j += 1 {
							let pat front.aosoa.MatchPatternId = .{ raw = a.span_get(pats, j) };
							if a.match_pat_kind(pat) == front.aosoa.MatchPatternKind.Wildcard {
								is_wild = true;
								break;
							}
						}
						if is_wild && default_idx < 0 {
							default_idx = i cast isize;
						} else {
							num_cases += pats.len;
						}
					}
					let default_bb *opaque = bind.llvm.core.basic_block.append(
						&cg.lc.ctx, cg.current_fn, if default_idx >= 0 {
							c"match.default"
						} else {
							c"match.unreach"
						}
					);
					let sw bind.llvm.core.Value = bind.llvm.ir.inst.br.switch_to(
						&cg.lc.builder,
						scr_val,
						default_bb,
						num_cases
					);
					for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
						let arm front.aosoa.MatchArmId = .{ raw = a.span_get(arms, i) };
						let arm_body = a.match_arm_body(arm);
						let arm_pruned = arm_body.is_valid()
							&& a.stmt_flag(arm_body, front.aosoa.stmt_flag.prune.SELF);
						if arm_pruned && (i cast isize != default_idx) {
							continue;
						}
						let pats = a.match_arm_patterns(arm);
						let arm_bb *opaque = if (i cast isize == default_idx) {
							default_bb
						} else {
							bind.llvm.core.basic_block.append(
								&cg.lc.ctx,
								cg.current_fn,
								c"match.arm"
							)
						};
						if i cast isize != default_idx {
							for let mut j usize = 0; j < (pats.len cast usize); j += 1 {
								let pat front.aosoa.MatchPatternId = .{ raw = a.span_get(pats, j) };
								let pe = a.match_pat_expr(pat);
								if pe.is_valid() {
									let pv bind.llvm.core.Value =
										back.codegen.expressions.emit.expr(
										cg,
										pe,
										scr_ty
									);
									bind.llvm.ir.add.case(sw, pv, arm_bb);
								}
							}
						}
						let cur_bb ?*opaque = bind.llvm.ir.insert.block(&cg.lc.builder);
						if cur_bb == null {
							return;
						}
						bind.llvm.ir.position.at_end(&cg.lc.builder, arm_bb);
						if arm_pruned {
							let _ = bind.llvm.ir.inst.br.unreach(&cg.lc.builder);
						} else {
							stmt(cg, arm_body);
							if !back.codegen.expressions.block_has_terminator(cg) {
								let _ = bind.llvm.ir.branch(&cg.lc.builder, merge_bb);
							}
						}
						bind.llvm.ir.position.at_end(&cg.lc.builder, cur_bb);
					}
					if default_idx < 0 {
						bind.llvm.ir.position.at_end(&cg.lc.builder, default_bb);
						let _ = bind.llvm.ir.inst.br.unreach(&cg.lc.builder);
					}
					bind.llvm.ir.position.at_end(&cg.lc.builder, merge_bb);
					return;
				}
				for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
					let arm front.aosoa.MatchArmId = .{ raw = a.span_get(arms, i) };
					let arm_body = a.match_arm_body(arm);
					if arm_body.is_valid()
						&& a.stmt_flag(arm_body, front.aosoa.stmt_flag.prune.SELF) {
						continue;
					}
					let pats = a.match_arm_patterns(arm);
					let arm_bb *opaque = bind.llvm.core.basic_block.append(
						&cg.lc.ctx,
						cg.current_fn,
						c"match.arm"
					);
					let next_bb *opaque = bind.llvm.core.basic_block.append(
						&cg.lc.ctx,
						cg.current_fn,
						c"match.next"
					);
					let mut has_wildcard = false;
					let mut cond_val = back.codegen.expressions.empty_ll.val();
					let mut matched_vidx isize = -1;
					for let mut j usize = 0; j < (pats.len cast usize); j += 1 {
						let pat front.aosoa.MatchPatternId = .{ raw = a.span_get(pats, j) };
						let pk = a.match_pat_kind(pat);
						if pk == front.aosoa.MatchPatternKind.Wildcard {
							has_wildcard = true;
							break;
						}
						let pe = a.match_pat_expr(pat);
						if is_tagged && pe.is_valid()
							&& (pk == front.aosoa.MatchPatternKind.Variant || a.expr_kind(pe)
							== front.aosoa.ExprKind.EnumMember) {
							let vidx = middle.types.field_index(enum_u, a.expr_member(pe));
							if vidx >= 0 {
								matched_vidx = vidx;
								let tv bind.llvm.core.Value = bind.llvm.core.constant.integer(
									tag_ll,
									enum_u.enum_values.data[vidx cast usize],
									false
								);
								let cmp bind.llvm.core.Value = bind.llvm.ir.compare.integer(
									&cg.lc.builder,
									bind.llvm.IntPredicate.Equal,
									scr_tag,
									tv,
									c"mcmp"
								);
								cond_val = if back.codegen.expressions.is_empty_ll.val(cond_val) {
									cmp
								} else {
									bind.llvm.ir.bit.bor(&cg.lc.builder, cond_val, cmp, c"mor")
								};
							}
						} else if pe.is_valid() {
							let pv bind.llvm.core.Value = back.codegen.expressions.emit.expr(
								cg,
								pe,
								scr_ty
							);
							let cmp bind.llvm.core.Value = bind.llvm.ir.compare.integer(
								&cg.lc.builder,
								bind.llvm.IntPredicate.Equal,
								scr_val,
								pv,
								c"mcmp"
							);
							cond_val = if back.codegen.expressions.is_empty_ll.val(cond_val) {
								cmp
							} else {
								bind.llvm.ir.bit.bor(&cg.lc.builder, cond_val, cmp, c"mor")
							};
						}
					}
					if has_wildcard {
						let _ = bind.llvm.ir.branch(&cg.lc.builder, arm_bb);
					} else {
						if back.codegen.expressions.is_empty_ll.val(cond_val) {
							cond_val = bind.llvm.core.constant.integer(
								bind.llvm.core.type.int1(&cg.lc.ctx),
								0,
								false
							);
						}
						let _ = bind.llvm.ir.cond_branch(&cg.lc.builder, cond_val, arm_bb, next_bb);
					}
					bind.llvm.ir.position.at_end(&cg.lc.builder, arm_bb);
					let prev_locals = cg.locals.len;
					cg.scope_depth += 1;
					if is_tagged && matched_vidx >= 0 && (matched_vidx cast usize)
						< enum_u.enum_variants.len && pats.len > 0 {
						let pat0 front.aosoa.MatchPatternId = .{ raw = a.span_get(pats, 0) };
						let bindings = a.match_pat_bindings(pat0);
						let vi middle.types.EnumVariantInfo =
							enum_u.enum_variants.data[matched_vidx cast usize];
						if bindings.len > 0 && vi.field_types.len > 0 {
							let ptr_bytes usize =
								bind.llvm.target.data.pointer_size(&cg.lc.td) cast usize;
							let ni middle.types.EnumNicheInfo = middle.types.enum_layout.niche_info(
								enum_u,
								ptr_bytes
							);
							let pay_st bind.llvm.core.Type =
								back.codegen.types.tagged_enum_payload_struct(
									&cg.lc.ctx,
									&cg.lc.td,
									&vi
								);
							let pay_ptr bind.llvm.core.Value = if ni.is_niche_packed {
								scr_ptr
							} else {
								bind.llvm.ir.struct_gep(
									&cg.lc.builder,
									scr_ll_ty,
									scr_ptr,
									1,
									c"mpay"
								)
							};
							for let mut k usize = 0; k < (bindings.len cast usize); k += 1 {
								let b front.aosoa.MatchBindingId =
									.{ raw = a.span_get(bindings, k) };
								let bname []u8 = a.match_bind_name(b);
								let bfield []u8 = a.match_bind_field(b);
								let mut fidx = k;
								if bfield.len > 0 {
									for let mut fi usize = 0; fi < vi.field_names.len; fi += 1 {
										if std.str.eq(vi.field_names.data[fi], bfield) {
											fidx = fi;
											break;
										}
									}
								}
								if !std.str.eq(bname, "_") && fidx < vi.field_types.len {
									let fty *mut middle.types.StType = vi.field_types.data[fidx];
									let fptr bind.llvm.core.Value = bind.llvm.ir.struct_gep(
										&cg.lc.builder,
										pay_st,
										pay_ptr,
										fidx cast u32,
										c"mfld"
									);
									let bind_ty *mut middle.types.StType = if scr_is_ptr {
										cg.sema.tx.pointer(fty, scr_is_mut, false)
									} else {
										fty
									};
									let bind_ll bind.llvm.core.Type =
										back.codegen.types.to_llvm.type_of(
										&cg.lc.ctx,
										&cg.lc.td,
										bind_ty
									);
									let cname [*]mut u8 = back.codegen.expressions.cstr_from_slice(
										&cg.sema.aosoa.arena,
										bname
									);
									let slot_ptr bind.llvm.core.Value =
										back.codegen.expressions.alloca_in_entry(
											cg,
											bind_ll,
											cname cast [*]u8,
											bind_ty
										);
									back.codegen.expressions.emit_lifetime(cg, false, slot_ptr);
									if scr_is_ptr {
										let _ = bind.llvm.ir.store(&cg.lc.builder, fptr, slot_ptr);
									} else {
										let fval bind.llvm.core.Value = bind.llvm.ir.load(
											&cg.lc.builder,
											bind_ll,
											fptr,
											c"mld"
										);
										let _ = bind.llvm.ir.store(&cg.lc.builder, fval, slot_ptr);
									}
									let ls back.codegen.expressions.LocalSlot = .{
										name = bname,
										ptr = slot_ptr,
										st_ty = bind_ty,
										ll_ty = bind_ll,
										scope_depth = cg.scope_depth,
										has_lifetime = true
									};
									let _ = cg.locals.push(&cg.sema.aosoa.arena, ls);
								}
							}
						}
					}
					stmt(cg, a.match_arm_body(arm));
					cg.locals.len = prev_locals;
					cg.scope_depth -= 1;
					if !back.codegen.expressions.block_has_terminator(cg) {
						let _ = bind.llvm.ir.branch(&cg.lc.builder, merge_bb);
					}
					bind.llvm.ir.position.at_end(&cg.lc.builder, next_bb);
				}
				if !back.codegen.expressions.block_has_terminator(cg) {
					let _ = bind.llvm.ir.branch(&cg.lc.builder, merge_bb);
				}
				bind.llvm.ir.position.at_end(&cg.lc.builder, merge_bb);
			}
			.Return => {
				let rv = a.stmt_ret_val(s);
				let mut ret_val = back.codegen.expressions.empty_ll.val();
				let ret_u *mut middle.types.StType =
					middle.types.underlying(cg.current_fn_ret);
				let has_ret bool = rv.is_valid()
					&& !middle.types.is_ty.unit(ret_u)
					&& ret_u.kind != middle.types.TypeKind.Never;
				if has_ret {
					ret_val = back.codegen.expressions.emit.expr(cg, rv, cg.current_fn_ret);
					if back.codegen.expressions.block_has_terminator(cg) {
						return;
					}
				} else if rv.is_valid() {
					let _ = back.codegen.expressions.emit.expr(cg, rv, cg.current_fn_ret);
					if back.codegen.expressions.block_has_terminator(cg) {
						return;
					}
				}
				defers_from_depth(cg, 0);
				lifetime.end(cg, 0);
				if has_ret {
					return_value(cg, ret_val);
				} else {
					let _ = bind.llvm.ir.ret_void(&cg.lc.builder);
				}
			}
			.Yield => {
				let yv = a.stmt_ret_val(s);
				let yt ?*mut middle.types.StType = cg.yield_ty;
				let mut yield_val = back.codegen.expressions.empty_ll.val();
				let has_yield bool = yv.is_valid()
					&& !back.codegen.expressions.is_empty_ll.val(cg.yield_slot)
					&& yt != null
					&& !middle.types.is_ty.unit(yt)
					&& middle.types.underlying(yt).kind != middle.types.TypeKind.Never;
				if has_yield {
					yield_val = back.codegen.expressions.emit.expr(cg, yv, yt);
					if back.codegen.expressions.block_has_terminator(cg) {
						return;
					}
				}
				defers_from_depth(cg, cg.yield_scope_depth + 1);
				lifetime.end(cg, cg.yield_scope_depth + 1);
				if back.codegen.expressions.block_has_terminator(cg) {
					return;
				}
				if has_yield {
					let _ = bind.llvm.ir.store(&cg.lc.builder, yield_val, cg.yield_slot);
				}
				let ybb ?*opaque = cg.yield_end_bb;
				if ybb != null {
					let _ = bind.llvm.ir.branch(&cg.lc.builder, ybb);
				}
			}
			.Break => {
				if cg.loop_stack.len > 0 {
					let lt back.codegen.expressions.LoopTarget =
						cg.loop_stack.data[cg.loop_stack.len - 1];
					defers_from_depth(cg, lt.scope_depth);
					lifetime.end(cg, lt.scope_depth);
					let _ = bind.llvm.ir.branch(&cg.lc.builder, lt.break_bb);
				}
			}
			.Continue => {
				if cg.loop_stack.len > 0 {
					let lt back.codegen.expressions.LoopTarget =
						cg.loop_stack.data[cg.loop_stack.len - 1];
					defers_from_depth(cg, lt.scope_depth + 1);
					lifetime.end(cg, lt.scope_depth + 1);
					let _ = bind.llvm.ir.branch(&cg.lc.builder, lt.continue_bb);
				}
			}
			.Unreachable => {
				let _ = bind.llvm.ir.inst.br.unreach(&cg.lc.builder);
			}
			.Defer => {
				let de back.codegen.expressions.DeferEntry = .{
					stmt = a.stmt_defer_body(s),
					scope_depth = cg.scope_depth
				};
				let _ = cg.defers.push(&cg.sema.aosoa.arena, de);
			}
			.Asm => {
				let mut ccap usize = 256;
				let mut cbuf [*]mut u8 = front.aosoa.arena_mem.alloc(
					&cg.sema.aosoa.arena,
					ccap
				) cast [*]mut u8;
				let mut clen usize = 0;
				let mut first = true;

				let asm_outs = a.stmt_asm_outputs(s);
				let asm_ins = a.stmt_asm_inputs(s);
				let asm_clobs = a.stmt_asm_clobbers(s);
				let out_n = asm_outs.len cast usize;
				let in_n = asm_ins.len cast usize;
				let mut ret_ll = bind.llvm.core.type.void_type(&cg.lc.ctx);
				if out_n == 1 {
					let ao0 front.aosoa.AsmOperandId = .{ raw = a.span_get(asm_outs, 0) };
					let op0 = a.asm_op_expr(ao0);
					let mut oty *mut middle.types.StType = cg.sema.tx.unit_t;
					let _ = back.codegen.expressions.lvalue.emit(cg, op0, &oty);
					if oty == cg.sema.tx.unit_t {
						oty = back.codegen.expressions.expr_type(
							cg,
							op0,
							cg.sema.tx.usize_t
						);
					}
					ret_ll = back.codegen.types.to_llvm.type_of(&cg.lc.ctx, &cg.lc.td, oty);
				} else if out_n > 1 {
					let raw *mut u8 = front.aosoa.arena_mem.alloc(
						&cg.sema.aosoa.arena,
						out_n * @of.size(usize)
					);
					let oelems [*]mut *opaque = raw cast [*]mut *opaque;
						for let mut i usize = 0; i < out_n; i += 1 {
							let aoi front.aosoa.AsmOperandId = .{ raw = a.span_get(asm_outs, i) };
							let oty *mut middle.types.StType = back.codegen.expressions.expr_type(
								cg,
								a.asm_op_expr(aoi),
								cg.sema.tx.usize_t
							);
							oelems[i] = back.codegen.types.to_llvm.type_of(
								&cg.lc.ctx,
								&cg.lc.td,
								oty
							).handle;
						}
					ret_ll = bind.llvm.core.type.st.make(
						&cg.lc.ctx,
						oelems cast *mut *opaque,
						out_n cast u32,
						false
					);
				}

				for let mut i usize = 0; i < out_n; i += 1 {
					if !first {
						append.str_buf(&cg.sema.aosoa.arena, &cbuf, &clen, &ccap, ",");
					}
					first = false;
					let aoi front.aosoa.AsmOperandId = .{ raw = a.span_get(asm_outs, i) };
					append.asm_constraint(
						&cg.sema.aosoa.arena,
						&cbuf,
						&clen,
						&ccap,
						a.asm_op_constraint(aoi)
					);
				}
				for let mut i usize = 0; i < in_n; i += 1 {
					if !first {
						append.str_buf(&cg.sema.aosoa.arena, &cbuf, &clen, &ccap, ",");
					}
					first = false;
					let aii front.aosoa.AsmOperandId = .{ raw = a.span_get(asm_ins, i) };
					append.asm_constraint(
						&cg.sema.aosoa.arena,
						&cbuf,
						&clen,
						&ccap,
						a.asm_op_constraint(aii)
					);
				}
				for let mut i usize = 0; i < (asm_clobs.len cast usize); i += 1 {
					if !first {
						append.str_buf(&cg.sema.aosoa.arena, &cbuf, &clen, &ccap, ",");
					}
					first = false;
					append.str_buf(&cg.sema.aosoa.arena, &cbuf, &clen, &ccap, "~{");
					append.str_buf(
						&cg.sema.aosoa.arena,
						&cbuf,
						&clen,
						&ccap,
						a.str(.{ raw = a.span_get(asm_clobs, i) })
					);
					append.str_buf(&cg.sema.aosoa.arena, &cbuf, &clen, &ccap, "}");
				}
				cbuf[clen] = 0;

				let mut arg_ptrs_buf [1]*opaque;
				let mut fn_ll bind.llvm.core.Type = bind.llvm.core.type.function(
					ret_ll,
					&arg_ptrs_buf[0],
					0,
					false
				);
				let mut arg_ptrs [*]mut *opaque = (&arg_ptrs_buf[0]) cast [*]mut *opaque;
				if in_n > 0 {
					let p1 *mut u8 = front.aosoa.arena_mem.alloc(
						&cg.sema.aosoa.arena,
						in_n * @of.size(usize)
					);
					let p2 *mut u8 = front.aosoa.arena_mem.alloc(
						&cg.sema.aosoa.arena,
						in_n * @of.size(usize)
					);
					let ptypes [*]mut *opaque = p1 cast [*]mut *opaque;
					arg_ptrs = p2 cast [*]mut *opaque;
					for let mut i usize = 0; i < in_n; i += 1 {
						let aii front.aosoa.AsmOperandId = .{
							raw = a.span_get(asm_ins, i)
						};
						let opi = a.asm_op_expr(aii);
						let ity *mut middle.types.StType =
							back.codegen.expressions.expr_type(
								cg,
								opi,
								cg.sema.tx.usize_t
							);
						let iv bind.llvm.core.Value =
							back.codegen.expressions.emit.expr(
								cg,
								opi,
								ity
							);
						arg_ptrs[i] = iv.handle;
						ptypes[i] = bind.llvm.core.type_of(&iv).handle;
					}
					fn_ll = bind.llvm.core.type.function(
						ret_ll,
						ptypes cast *mut *opaque,
						in_n cast u32,
						false
					);
				}

				let asm_code []u8 = a.stmt_asm_code(s);
				let asm_val bind.llvm.core.Value = bind.llvm.core.inline_asm(
					fn_ll,
					asm_code.ptr,
					asm_code.len,
					cbuf,
					clen,
					a.stmt_flag(s, front.aosoa.stmt_flag.ASM_VOLATILE),
					false,
					0,
					false
				);
				let res bind.llvm.core.Value = bind.llvm.ir.call(
					&cg.lc.builder,
					fn_ll,
					asm_val,
					arg_ptrs cast *mut *opaque,
					in_n cast u32,
					if out_n > 0 { c"asm" } else { c"" }
				);

				if out_n == 1 {
					let ao0 front.aosoa.AsmOperandId = .{ raw = a.span_get(asm_outs, 0) };
					let mut dummy_ty *mut middle.types.StType = cg.sema.tx.unit_t;
					let lptr bind.llvm.core.Value = back.codegen.expressions.lvalue.emit(
						cg,
						a.asm_op_expr(ao0),
						&dummy_ty
					);
					if !back.codegen.expressions.is_empty_ll.val(lptr) {
						let st = bind.llvm.ir.store(&cg.lc.builder, res, lptr);
						back.codegen.expressions.apply_access_attrs(cg, a.asm_op_expr(ao0), st);
					}
				} else if out_n > 1 {
					for let mut i usize = 0; i < out_n; i += 1 {
						let aoi front.aosoa.AsmOperandId = .{ raw = a.span_get(asm_outs, i) };
						let mut dummy_ty *mut middle.types.StType = cg.sema.tx.unit_t;
						let lptr bind.llvm.core.Value = back.codegen.expressions.lvalue.emit(
							cg,
							a.asm_op_expr(aoi),
							&dummy_ty
						);
						if !back.codegen.expressions.is_empty_ll.val(lptr) {
							let ev bind.llvm.core.Value = bind.llvm.ir.extract_value(
								&cg.lc.builder,
								res,
								i cast u32,
								c"asmout"
							);
							let st = bind.llvm.ir.store(&cg.lc.builder, ev, lptr);
							back.codegen.expressions.apply_access_attrs(cg, a.asm_op_expr(aoi), st);
						}
					}
				}
			}
			_ => {}
		}
	}

	/// Scope lifetime helpers.
	pub mod lifetime {
		/// Emits `llvm.lifetime.end` for all scoped locals at or above `min_depth`.
		pub fn end(
			cg *mut back.codegen.expressions.CodegenState,
			min_depth u32
		) {
			if back.codegen.expressions.block_has_terminator(cg) {
				return;
			}
			let mut i = cg.locals.len;
			for i > 0 {
				i -= 1;
				if cg.locals.data[i].scope_depth < min_depth {
					break;
				}
				if cg.locals.data[i].has_lifetime {
					back.codegen.expressions.emit_lifetime(cg, true, cg.locals.data[i].ptr);
				}
			}
		}
	}
}

fn branch_ends_in_trap(a *front.aosoa.AoSoAContext, s front.aosoa.StmtId) bool {
	if s.is_null() {
		return false;
	}
	let sk = a.stmt_kind(s);
	if sk == .Unreachable {
		return true;
	}
	if sk == .ExprStmt {
		let e = a.stmt_expr(s);
		return e.is_valid() && a.expr_kind(e) == front.aosoa.ExprKind.RtTrap;
	}
	if sk == .Block {
		let tail = a.stmt_tail_expr(s);
		if tail.is_valid() && a.expr_kind(tail) == front.aosoa.ExprKind.RtTrap {
			return true;
		}
		let body = a.stmt_body(s);
		if body.len > 0 {
			let last front.aosoa.StmtId = .{ raw = a.span_get(body, (body.len - 1) cast usize) };
			return branch_ends_in_trap(a, last);
		}
	}
	false
}

fn pop_scope(cg *mut back.codegen.expressions.CodegenState) {
	emit.defers_from_depth(cg, cg.scope_depth);
	emit.lifetime.end(cg, cg.scope_depth);
	for cg.defers.len > 0 && cg.defers.data[cg.defers.len - 1].scope_depth >= cg.scope_depth {
		cg.defers.len -= 1;
	}
	for cg.locals.len > 0 && cg.locals.data[cg.locals.len - 1].scope_depth >= cg.scope_depth {
		cg.locals.len -= 1;
	}
	if cg.scope_depth > 0 {
		cg.scope_depth -= 1;
	}
}

// Emits a return using the current function's LLVM ABI.
