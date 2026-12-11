mod front.aosoa;
import "front/log.sl";
import "front/token.sl";

/// AST node cloning helpers.
pub mod clone {
	/// Generic argument cloning.
	pub mod generic {
		/// Deep-clones a `GenericArgId` inside `ctx`.
		pub fn arg(ctx *mut AoSoAContext, id GenericArgId) GenericArgId {
			if id.is_null() {
				return null_id.generic.ARG;
			}
			let ty = typeref(ctx, ctx.garg_ty(id));
			let val = expr(ctx, ctx.garg_value(id));
			ctx.alloc_generic_arg(ctx.garg_kind(id), ty, val, ctx.garg_loc(id))
		}
	}

	/// Span cloning helpers.
	pub mod span {
		pub fn generic_args(ctx *mut AoSoAContext, sp SpanU32) SpanU32 {
			if sp.len == 0 {
				return EMPTY_SPAN;
			}
			let mut buf ValList<u32>;
			buf.init();
			for let mut i usize = 0; i < (sp.len cast usize); i += 1 {
				let cloned GenericArgId = generic.arg(ctx, .{ raw = ctx.span_get(sp, i) });
				let _ = buf.push(&ctx.arena, cloned.raw);
			}
			if buf.len == 0 {
				return EMPTY_SPAN;
			}
			ctx.push_u32_span(buf.data[0..buf.len])
		}

		pub fn exprs(ctx *mut AoSoAContext, sp SpanU32) SpanU32 {
			let start = ctx.u32_pool.alloc_span(&ctx.arena, sp.len);
			for let mut i u32 = 0; i < sp.len; i += 1 {
				let cloned ExprId = expr(ctx, .{ raw = ctx.u32_pool.get(sp.start + i) });
				ctx.u32_pool.set(start + i, cloned.raw);
			}
			.{ start = start, len = sp.len }
		}

		pub fn stmts(ctx *mut AoSoAContext, sp SpanU32) SpanU32 {
			let start = ctx.u32_pool.alloc_span(&ctx.arena, sp.len);
			for let mut i u32 = 0; i < sp.len; i += 1 {
				let cloned StmtId = stmt(ctx, .{ raw = ctx.u32_pool.get(sp.start + i) });
				ctx.u32_pool.set(start + i, cloned.raw);
			}
			.{ start = start, len = sp.len }
		}
	}

	/// Deep-clones a `TypeRefId` inside `ctx`.
	pub fn typeref(ctx *mut AoSoAContext, id TypeRefId) TypeRefId {
		if id.is_null() {
			return null_id.TYPEREF;
		}
		let k = ctx.typeref_kind(id);
		let c = ctx.alloc_typeref(k, ctx.typeref_loc(id));
		if c.is_null() {
			return null_id.TYPEREF;
		}
		let flags u8 = ctx.typerefs.chunk(id.raw).flags[(id.raw & chunk.LANE_MASK) cast usize];
		ctx.typerefs.chunk_mut(c.raw).flags[(c.raw & chunk.LANE_MASK) cast usize] = flags;
		if k == TypeRefKind.Named {
			ctx.set_typeref_name(c, ctx.typeref_name(id));
			let s []u8 = ctx.typeref_single(id);
			if s.len > 0 {
				ctx.set_typeref_single(c, s);
			}
			let path = ctx.typeref_path(id);
			if path.len > 0 {
				let cloned_path = ctx.u32_pool.alloc_span(&ctx.arena, path.len);
				for let mut i u32 = 0; i < path.len; i += 1 {
					ctx.u32_pool.set(cloned_path + i, ctx.u32_pool.get(path.start + i));
				}
				ctx.set_typeref_path(c, .{ start = cloned_path, len = path.len });
			}
			let gargs = ctx.typeref_generic_args(id);
			if gargs.len > 0 {
				ctx.set_typeref_generic_args(c, span.generic_args(ctx, gargs));
			}
		} else if k == TypeRefKind.Pointer || k == TypeRefKind.Slice {
			ctx.set_typeref_base(c, typeref(ctx, ctx.typeref_base(id)));
		} else if k == TypeRefKind.Array {
			ctx.set_typeref_base(c, typeref(ctx, ctx.typeref_base(id)));
			ctx.set_typeref_array_len(c, ctx.typeref_array_len(id));
			ctx.set_typeref_array_len_expr(c, expr(ctx, ctx.typeref_array_len_expr(id)));
		} else if k == TypeRefKind.Function {
			let params = ctx.typeref_fn_params(id);
			if params.len > 0 {
				let mut pbuf ValList<u32>;
				pbuf.init();
				for let mut i usize = 0; i < (params.len cast usize); i += 1 {
					let _ = pbuf.push(
						&ctx.arena,
						typeref(ctx, .{ raw = ctx.span_get(params, i) }).raw
					);
				}
				ctx.set_typeref_fn_params(c, ctx.push_u32_span(pbuf.data[0..pbuf.len]));
			}
			ctx.set_typeref_fn_ret(c, typeref(ctx, ctx.typeref_fn_ret(id)));
		} else if k == TypeRefKind.Tuple {
			let elems = ctx.typeref_tuple_elems(id);
			if elems.len > 0 {
				let mut ebuf ValList<u32>;
				ebuf.init();
				for let mut i usize = 0; i < (elems.len cast usize); i += 1 {
					let _ = ebuf.push(
						&ctx.arena,
						typeref(ctx, .{ raw = ctx.span_get(elems, i) }).raw
					);
				}
				ctx.set_typeref_tuple_elems(c, ctx.push_u32_span(ebuf.data[0..ebuf.len]));
			}
		} else if k == TypeRefKind.TypeOf {
			ctx.set_typeref_typeof_expr(c, expr(ctx, ctx.typeref_typeof_expr(id)));
		} else if k == TypeRefKind.SizedPrim {
			ctx.set_typeref_base(c, ctx.typeref_base(id));
			ctx.set_typeref_typeof_expr(c, expr(ctx, ctx.typeref_typeof_expr(id)));
		}
		c
	}

	/// Deep-clones an `ExprId` inside `ctx`.
	pub fn expr(ctx *mut AoSoAContext, id ExprId) ExprId {
		if id.is_null() {
			return null_id.EXPR;
		}
		let k = ctx.expr_kind(id);
		let c = ctx.alloc_expr(k, ctx.expr_loc(id));
		if c.is_null() {
			return null_id.EXPR;
		}
		let flags u32 = ctx.exprs.chunk(id.raw).flags[(id.raw & chunk.LANE_MASK) cast usize];
		ctx.exprs.chunk_mut(c.raw).flags[(c.raw & chunk.LANE_MASK) cast usize] = flags;
		ctx.set_expr_span(c, ctx.expr_span(id));
		ctx.set_expr_op(c, ctx.expr_op(id));
		ctx.set_expr_op_variant(c, ctx.expr_op_variant(id));

		match k {
			.IntLit => ctx.set_expr_int_val(c, ctx.expr_int_val(id)),
			.FloatLit => {
				ctx.set_expr_str_val(c, ctx.expr_str_val(id));
				ctx.set_expr_flt_val(c, ctx.expr_flt_val(id));
			}
			.StringLit => ctx.set_expr_str_val(c, ctx.expr_str_val(id)),
			.CharLit => ctx.set_expr_char_val(c, ctx.expr_char_val(id)),
			.BoolLit => ctx.set_expr_bool_val(c, ctx.expr_bool_val(id)),
			.Ident => {
				let path = ctx.expr_path(id);
				if path.len > 0 {
					let start = ctx.u32_pool.alloc_span(&ctx.arena, path.len);
					for let mut i u32 = 0; i < path.len; i += 1 {
						ctx.u32_pool.set(start + i, ctx.u32_pool.get(path.start + i));
					}
					ctx.set_expr_path(c, .{ start = start, len = path.len });
				}
				let gargs = ctx.expr_generic_args(id);
				if gargs.len > 0 {
					ctx.set_expr_generic_args(c, span.generic_args(ctx, gargs));
				}
			}
			.EnumMember | .FlagRef => ctx.set_expr_member(c, ctx.expr_member(id)),
			.VariantInit => {
				ctx.set_expr_member(c, ctx.expr_member(id));
				let args = ctx.expr_args(id);
				if args.len > 0 {
					let mut abuf ValList<u32>;
					abuf.init();
					for let mut i usize = 0; i < (args.len cast usize); i += 1 {
						let _ = abuf.push(
							&ctx.arena,
							expr(ctx, .{ raw = ctx.span_get(args, i) }).raw
						);
					}
					ctx.set_expr_args(c, ctx.push_u32_span(abuf.data[0..abuf.len]));
				}
				let fnames = ctx.expr_field_names(id);
				if fnames.len > 0 {
					let start = ctx.u32_pool.alloc_span(&ctx.arena, fnames.len);
					for let mut i u32 = 0; i < fnames.len; i += 1 {
						ctx.u32_pool.set(start + i, ctx.u32_pool.get(fnames.start + i));
					}
					ctx.set_expr_field_names(c, .{ start = start, len = fnames.len });
				}
			}
			.Unary => {
				ctx.set_expr_unary_op(c, ctx.expr_unary_op(id));
				ctx.set_expr_rhs(c, expr(ctx, ctx.expr_rhs(id)));
			}
			.Binary | .Assign => {
				ctx.set_expr_lhs(c, expr(ctx, ctx.expr_lhs(id)));
				ctx.set_expr_rhs(c, expr(ctx, ctx.expr_rhs(id)));
			}
			.Member => {
				ctx.set_expr_lhs(c, expr(ctx, ctx.expr_lhs(id)));
				ctx.set_expr_member(c, ctx.expr_member(id));
				let gargs = ctx.expr_generic_args(id);
				if gargs.len > 0 {
					ctx.set_expr_generic_args(c, span.generic_args(ctx, gargs));
				}
			}
			.TupleIndex => {
				ctx.set_expr_lhs(c, expr(ctx, ctx.expr_lhs(id)));
				ctx.set_expr_int_val(c, ctx.expr_int_val(id));
			}
			.Index | .Slice => {
				ctx.set_expr_lhs(c, expr(ctx, ctx.expr_lhs(id)));
				ctx.set_expr_rhs(c, expr(ctx, ctx.expr_rhs(id)));
				ctx.set_expr_index_low(c, expr(ctx, ctx.expr_index_low(id)));
			}
			.Stringify => {
				let s = ctx.expr_str_val(id);
				if s.len > 0 {
					ctx.set_expr_str_val(c, s);
				}
				let args = ctx.expr_args(id);
				if args.len > 0 {
					let mut abuf ValList<u32>;
					abuf.init();
					for let mut i usize = 0; i < (args.len cast usize); i += 1 {
						let _ = abuf.push(
							&ctx.arena,
							expr(ctx, .{ raw = ctx.span_get(args, i) }).raw
						);
					}
					ctx.set_expr_args(c, ctx.push_u32_span(abuf.data[0..abuf.len]));
				}
			}
			.Call | .StructLit | .TupleLit | .ArrayLit | .SrcEmbed | .DiagWarn
				| .DiagErr => {
				ctx.set_expr_lhs(c, expr(ctx, ctx.expr_lhs(id)));
				let args = ctx.expr_args(id);
				if args.len > 0 {
					let mut abuf ValList<u32>;
					abuf.init();
					for let mut i usize = 0; i < (args.len cast usize); i += 1 {
						let _ = abuf.push(
							&ctx.arena,
							expr(ctx, .{ raw = ctx.span_get(args, i) }).raw
						);
					}
					ctx.set_expr_args(c, ctx.push_u32_span(abuf.data[0..abuf.len]));
				}
				let fnames = ctx.expr_field_names(id);
				if fnames.len > 0 {
					let start = ctx.u32_pool.alloc_span(&ctx.arena, fnames.len);
					for let mut i u32 = 0; i < fnames.len; i += 1 {
						ctx.u32_pool.set(start + i, ctx.u32_pool.get(fnames.start + i));
					}
					ctx.set_expr_field_names(c, .{ start = start, len = fnames.len });
				}
				let gargs = ctx.expr_generic_args(id);
				if gargs.len > 0 {
					ctx.set_expr_generic_args(c, span.generic_args(ctx, gargs));
				}
			}
			.Cast => {
				ctx.set_expr_lhs(c, expr(ctx, ctx.expr_lhs(id)));
				ctx.set_expr_cast_type(c, typeref(ctx, ctx.expr_cast_type(id)));
			}
			.AtomicLoad | .AtomicStore | .AtomicSwap | .AtomicCas | .AtomicCasWeak
				| .AtomicFetchAdd | .AtomicFetchSub | .AtomicFetchAnd
				| .AtomicFetchOr | .AtomicFetchXor | .AtomicFence => {
				ctx.set_expr_atomic_ord(c, ctx.expr_atomic_ord(id));
				ctx.set_expr_atomic_fail_ord(c, ctx.expr_atomic_fail_ord(id));
				let args = ctx.expr_args(id);
				if args.len > 0 {
					let mut abuf ValList<u32>;
					abuf.init();
					for let mut i usize = 0; i < (args.len cast usize); i += 1 {
						let _ = abuf.push(
							&ctx.arena,
							expr(ctx, .{ raw = ctx.span_get(args, i) }).raw
						);
					}
					ctx.set_expr_args(c, ctx.push_u32_span(abuf.data[0..abuf.len]));
				}
			}
			.Mutcast | .AddrOf | .Deref | .VaStart | .VaCopy | .VaEnd => {
				ctx.set_expr_lhs(c, expr(ctx, ctx.expr_lhs(id)));
				ctx.set_expr_rhs(c, expr(ctx, ctx.expr_rhs(id)));
			}
			.TypeValue => {
				ctx.set_expr_layout_type(c, typeref(ctx, ctx.expr_layout_type(id)));
			}
			.Sizeof | .Alignof | .Bitsof | .NameOfType | .NameOfTag | .LenOf
				| .FnParams | .FnRet => {
				ctx.set_expr_lhs(c, expr(ctx, ctx.expr_lhs(id)));
			}
			.ModDecl => {
				ctx.set_expr_lhs(c, expr(ctx, ctx.expr_lhs(id)));
				ctx.set_expr_rhs(c, expr(ctx, ctx.expr_rhs(id)));
			}
			.Offsetof => {
				ctx.set_expr_lhs(c, expr(ctx, ctx.expr_lhs(id)));
				ctx.set_expr_offsetof_member(c, ctx.expr_offsetof_member(id));
			}
			.VaArg => {
				ctx.set_expr_lhs(c, expr(ctx, ctx.expr_lhs(id)));
				ctx.set_expr_va_arg_ty(c, typeref(ctx, ctx.expr_va_arg_ty(id)));
			}
			.Block | .If | .Match => ctx.set_expr_block(c, stmt(ctx, ctx.expr_block(id))),
			_ => {}
		}
		c
	}

	fn tuple_pattern(ctx *mut AoSoAContext, id TuplePatternId) TuplePatternId {
		if id.is_null() {
			return null_id.pattern.TUPLE;
		}
		let copy = tuple_pattern.alloc(
			ctx,
			tuple_pattern.kind(ctx, id),
			tuple_pattern.name(ctx, id),
			tuple_pattern.is_mut(ctx, id),
			tuple_pattern.loc(ctx, id)
		);
		let children = tuple_pattern.children(ctx, id);
		if children.len > 0 {
			let start = ctx.u32_pool.alloc_span(&ctx.arena, children.len);
			for let mut i u32 = 0; i < children.len; i += 1 {
				let ch TuplePatternId = .{ raw = ctx.u32_pool.get(children.start + i) };
				ctx.u32_pool.set(start + i, tuple_pattern(ctx, ch).raw);
			}
			tuple_pattern.set_children(ctx, copy, .{ start = start, len = children.len });
		}
		copy
	}

	fn asm_ops(ctx *mut AoSoAContext, span SpanU32) SpanU32 {
		let start = ctx.u32_pool.alloc_span(&ctx.arena, span.len);
		for let mut i u32 = 0; i < span.len; i += 1 {
			let op AsmOperandId = .{ raw = ctx.u32_pool.get(span.start + i) };
			let cloned AsmOperandId = ctx.alloc_asm_operand(
				ctx.asm_op_constraint(op), expr(ctx, ctx.asm_op_expr(op)), ctx.asm_op_is_clobber(op)
			);
			ctx.u32_pool.set(start + i, cloned.raw);
		}
		.{ start = start, len = span.len }
	}

	/// Clones a statement tree without retaining semantic expansion results.
	pub fn stmt(ctx *mut AoSoAContext, id StmtId) StmtId {
		if id.is_null() {
			return id;
		}
		let kind = ctx.stmt_kind(id);
		let cloned = ctx.alloc_stmt(kind, ctx.stmt_loc(id));
		let source_lane = (id.raw & chunk.LANE_MASK) cast usize;
		let dest_lane = (cloned.raw & chunk.LANE_MASK) cast usize;
		ctx.stmts.chunk_mut(cloned.raw).flags[dest_lane] =
			ctx.stmts.chunk(id.raw).flags[source_lane];
		match kind {
			.Block => {
				ctx.set_stmt_body(cloned, span.stmts(ctx, ctx.stmt_body(id)));
				ctx.set_stmt_tail_expr(cloned, expr(ctx, ctx.stmt_tail_expr(id)));
			}
			.If => {
				ctx.set_stmt_cond(cloned, expr(ctx, ctx.stmt_cond(id)));
				ctx.set_stmt_then_block(cloned, stmt(ctx, ctx.stmt_then_block(id)));
				ctx.set_stmt_else_block(cloned, stmt(ctx, ctx.stmt_else_block(id)));
			}
			.For => {
				ctx.set_stmt_for_inits(cloned, span.stmts(ctx, ctx.stmt_for_inits(id)));
				ctx.set_stmt_for_cond(cloned, expr(ctx, ctx.stmt_for_cond(id)));
				ctx.set_stmt_for_steps(cloned, span.exprs(ctx, ctx.stmt_for_steps(id)));
				ctx.set_stmt_loop_body(cloned, stmt(ctx, ctx.stmt_loop_body(id)));
			}
			.VarDecl | .ConstDecl => {
				let vars = ctx.stmt_vars(id);
				let start = ctx.u32_pool.alloc_span(&ctx.arena, vars.len);
				for let mut i u32 = 0; i < vars.len; i += 1 {
					let v VarDeclId = .{ raw = ctx.u32_pool.get(vars.start + i) };
					let copy = ctx.alloc_var_decl(ctx.var_name(v), ctx.var_loc(v));
					ctx.set_var_ty(copy, typeref(ctx, ctx.var_ty(v)));
					ctx.set_var_init(copy, expr(ctx, ctx.var_init(v)));
					ctx.set_var_pattern(copy, tuple_pattern(ctx, ctx.var_pattern(v)));
					let lane = (v.raw & chunk.LANE_MASK) cast usize;
					let attr_loc = ctx.var_decls.chunk(v.raw).attrs_loc[lane];
					ctx.set_var_attrs(copy, ctx.var_attrs(v), attr_loc);
					for let mut mask u8 = 1; mask != 0; mask = mask << 1 {
						ctx.set_var_flag(copy, mask, ctx.var_flag(v, mask));
					}
					ctx.u32_pool.set(start + i, copy.raw);
				}
				ctx.set_stmt_vars(cloned, .{ start = start, len = vars.len });
			}
			.Match => {
				ctx.set_stmt_scrutinee(cloned, expr(ctx, ctx.stmt_scrutinee(id)));
				let arms = ctx.stmt_arms(id);
				let start = ctx.u32_pool.alloc_span(&ctx.arena, arms.len);
				for let mut i u32 = 0; i < arms.len; i += 1 {
					let arm MatchArmId = .{ raw = ctx.u32_pool.get(arms.start + i) };
					let patterns = ctx.match_arm_patterns(arm);
					let pattern_start = ctx.u32_pool.alloc_span(&ctx.arena, patterns.len);
					for let mut j u32 = 0; j < patterns.len; j += 1 {
						let pat MatchPatternId = .{ raw = ctx.u32_pool.get(patterns.start + j) };
						let copy MatchPatternId = ctx.alloc_match_pattern(
							ctx.match_pat_kind(pat),
							ctx.match_pat_loc(pat)
						);
						ctx.set_match_pat_expr(copy, expr(ctx, ctx.match_pat_expr(pat)));
						ctx.set_match_pat_bindings(copy, ctx.match_pat_bindings(pat));
						ctx.set_match_pat_is_struct(copy, ctx.match_pat_is_struct(pat));
						ctx.u32_pool.set(pattern_start + j, copy.raw);
					}
					let copy MatchArmId = ctx.alloc_match_arm(
						.{ start = pattern_start, len = patterns.len },
						stmt(ctx, ctx.match_arm_body(arm)),
						ctx.match_arm_loc(arm)
					);
					ctx.u32_pool.set(start + i, copy.raw);
				}
				ctx.set_stmt_arms(cloned, .{ start = start, len = arms.len });
			}
			.ExprStmt => ctx.set_stmt_expr(cloned, expr(ctx, ctx.stmt_expr(id))),
			.Return => ctx.set_stmt_ret_val(cloned, expr(ctx, ctx.stmt_ret_val(id))),
			.Yield => ctx.set_stmt_ret_val(cloned, expr(ctx, ctx.stmt_ret_val(id))),
			.Defer => ctx.set_stmt_defer_body(cloned, stmt(ctx, ctx.stmt_defer_body(id))),
			.Asm => {
				ctx.set_stmt_asm_code(cloned, ctx.stmt_asm_code(id));
				ctx.set_stmt_asm_inputs(cloned, asm_ops(ctx, ctx.stmt_asm_inputs(id)));
				ctx.set_stmt_asm_outputs(cloned, asm_ops(ctx, ctx.stmt_asm_outputs(id)));
				ctx.set_stmt_asm_clobbers(cloned, ctx.stmt_asm_clobbers(id));
			}
			_ => {}
		}
		cloned
	}
}
