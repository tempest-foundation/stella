mod front.aosoa;
import "front/token.sl";
import "std/io.sl";

/// Prints `indent` two-space levels.
pub fn print_indent(indent i32) {
	for let mut i i32 = 0; i < indent; i += 1 {
		std.io.print!("  ");
	}
}

/// AST node pretty-printing helpers.
pub mod dump {
	/// Dumps a `TypeRefId` in human-readable form.
	pub fn typeref(ctx *AoSoAContext, id TypeRefId) {
		if id.is_null() {
			std.io.print!("<null-type>");
			return;
		}
		match ctx.typeref_kind(id) {
			.Inferred => std.io.print!("_"),
			.Named => {
				let path = ctx.typeref_path(id);
				if path.len > 0 {
					for let mut i usize = 0; i < (path.len cast usize); i += 1 {
						if i > 0 {
							std.io.print!(".");
						}
						std.io.print!("{}", ctx.str(.{ raw = ctx.span_get(path, i) }));
					}
				} else {
					std.io.print!("{}", ctx.typeref_name(id));
				}
				if ctx.typeref_generic_args(id).len > 0 {
					std.io.print!("<...>");
				}
			}
			.Pointer => {
				if ctx.typeref_flag(id, typeref_flag.NULLABLE) {
					std.io.print!("?");
				}
				if ctx.typeref_flag(id, typeref_flag.MANY) {
					std.io.print!("[*]");
				} else {
					std.io.print!("*");
				}
				if ctx.typeref_flag(id, typeref_flag.MUTABLE) {
					std.io.print!("mut ");
				}
				if ctx.typeref_flag(id, typeref_flag.VOLATILE) {
					std.io.print!("volatile ");
				}
				typeref(ctx, ctx.typeref_base(id));
			}
			.Array => {
				std.io.print!("[");
				if ctx.typeref_flag(id, typeref_flag.ARRAY_LEN_INFERRED) {
					std.io.print!("_");
				} else {
					std.io.print!("{}", ctx.typeref_array_len(id));
				}
				std.io.print!("]");
				typeref(ctx, ctx.typeref_base(id));
			}
			.Slice => {
				std.io.print!("[]");
				if ctx.typeref_flag(id, typeref_flag.MUTABLE) {
					std.io.print!("mut ");
				}
				if ctx.typeref_flag(id, typeref_flag.VOLATILE) {
					std.io.print!("volatile ");
				}
				typeref(ctx, ctx.typeref_base(id));
			}
			.Function => {
				std.io.print!("fn(");
				let params = ctx.typeref_fn_params(id);
				for let mut i usize = 0; i < (params.len cast usize); i += 1 {
					if i > 0 {
						std.io.print!(", ");
					}
					typeref(ctx, .{ raw = ctx.span_get(params, i) });
				}
				if ctx.typeref_flag(id, typeref_flag.FN_VARIADIC) {
					if params.len > 0 {
						std.io.print!(", ");
					}
					std.io.print!("...");
				}
				std.io.print!(") -> ");
				typeref(ctx, ctx.typeref_fn_ret(id));
			}
			.Tuple => {
				std.io.print!("(");
				let elems = ctx.typeref_tuple_elems(id);
				for let mut i usize = 0; i < (elems.len cast usize); i += 1 {
					if i > 0 {
						std.io.print!(", ");
					}
					typeref(ctx, .{ raw = ctx.span_get(elems, i) });
				}
				if elems.len == 1 {
					std.io.print!(",");
				}
				std.io.print!(")");
			}
			.Opaque => std.io.print!("opaque"),
			.Never => std.io.print!("!"),
			.TypeOf => std.io.print!("@of.type(...)"),
			.SizedPrim => std.io.print!("<prim><...>"),
			.SelfType => std.io.print!("Self")
		}
	}

	/// Dumps an `ExprId` tree.
	pub fn expr(ctx *AoSoAContext, id ExprId, indent i32) {
		if id.is_null() {
			return;
		}
		print_indent(indent);
		match ctx.expr_kind(id) {
			.IntLit => std.io.print!("IntLit({})\n", ctx.expr_int_val(id)),
			.FloatLit => std.io.print!("FloatLit({})\n", ctx.expr_str_val(id)),
			.StringLit => std.io.print!("StringLit(\"{}\")\n", ctx.expr_str_val(id)),
			.CharLit => std.io.print!("CharLit({})\n", ctx.expr_char_val(id)),
			.BoolLit => {
				std.io.print!(
					"BoolLit({})\n",
					if ctx.expr_bool_val(id) { "true" } else { "false" }
				);
			}
			.NullLit => std.io.print!("NullLit\n"),
			.Ident => {
				std.io.print!("Ident(");
				let path = ctx.expr_path(id);
				for let mut i usize = 0; i < (path.len cast usize); i += 1 {
					if i > 0 {
						std.io.print!(".");
					}
					std.io.print!("{}", ctx.str(.{ raw = ctx.span_get(path, i) }));
				}
				std.io.print!(")\n");
			}
			.EnumMember => std.io.print!("EnumMember(.{})\n", ctx.expr_member(id)),
			.VariantInit => std.io.print!("VariantInit(.{})\n", ctx.expr_member(id)),
			.FlagRef => std.io.print!("FlagRef(#{})\n", ctx.expr_member(id)),
			.Unary => {
				std.io.print!("Unary({})\n", ctx.expr_unary_op(id));
				expr(ctx, ctx.expr_rhs(id), indent + 1);
			}
			.Binary => {
				let op_s []u8 = front.token.op.text(ctx.expr_op(id), ctx.expr_op_variant(id));
				std.io.print!("Binary({})\n", op_s);
				expr(ctx, ctx.expr_lhs(id), indent + 1);
				expr(ctx, ctx.expr_rhs(id), indent + 1);
			}
			.Assign => {
				std.io.print!(
					"Assign(compound={})\n",
					if ctx.expr_flag(id, expr_flag.is_kind.COMPOUND_ASSIGN) {
						"true"
					} else {
						"false"
					}
				);
				expr(ctx, ctx.expr_lhs(id), indent + 1);
				expr(ctx, ctx.expr_rhs(id), indent + 1);
			}
			.If => {
				std.io.print!("IfExpr\n");
				stmt(ctx, ctx.expr_block(id), indent + 1);
			}
			.Match => {
				std.io.print!("MatchExpr\n");
				stmt(ctx, ctx.expr_block(id), indent + 1);
			}
			.Call => {
				let args = ctx.expr_args(id);
				std.io.print!("Call(args={})\n", args.len);
				expr(ctx, ctx.expr_lhs(id), indent + 1);
				for let mut i usize = 0; i < (args.len cast usize); i += 1 {
					expr(ctx, .{ raw = ctx.span_get(args, i) }, indent + 1);
				}
			}
			.Member => {
				std.io.print!("Member(.{})\n", ctx.expr_member(id));
				expr(ctx, ctx.expr_lhs(id), indent + 1);
			}
			.TupleIndex => {
				std.io.print!("TupleIndex({})\n", ctx.expr_int_val(id));
				expr(ctx, ctx.expr_lhs(id), indent + 1);
			}
			.Index => {
				std.io.print!(
					"Index(bit_range={})\n",
					if ctx.expr_flag(id, expr_flag.is_kind.BIT_RANGE) { "true" } else { "false" }
				);
				expr(ctx, ctx.expr_lhs(id), indent + 1);
				expr(ctx, ctx.expr_rhs(id), indent + 1);
				let low = ctx.expr_index_low(id);
				if low.is_valid() {
					expr(ctx, low, indent + 1);
				}
			}
			.Slice => {
				std.io.print!("Slice\n");
				expr(ctx, ctx.expr_lhs(id), indent + 1);
				let rhs = ctx.expr_rhs(id);
				if rhs.is_valid() {
					expr(ctx, rhs, indent + 1);
				}
				let low = ctx.expr_index_low(id);
				if low.is_valid() {
					expr(ctx, low, indent + 1);
				}
			}
			.StructLit => std.io.print!("StructLit(fields={})\n", ctx.expr_field_names(id).len),
			.TupleLit => std.io.print!("TupleLit(elems={})\n", ctx.expr_args(id).len),
			.ArrayLit => std.io.print!("ArrayLit(elems={})\n", ctx.expr_args(id).len),
			.Cast => {
				std.io.print!(
					"{}(",
					if ctx.expr_flag(id, expr_flag.is_kind.BITCAST) { "Bitcast" } else { "Cast" }
				);
				typeref(ctx, ctx.expr_cast_type(id));
				std.io.print!(")\n");
				expr(ctx, ctx.expr_lhs(id), indent + 1);
			}
			.Mutcast => {
				std.io.print!("Mutcast\n");
				expr(ctx, ctx.expr_lhs(id), indent + 1);
			}
			.AddrOf => {
				std.io.print!("AddrOf\n");
				expr(ctx, ctx.expr_lhs(id), indent + 1);
			}
			.Deref => {
				std.io.print!("Deref\n");
				expr(ctx, ctx.expr_lhs(id), indent + 1);
			}
			.Block => {
				std.io.print!("BlockExpr\n");
				stmt(ctx, ctx.expr_block(id), indent + 1);
			}
			_ => std.io.print!("BuiltinOrSpecialExpr\n")
		}
	}

	/// Dumps a `StmtId` tree.
	pub fn stmt(ctx *AoSoAContext, id StmtId, indent i32) {
		if id.is_null() {
			return;
		}
		print_indent(indent);
		if ctx.stmt_flag(id, stmt_flag.EXPAND) {
			std.io.print!("const ");
		}
		let k = ctx.stmt_kind(id);
		match k {
			.Block => {
				let body = ctx.stmt_body(id);
				std.io.print!("Block(stmts={})\n", body.len);
				for let mut i usize = 0; i < (body.len cast usize); i += 1 {
					stmt(ctx, .{ raw = ctx.span_get(body, i) }, indent + 1);
				}
				let tail = ctx.stmt_tail_expr(id);
				if tail.is_valid() {
					expr(ctx, tail, indent + 1);
				}
			}
			.ExprStmt => {
				std.io.print!("ExprStmt\n");
				expr(ctx, ctx.stmt_expr(id), indent + 1);
			}
			.VarDecl | .ConstDecl => {
				let vars = ctx.stmt_vars(id);
				std.io.print!(
					"{}(vars={})\n",
					if k == StmtKind.ConstDecl { "ConstDecl" } else { "VarDecl" },
					vars.len
				);
				for let mut i usize = 0; i < (vars.len cast usize); i += 1 {
					let vid VarDeclId = .{ raw = ctx.span_get(vars, i) };
					print_indent(indent + 1);
					std.io.print!("{}: ", ctx.var_name(vid));
					typeref(ctx, ctx.var_ty(vid));
					std.io.print!("\n");
					let init = ctx.var_init(vid);
					if init.is_valid() {
						expr(ctx, init, indent + 2);
					}
				}
			}
			.If => {
				std.io.print!("If\n");
				expr(ctx, ctx.stmt_cond(id), indent + 1);
				stmt(ctx, ctx.stmt_then_block(id), indent + 1);
				let eb = ctx.stmt_else_block(id);
				if eb.is_valid() {
					stmt(ctx, eb, indent + 1);
				}
			}
			.For => {
				std.io.print!("For\n");
				let fis = ctx.stmt_for_inits(id);
				for let mut i usize = 0; i < (fis.len cast usize); i += 1 {
					stmt(ctx, .{ raw = ctx.span_get(fis, i) }, indent + 1);
				}
				let fc = ctx.stmt_for_cond(id);
				if fc.is_valid() {
					expr(ctx, fc, indent + 1);
				}
				let fss = ctx.stmt_for_steps(id);
				for let mut i usize = 0; i < (fss.len cast usize); i += 1 {
					expr(ctx, .{ raw = ctx.span_get(fss, i) }, indent + 1);
				}
				stmt(ctx, ctx.stmt_loop_body(id), indent + 1);
			}
			.Match => {
				let arms = ctx.stmt_arms(id);
				std.io.print!("Match(arms={})\n", arms.len);
				expr(ctx, ctx.stmt_scrutinee(id), indent + 1);
				for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
					let arm_id MatchArmId = .{ raw = ctx.span_get(arms, i) };
					stmt(ctx, ctx.match_arm_body(arm_id), indent + 1);
				}
			}
			.Return => {
				std.io.print!("Return\n");
				let rv = ctx.stmt_ret_val(id);
				if rv.is_valid() {
					expr(ctx, rv, indent + 1);
				}
			}
			.Yield => {
				std.io.print!("Yield\n");
				let rv = ctx.stmt_ret_val(id);
				if rv.is_valid() {
					expr(ctx, rv, indent + 1);
				}
			}
			.Defer => {
				std.io.print!("Defer\n");
				stmt(ctx, ctx.stmt_defer_body(id), indent + 1);
			}
			.Break => std.io.print!("Break\n"),
			.Continue => std.io.print!("Continue\n"),
			.Unreachable => std.io.print!("Unreachable\n"),
			.Asm => std.io.print!("Asm\n"),
			.Import => std.io.print!("Import\n")
		}
	}

	/// Dumps a `TopDeclId` tree.
	pub fn top_decl(ctx *AoSoAContext, id TopDeclId, indent i32) {
		if id.is_null() {
			return;
		}
		print_indent(indent);
		let p = ctx.top_payload(id);
		match ctx.top_kind(id) {
			.Fn => {
				let fn_d FnDeclId = .{ raw = p };
				std.io.print!(
					"{}(name={}, params={}, ret=",
					if ctx.fn_flag(fn_d, decl_flag.fn_decl.MACRO) { "Macro" } else { "Fn" },
					ctx.fn_name(fn_d),
					ctx.fn_params(fn_d).len
				);
				typeref(ctx, ctx.fn_ret(fn_d));
				std.io.print!(")\n");
				let body = ctx.fn_body(fn_d);
				if body.is_valid() {
					stmt(ctx, body, indent + 1);
				}
			}
			.Struct => {
				let st StructDeclId = .{ raw = p };
				std.io.print!(
					"Struct(name={}, fields={})\n",
					ctx.struct_name(st),
					ctx.struct_field_count(st)
				);
			}
			.Union => {
				let un UnionDeclId = .{ raw = p };
				std.io.print!(
					"Union(name={}, fields={})\n",
					ctx.union_name(un),
					ctx.union_field_count(un)
				);
			}
			.Enum => {
				let en EnumDeclId = .{ raw = p };
				std.io.print!(
					"Enum(name={}, members={})\n",
					ctx.enum_name(en),
					ctx.enum_members(en).len
				);
			}
			.TypeBinding => {
				let tb TypeBindingDeclId = .{ raw = p };
				std.io.print!("TypeBinding(name={}, target=", ctx.tb_name(tb));
				typeref(ctx, ctx.tb_target(tb));
				std.io.print!(")\n");
			}
			.Var | .Const => {
				let g GlobalDeclId = .{ raw = p };
				std.io.print!(
					"Global(name={}, const={})\n",
					ctx.global_name(g),
					if ctx.global_flag(g, decl_flag.global.CONST) { "true" } else { "false" }
				);
			}
			.Import => {
				let imp ImportDeclId = .{ raw = p };
				std.io.print!("Import(path={})\n", ctx.import_written_path(imp));
			}
			.Trait => {
				let tr TraitDeclId = .{ raw = p };
				std.io.print!(
					"Trait(name={}, methods={})\n",
					ctx.trait_name(tr),
					ctx.trait_methods(tr).len
				);
			}
			.Impl => {
				let im ImplDeclId = .{ raw = p };
				std.io.print!(
					"Impl(trait={}, methods={})\n",
					ctx.impl_trait_name(im),
					ctx.impl_methods(im).len
				);
			}
			.Mod => {
				let md ModDeclId = .{ raw = p };
				let body = ctx.mod_body(md);
				std.io.print!("Mod(name={}, decls={})\n", ctx.mod_name(md), body.len);
				for let mut i usize = 0; i < (body.len cast usize); i += 1 {
					top_decl(ctx, .{ raw = ctx.span_get(body, i) }, indent + 1);
				}
			}
			.Conditional => {
				let cd ConditionalDeclId = .{ raw = p };
				let arms = ctx.cond_arms(cd);
				if ctx.cond_is_block(cd) {
					std.io.print!("const ModuleBlock\n");
				} else {
					std.io.print!("const Conditional(arms={})\n", arms.len);
				}
				for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
					let arm CondArmId = .{ raw = ctx.span_get(arms, i) };
					expr(ctx, ctx.cond_arm_cond(arm), indent + 1);
					let body = ctx.cond_arm_body(arm);
					for let mut j usize = 0; j < (body.len cast usize); j += 1 {
						top_decl(ctx, .{ raw = ctx.span_get(body, j) }, indent + 1);
					}
				}
			}
			.Error => std.io.print!("ErrorDecl\n")
		}
	}

	/// Dumps a parsed `Module`.
	pub fn module(ctx *AoSoAContext, m *Module) {
		std.io.print!("Module(");
		for let mut i usize = 0; i < (m.mod_path.len cast usize); i += 1 {
			if i > 0 {
				std.io.print!(".");
			}
			std.io.print!("{}", ctx.str(.{ raw = ctx.span_get(m.mod_path, i) }));
		}
		std.io.print!(", decls={})\n", m.decls.len);
		for let mut i usize = 0; i < (m.decls.len cast usize); i += 1 {
			top_decl(ctx, .{ raw = ctx.span_get(m.decls, i) }, 1);
		}
	}
}
