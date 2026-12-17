mod middle.sema.validation;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "middle/resolver.sl";
import "middle/sema/const_eval.sl";
import "middle/sema/control_flow.sl";
import "middle/sema/generics.sl";
import "middle/symbol.sl";
import "middle/types.sl";
import "std/mem.sl";
import "std/str.sl";

mod syn_stringify {
	fn push_byte(a *mut front.aosoa.AoSoAContext, buf *mut front.aosoa.ValList<u8>, b u8) {
		let _ = buf.push(&a.arena, b);
	}

	fn push_str(a *mut front.aosoa.AoSoAContext, buf *mut front.aosoa.ValList<u8>, s []u8) {
		for let mut i usize = 0; i < s.len; i += 1 {
			let _ = buf.push(&a.arena, s[i]);
		}
	}

	fn push_u64(a *mut front.aosoa.AoSoAContext, buf *mut front.aosoa.ValList<u8>, v u64) {
		if v == 0 {
			push_byte(a, buf, '0');
			return;
		}
		let mut tmp [20]u8;
		let mut n usize = 0;
		let mut x = v;
		for x > 0 {
			tmp[n] = ('0' cast u8) + ((x % 10) cast u8);
			x /= 10;
			n += 1;
		}
		for n > 0 {
			n -= 1;
			push_byte(a, buf, tmp[n]);
		}
	}

	fn push_escaped_byte(
		a *mut front.aosoa.AoSoAContext,
		buf *mut front.aosoa.ValList<u8>,
		b u8,
		quote u8
	) {
		if b == '\\' {
			push_str(a, buf, "\\\\");
		} else if b == quote {
			push_byte(a, buf, '\\');
			push_byte(a, buf, quote);
		} else if b == '\n' {
			push_str(a, buf, "\\n");
		} else if b == '\r' {
			push_str(a, buf, "\\r");
		} else if b == '\t' {
			push_str(a, buf, "\\t");
		} else if b == 0 {
			push_str(a, buf, "\\0");
		} else {
			push_byte(a, buf, b);
		}
	}

	fn write_typeref(
		a *mut front.aosoa.AoSoAContext,
		buf *mut front.aosoa.ValList<u8>,
		id front.aosoa.TypeRefId
	) {
		if id.is_null() {
			return;
		}
		match a.typeref_kind(id) {
			.Inferred => push_byte(a, buf, '_'),
			.SelfType => push_str(a, buf, "Self"),
			.Opaque => push_str(a, buf, "opaque"),
			.Never => push_byte(a, buf, '!'),
			.Named => {
				let path = a.typeref_path(id);
				if path.len > 0 {
					for let mut i usize = 0; i < (path.len cast usize); i += 1 {
						if i > 0 {
							push_byte(a, buf, '.');
						}
						push_str(a, buf, a.str(.{ raw = a.span_get(path, i) }));
					}
				} else {
					push_str(a, buf, a.typeref_name(id));
				}
				let gargs = a.typeref_generic_args(id);
				if gargs.len > 0 {
					push_byte(a, buf, '<');
					for let mut i usize = 0; i < (gargs.len cast usize); i += 1 {
						if i > 0 {
							push_str(a, buf, ", ");
						}
						write_typeref(a, buf, .{ raw = a.span_get(gargs, i) });
					}
					push_byte(a, buf, '>');
				}
			}
			.Pointer => {
				if a.typeref_flag(id, front.aosoa.typeref_flag.NULLABLE) {
					push_byte(a, buf, '?');
				}
				if a.typeref_flag(id, front.aosoa.typeref_flag.MANY) {
					push_str(a, buf, "[*]");
				} else {
					push_byte(a, buf, '*');
				}
				if a.typeref_flag(id, front.aosoa.typeref_flag.MUTABLE) {
					push_str(a, buf, "mut ");
				}
				if a.typeref_flag(id, front.aosoa.typeref_flag.VOLATILE) {
					push_str(a, buf, "volatile ");
				}
				write_typeref(a, buf, a.typeref_base(id));
			}
			.Array => {
				push_byte(a, buf, '[');
				if a.typeref_flag(id, front.aosoa.typeref_flag.ARRAY_LEN_INFERRED) {
					push_byte(a, buf, '_');
				} else {
					push_u64(a, buf, a.typeref_array_len(id));
				}
				push_byte(a, buf, ']');
				write_typeref(a, buf, a.typeref_base(id));
			}
			.Slice => {
				push_str(a, buf, "[]");
				if a.typeref_flag(id, front.aosoa.typeref_flag.MUTABLE) {
					push_str(a, buf, "mut ");
				}
				if a.typeref_flag(id, front.aosoa.typeref_flag.VOLATILE) {
					push_str(a, buf, "volatile ");
				}
				write_typeref(a, buf, a.typeref_base(id));
			}
			.Function => {
				push_str(a, buf, "fn(");
				let params = a.typeref_fn_params(id);
				for let mut i usize = 0; i < (params.len cast usize); i += 1 {
					if i > 0 {
						push_str(a, buf, ", ");
					}
					write_typeref(a, buf, .{ raw = a.span_get(params, i) });
				}
				if a.typeref_flag(id, front.aosoa.typeref_flag.FN_VARIADIC) {
					if params.len > 0 {
						push_str(a, buf, ", ");
					}
					push_str(a, buf, "...");
				}
				push_byte(a, buf, ')');
				let rty = a.typeref_fn_ret(id);
				if rty.is_valid() {
					push_byte(a, buf, ' ');
					write_typeref(a, buf, rty);
				}
			}
			.Tuple => {
				push_byte(a, buf, '(');
				let elems = a.typeref_tuple_elems(id);
				for let mut i usize = 0; i < (elems.len cast usize); i += 1 {
					if i > 0 {
						push_str(a, buf, ", ");
					}
					write_typeref(a, buf, .{ raw = a.span_get(elems, i) });
				}
				if elems.len == 1 {
					push_byte(a, buf, ',');
				}
				push_byte(a, buf, ')');
			}
			.TypeOf => push_str(a, buf, "@of.type(...)"),
			.SizedPrim => push_str(a, buf, a.typeref_name(id))
		}
	}

	pub fn write_expr(
		self *mut SemaContext,
		buf *mut front.aosoa.ValList<u8>,
		id front.aosoa.ExprId,
		max_depth usize,
		depth usize
	) {
		if id.is_null() || depth >= 32 {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let paren = a.expr_flag(id, front.aosoa.expr_flag.PARENTHESIZED);
		if paren {
			push_byte(a, buf, '(');
		}
		match a.expr_kind(id) {
			.IntLit => push_u64(a, buf, a.expr_int_val(id)),
			.FloatLit => push_str(a, buf, a.expr_str_val(id)),
			.StringLit => {
				if a.expr_flag(id, front.aosoa.expr_flag.is_kind.CSTRING) {
					push_byte(a, buf, 'c');
				}
				push_byte(a, buf, '"');
				let s = a.expr_str_val(id);
				for let mut i usize = 0; i < s.len; i += 1 {
					push_escaped_byte(a, buf, s[i], '"');
				}
				push_byte(a, buf, '"');
			}
			.CharLit => {
				push_byte(a, buf, '\'');
				let ch = a.expr_char_val(id);
				if ch < 128 {
					push_escaped_byte(a, buf, ch cast u8, '\'');
				} else {
					push_u64(a, buf, ch cast u64);
				}
				push_byte(a, buf, '\'');
			}
			.BoolLit => push_str(a, buf, if a.expr_bool_val(id) { "true" } else { "false" }),
			.NullLit => push_str(a, buf, "null"),
			.Ident => {
				let path = a.expr_path(id);
				if path.len == 1 {
					let name = a.str(.{ raw = a.span_get(path, 0) });
					let sym ?*mut middle.symbol.Symbol = self.scopes.lookup_below(name, max_depth);
					if sym != null && sym.macro_arg_expr.is_valid() {
						write_expr(
							self,
							buf,
							sym.macro_arg_expr,
							sym.macro_arg_scope_depth,
							depth + 1
						);
					} else {
						push_str(a, buf, name);
					}
				} else {
					for let mut i usize = 0; i < (path.len cast usize); i += 1 {
						if i > 0 {
							push_byte(a, buf, '.');
						}
						push_str(a, buf, a.str(.{ raw = a.span_get(path, i) }));
					}
				}
			}
			.EnumMember => {
				push_byte(a, buf, '.');
				push_str(a, buf, a.expr_member(id));
			}
			.VariantInit => {
				push_byte(a, buf, '.');
				push_str(a, buf, a.expr_member(id));
				if a.expr_flag(id, front.aosoa.expr_flag.is_kind.STRUCT_VARIANT) {
					push_str(a, buf, " { ");
					let fnames = a.expr_field_names(id);
					let fvals = a.expr_args(id);
					for let mut i usize = 0; i < (fnames.len cast usize); i += 1 {
						if i > 0 {
							push_str(a, buf, ", ");
						}
						push_str(a, buf, a.str(.{ raw = a.span_get(fnames, i) }));
						push_str(a, buf, " = ");
						if i < (fvals.len cast usize) {
							write_expr(
								self,
								buf,
								.{ raw = a.span_get(fvals, i) },
								max_depth,
								depth + 1
							);
						}
					}
					push_str(a, buf, " }");
				} else {
					push_byte(a, buf, '(');
					let args = a.expr_args(id);
					for let mut i usize = 0; i < (args.len cast usize); i += 1 {
						if i > 0 {
							push_str(a, buf, ", ");
						}
						write_expr(
							self,
							buf,
							.{ raw = a.span_get(args, i) },
							max_depth,
							depth + 1
						);
					}
					push_byte(a, buf, ')');
				}
			}
			.FlagRef => {
				push_byte(a, buf, '#');
				push_str(a, buf, a.expr_member(id));
			}
			.Unary => {
				push_str(a, buf, a.expr_unary_op(id));
				write_expr(self, buf, a.expr_rhs(id), max_depth, depth + 1);
			}
			.Binary => {
				write_expr(self, buf, a.expr_lhs(id), max_depth, depth + 1);
				push_byte(a, buf, ' ');
				push_str(a, buf, front.token.op.text(a.expr_op(id), a.expr_op_variant(id)));
				push_byte(a, buf, ' ');
				write_expr(self, buf, a.expr_rhs(id), max_depth, depth + 1);
			}
			.Assign => {
				write_expr(self, buf, a.expr_lhs(id), max_depth, depth + 1);
				push_byte(a, buf, ' ');
				if a.expr_flag(id, front.aosoa.expr_flag.is_kind.COMPOUND_ASSIGN) {
					push_str(a, buf, front.token.op.text(a.expr_op(id), a.expr_op_variant(id)));
				}
				push_str(a, buf, "= ");
				write_expr(self, buf, a.expr_rhs(id), max_depth, depth + 1);
			}
			.Call => {
				write_expr(self, buf, a.expr_lhs(id), max_depth, depth + 1);
				if a.expr_flag(id, front.aosoa.expr_flag.is_call.MACRO) {
					push_byte(a, buf, '!');
				}
				let gargs = a.expr_generic_args(id);
				if gargs.len > 0 {
					push_byte(a, buf, '<');
					for let mut i usize = 0; i < (gargs.len cast usize); i += 1 {
						if i > 0 {
							push_str(a, buf, ", ");
						}
						write_typeref(a, buf, .{ raw = a.span_get(gargs, i) });
					}
					push_byte(a, buf, '>');
				}
				push_byte(a, buf, '(');
				let args = a.expr_args(id);
				for let mut i usize = 0; i < (args.len cast usize); i += 1 {
					if i > 0 {
						push_str(a, buf, ", ");
					}
					write_expr(self, buf, .{ raw = a.span_get(args, i) }, max_depth, depth + 1);
				}
				push_byte(a, buf, ')');
			}
			.Member => {
				write_expr(self, buf, a.expr_lhs(id), max_depth, depth + 1);
				push_byte(a, buf, '.');
				push_str(a, buf, a.expr_member(id));
			}
			.TupleIndex => {
				write_expr(self, buf, a.expr_lhs(id), max_depth, depth + 1);
				push_byte(a, buf, '.');
				push_u64(a, buf, a.expr_int_val(id));
			}
			.Index => {
				let lhs = a.expr_lhs(id);
				let rhs = a.expr_rhs(id);
				if lhs.is_valid() && a.expr_kind(lhs) == .VariadicSplice {
					let cv = self.eval_const(rhs);
					if cv.kind == .Int {
						let vi = cv.int_val cast usize;
						let pack_idx = self.macro_fixed_argc + vi;
						if pack_idx < (self.macro_varargs.len cast usize) {
							let va front.aosoa.ExprId = .{
								raw = a.span_get(self.macro_varargs, pack_idx)
							};
							write_expr(self, buf, va, max_depth, depth + 1);
							if paren {
								push_byte(a, buf, ')');
							}
							return;
						}
					}
				}
				write_expr(self, buf, lhs, max_depth, depth + 1);
				push_byte(a, buf, '[');
				write_expr(self, buf, rhs, max_depth, depth + 1);
				if a.expr_flag(id, front.aosoa.expr_flag.is_kind.BIT_RANGE) {
					push_byte(a, buf, ':');
					write_expr(self, buf, a.expr_index_low(id), max_depth, depth + 1);
				}
				push_byte(a, buf, ']');
			}
			.Slice => {
				write_expr(self, buf, a.expr_lhs(id), max_depth, depth + 1);
				push_byte(a, buf, '[');
				let low = a.expr_index_low(id);
				if low.is_valid() {
					write_expr(self, buf, low, max_depth, depth + 1);
				}
				push_str(a, buf, "..");
				let rhs = a.expr_rhs(id);
				if rhs.is_valid() {
					write_expr(self, buf, rhs, max_depth, depth + 1);
				}
				push_byte(a, buf, ']');
			}
			.StructLit => {
				let sty = a.expr_cast_type(id);
				if sty.is_valid() {
					write_typeref(a, buf, sty);
					push_str(a, buf, " { ");
				} else {
					push_str(a, buf, ".{ ");
				}
				let fnames = a.expr_field_names(id);
				let fvals = a.expr_args(id);
				for let mut i usize = 0; i < (fnames.len cast usize); i += 1 {
					if i > 0 {
						push_str(a, buf, ", ");
					}
					push_str(a, buf, a.str(.{ raw = a.span_get(fnames, i) }));
					push_str(a, buf, " = ");
					if i < (fvals.len cast usize) {
						write_expr(
							self,
							buf,
							.{ raw = a.span_get(fvals, i) },
							max_depth,
							depth + 1
						);
					}
				}
				push_str(a, buf, " }");
			}
			.TupleLit => {
				push_byte(a, buf, '(');
				let elems = a.expr_args(id);
				for let mut i usize = 0; i < (elems.len cast usize); i += 1 {
					if i > 0 {
						push_str(a, buf, ", ");
					}
					write_expr(self, buf, .{ raw = a.span_get(elems, i) }, max_depth, depth + 1);
				}
				if elems.len == 1 {
					push_byte(a, buf, ',');
				}
				push_byte(a, buf, ')');
			}
			.ArrayLit => {
				push_byte(a, buf, '[');
				let elems = a.expr_args(id);
				for let mut i usize = 0; i < (elems.len cast usize); i += 1 {
					if i > 0 {
						push_str(a, buf, ", ");
					}
					write_expr(self, buf, .{ raw = a.span_get(elems, i) }, max_depth, depth + 1);
				}
				push_byte(a, buf, ']');
			}
			.Cast => {
				write_expr(self, buf, a.expr_lhs(id), max_depth, depth + 1);
				if a.expr_flag(id, front.aosoa.expr_flag.is_kind.BITCAST) {
					push_str(a, buf, " bitcast ");
				} else {
					push_str(a, buf, " cast ");
				}
				write_typeref(a, buf, a.expr_cast_type(id));
			}
			.Mutcast => {
				write_expr(self, buf, a.expr_lhs(id), max_depth, depth + 1);
				push_str(a, buf, " mutcast");
			}
			.AddrOf => {
				push_byte(a, buf, '&');
				write_expr(self, buf, a.expr_lhs(id), max_depth, depth + 1);
			}
			.Deref => {
				push_byte(a, buf, '*');
				write_expr(self, buf, a.expr_lhs(id), max_depth, depth + 1);
			}
			.Sizeof | .Alignof | .Bitsof | .LenOf | .NameOfType => {
				let bname = match a.expr_kind(id) {
					.Sizeof => "@of.size(",
					.Alignof => "@of.align(",
					.Bitsof => "@of.bits(",
					.LenOf => "@of.len(",
					_ => "@of.name.type("
				};
				push_str(a, buf, bname);
				let lhs = a.expr_lhs(id);
				if lhs.is_valid() {
					write_expr(self, buf, lhs, max_depth, depth + 1);
				} else {
					write_typeref(a, buf, a.expr_layout_type(id));
				}
				push_byte(a, buf, ')');
			}
			.Offsetof => {
				push_str(a, buf, "@of.offset(");
				let lhs = a.expr_lhs(id);
				if lhs.is_valid() {
					write_expr(self, buf, lhs, max_depth, depth + 1);
				} else {
					write_typeref(a, buf, a.expr_layout_type(id));
				}
				push_str(a, buf, ", .");
				push_str(a, buf, a.expr_member(id));
				push_byte(a, buf, ')');
			}
			.TypeValue => {
				push_str(a, buf, "@of.type(");
				write_typeref(a, buf, a.expr_layout_type(id));
				push_byte(a, buf, ')');
			}
			.NameOfTag => {
				push_str(a, buf, "@of.name.tag(");
				write_expr(self, buf, a.expr_lhs(id), max_depth, depth + 1);
				push_byte(a, buf, ')');
			}
			.SrcFile => push_str(a, buf, "@src.file()"),
			.SrcLine => push_str(a, buf, "@src.line()"),
			.SrcFn => push_str(a, buf, "@src.fn()"),
			.SrcColumn => push_str(a, buf, "@src.column()"),
			.RtTrap => push_str(a, buf, "@rt.trap()"),
			.ModEntry => push_str(a, buf, "@of.mod.entry()"),
			.VariadicSplice => push_str(a, buf, "..."),
			.If => push_str(a, buf, "if ..."),
			.Match => push_str(a, buf, "match ..."),
			.Block => push_str(a, buf, "{ ... }"),
			_ => push_str(a, buf, "<expr>")
		}
		if paren {
			push_byte(a, buf, ')');
		}
	}
}

fn sema_numeric_compatible(
	a *front.aosoa.AoSoAContext,
	expected ?*mut middle.types.StType,
	is_float_lit bool
) bool {
	if is_ty.numeric_compatible(expected, is_float_lit) {
		return true;
	}
	if expected == null {
		return false;
	}
	let u *mut middle.types.StType = middle.types.underlying(expected);
	if u.kind == middle.types.TypeKind.TypeParam && u.generic_param_id != 0 {
		if is_float_lit {
			return middle.sema.generics.type_param.all.float(
				a,
				.{ raw = u.generic_param_id }
			);
		}
		return middle.sema.generics.type_param.all.arith(a, .{ raw = u.generic_param_id });
	}
	false
}

fn report_mutability_edit(
	state *mut front.log.DiagState,
	loc front.log.SourceLoc,
	message []u8,
	label []u8,
	declaration front.log.SourceLoc,
	hint []u8,
	replacement []u8,
	edit_loc front.log.SourceLoc
) {
	let notes [1]front.log.RelatedNote = [front.log.RelatedNote.at(label, declaration)];
	let edits [1]front.log.SourceEdit = [.{
		span = front.log.SourceSpan.from_loc(edit_loc),
		replacement = replacement
	}];
	let suggestions [1]front.log.Suggestion = [.{
		message = hint,
		applicability = .MaybeIncorrect,
		edits = edits[0..1]
	}];
	let mut diag front.log.Diagnostic = front.log.Diagnostic.make(
		.Error,
		.ImmutableAssignment,
		message,
		front.log.SourceSpan.from_loc(loc)
	);
	diag.related = notes[0..1];
	diag.suggestions = suggestions[0..1];
	front.log.emit(state, diag);
}

fn index_counter_loop(a *front.aosoa.AoSoAContext, e front.aosoa.ExprId) front.aosoa.StmtId {
	if e.is_null() {
		return front.aosoa.null_id.STMT;
	}
	match a.expr_kind(e) {
		.Ident => {
			let symbol ?*opaque = a.expr_sema_sym(e);
			if symbol != null {
				let sym = symbol cast *middle.symbol.Symbol;
				return sym.runtime_loop;
			}
		}
		.Unary => return index_counter_loop(a, a.expr_rhs(e)),
		.Cast | .Mutcast | .Member => return index_counter_loop(a, a.expr_lhs(e)),
		.Binary | .Index => {
			let loop = index_counter_loop(a, a.expr_lhs(e));
			if loop.is_valid() {
				return loop;
			}
			return index_counter_loop(a, a.expr_rhs(e));
		}
		_ => {}
	}
	front.aosoa.null_id.STMT
}

mod pure_local {
	/// Returns true if `e` is a pointer strictly derived from local storage.
	pub fn ptr(ctx *mut SemaContext, e front.aosoa.ExprId) bool {
		if e.is_null() {
			return false;
		}
		let a *front.aosoa.AoSoAContext = ctx.aosoa;
		match a.expr_kind(e) {
			.AddrOf => return expr(ctx, a.expr_lhs(e)),
			.Cast | .Mutcast => return ptr(ctx, a.expr_lhs(e)),
			.Ident => {
				let ssym ?*opaque = a.expr_sema_sym(e);
				if ssym != null {
					let sym = ssym cast *middle.symbol.Symbol;
					return sym.is_local_ptr;
				}
				return false;
			}
			_ => return false
		}
	}

	/// Returns true if `e` is a local-storage lvalue (never external or volatile memory).
	pub fn expr(ctx *mut SemaContext, e front.aosoa.ExprId) bool {
		if e.is_null() {
			return false;
		}
		let a *front.aosoa.AoSoAContext = ctx.aosoa;
		match a.expr_kind(e) {
			.Ident => {
				let ssym ?*opaque = a.expr_sema_sym(e);
				if ssym != null {
					let sym = ssym cast *middle.symbol.Symbol;
					return (sym.kind == middle.symbol.SymKind.Var
						|| sym.kind == middle.symbol.SymKind.Const
						|| sym.kind == middle.symbol.SymKind.Param)
						&& !sym.glob.is_valid() && !sym.is_static;
				}
				return false;
			}
			.Member | .TupleIndex => {
				let lhs = a.expr_lhs(e);
				let ty_raw ?*opaque = a.expr_sema_ty(lhs);
				if ty_raw != null {
					let ty = (ty_raw mutcast) cast *mut middle.types.StType;
					let u = middle.types.underlying(ty);
					if u.kind == middle.types.TypeKind.Pointer {
						return !u.is_volatile && ptr(ctx, lhs);
					}
				}
				return expr(ctx, lhs);
			}
			.Index => {
				let lhs = a.expr_lhs(e);
				let ty_raw ?*opaque = a.expr_sema_ty(lhs);
				if ty_raw != null {
					let ty = (ty_raw mutcast) cast *mut middle.types.StType;
					let u = middle.types.underlying(ty);
					if u.kind == middle.types.TypeKind.Pointer
						|| u.kind == middle.types.TypeKind.Slice {
						return !u.is_volatile && ptr(ctx, lhs);
					}
				}
				return expr(ctx, lhs);
			}
			.Deref => {
				let lhs = a.expr_lhs(e);
				let ty_raw ?*opaque = a.expr_sema_ty(lhs);
				if ty_raw != null {
					let ty = (ty_raw mutcast) cast *mut middle.types.StType;
					let u = middle.types.underlying(ty);
					if u.is_volatile {
						return false;
					}
				}
				return ptr(ctx, lhs);
			}
			_ => return false
		}
	}
}

impl SemaContext {
	fn typeref_uses_gparams(
		a *front.aosoa.AoSoAContext,
		tr front.aosoa.TypeRefId,
		gparams front.aosoa.SpanU32
	) bool {
		if tr.is_null() {
			return false;
		}
		let kind = a.typeref_kind(tr);
		if kind == .Named {
			let p = a.typeref_path(tr);
			if p.len == 1 {
				let nm []u8 = a.str(.{ raw = a.span_get(p, 0) });
				for let mut gi usize = 0; gi < (gparams.len cast usize); gi += 1 {
					let gp front.aosoa.GenericParamId = .{ raw = a.span_get(gparams, gi) };
					if std.str.eq(a.gparam_name(gp), nm) {
						return true;
					}
				}
			}
			let ga = a.typeref_generic_args(tr);
			for let mut i usize = 0; i < (ga.len cast usize); i += 1 {
				if typeref_uses_gparams(a, .{ raw = a.span_get(ga, i) }, gparams) {
					return true;
				}
			}
			return false;
		}
		if kind == .Pointer || kind == .Slice || kind == .Array {
			return typeref_uses_gparams(a, a.typeref_base(tr), gparams);
		}
		false
	}

	fn min_required_args(self *SemaContext, fn_d front.aosoa.FnDeclId) usize {
		if fn_d.is_null() {
			return 0;
		}
		let a *front.aosoa.AoSoAContext = self.aosoa;
		let params = a.fn_params(fn_d);
		let mut req usize = 0;
		for let mut i usize = 0; i < (params.len cast usize); i += 1 {
			let pid front.aosoa.ParamId = .{ raw = a.span_get(params, i) };
			if a.param_default(pid).is_valid() {
				break;
			}
			req += 1;
		}
		req
	}

	fn fn_accepts_arg_count(
		self *SemaContext,
		fn_d front.aosoa.FnDeclId,
		is_variadic bool,
		arg_len usize
	) bool {
		if fn_d.is_null() {
			return false;
		}
		let total = self.aosoa.fn_params(fn_d).len cast usize;
		let min_req = self.min_required_args(fn_d);
		if is_variadic {
			return arg_len >= min_req;
		}
		arg_len >= min_req && arg_len <= total
	}

	fn materialize_default_args(
		self *mut SemaContext,
		call_e front.aosoa.ExprId,
		callee *middle.symbol.Symbol,
		callee_ty *mut middle.types.StType,
		arg_len usize,
		param_off usize
	) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		if callee.fn_decl.is_null() {
			return;
		}
		let fn_d = callee.fn_decl;
		let params = a.fn_params(fn_d);
		let total_params = params.len cast usize;
		let provided_total = arg_len + param_off;
		if provided_total >= total_params {
			a.set_expr_default_args(call_e, .{ start = 0, len = 0 });
			return;
		}
		let prev_subst = self.generic_subst.len;
		let prev_self = self.current_self_ty;
		let prev_mod = self.current_mod_path;
		let prev_imp = self.in_imported_mod;
		for let mut gi usize = 0; gi < self.generic_fns.len; gi += 1 {
			let inst = self.generic_fns.data[gi];
			if (inst.sym cast *middle.symbol.Symbol) == callee {
				for let mut si usize = 0; si < inst.substitutions.len; si += 1 {
					let _ = self.generic_subst.push(&a.arena, inst.substitutions.data[si]);
				}
				self.current_self_ty = inst.self_ty;
				break;
			}
		}
		if callee.mod_path.len > 0 {
			self.current_mod_path = &callee.mod_path;
		} else {
			self.current_mod_path = null;
		}
		self.in_imported_mod = callee.is_imported;
		let saved_scopes = self.scopes.scopes;
		let prev_local_min = self.local_scope_min_depth;
		self.scopes.scopes = front.aosoa.PtrList<middle.symbol.Scope>.empty();
		if saved_scopes.len > 0 {
			let _ = self.scopes.scopes.push(&a.arena, saved_scopes.data[0]);
		}
		self.local_scope_min_depth = self.scopes.scopes.len;
		let _ = self.scopes.enter();
		let mut def_buf front.aosoa.ValList<u32> = front.aosoa.ValList<u32>.empty();
		for let mut pi usize = 0; pi < total_params; pi += 1 {
			let pid front.aosoa.ParamId = .{ raw = a.span_get(params, pi) };
			let pname []u8 = a.param_name(pid);
			let pty *mut middle.types.StType = if pi < callee_ty.fn_params.len {
				callee_ty.fn_params.data[pi]
			} else {
				self.resolve_type(a.param_ty(pid))
			};
			if pi >= provided_total {
				let orig_def = a.param_default(pid);
				let cloned_def = front.aosoa.clone.expr(a, orig_def);
				if cloned_def.is_valid() {
					let _ = self.check_expr(cloned_def, pty);
				}
				let _ = def_buf.push(&a.arena, cloned_def.raw);
			}
			if !std.str.eq(pname, "_") {
				let mut psym middle.symbol.Symbol = middle.symbol.Symbol.new(
					middle.symbol.SymKind.Param,
					pname,
					a.param_loc(pid)
				);
				psym.ty = pty;
				psym.is_mutable = a.param_flag(pid, front.aosoa.attr_flag.param.MUTABLE);
				let _ = self.scopes.define(psym);
			}
		}
		a.set_expr_default_args(call_e, a.push_u32_span(def_buf.data[0..def_buf.len]));
		def_buf.free_array();
		self.scopes.leave();
		self.scopes.scopes.free_array();
		self.scopes.scopes = saved_scopes;
		self.local_scope_min_depth = prev_local_min;
		self.generic_subst.len = prev_subst;
		self.current_self_ty = prev_self;
		self.current_mod_path = prev_mod;
		self.in_imported_mod = prev_imp;
	}

	fn score_overload_candidate(
		self *mut SemaContext,
		cand *mut middle.symbol.Symbol,
		arg_tys *front.aosoa.PtrList<middle.types.StType>
	) isize {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		if cand.kind != middle.symbol.SymKind.Fn || !cand.fn_decl.is_valid() {
			return -1;
		}
		let cand_params = a.fn_params(cand.fn_decl);
		let arg_len = arg_tys.len;
		let is_var = a.fn_flag(cand.fn_decl, front.aosoa.decl_flag.fn_decl.VARIADIC);
		if !self.fn_accepts_arg_count(cand.fn_decl, is_var, arg_len) {
			return -1;
		}
		let cand_gparams = a.fn_generic_params(cand.fn_decl);
		if cand_gparams.len == 0 {
			let cu *mut middle.types.StType = middle.types.underlying(self.symbol_type(cand));
			if cu.kind != middle.types.TypeKind.Function {
				return -1;
			}
			for let mut pi usize = 0; pi < arg_len && pi < cu.fn_params.len; pi += 1 {
				if !middle.types.is_ty.assignable(cu.fn_params.data[pi], arg_tys.data[pi]) {
					return -1;
				}
			}
			return 100;
		}
		let mut score isize = 0;
		let gi_len = cand_gparams.len cast usize;
		for let mut gi usize = 0; gi < gi_len; gi += 1 {
			let gp front.aosoa.GenericParamId = .{ raw = a.span_get(cand_gparams, gi) };
			let mut inf ?*mut middle.types.StType = null;
			let gp_name []u8 = a.gparam_name(gp);
			for let mut pi usize = 0; pi < (cand_params.len cast usize) && pi < arg_len; pi += 1 {
				let prm front.aosoa.ParamId = .{ raw = a.span_get(cand_params, pi) };
				inf = infer.param.ty(a, gp_name, a.param_ty(prm), arg_tys.data[pi]);
				if inf != null {
					break;
				}
			}
			if inf != null {
				if !middle.sema.generics.type_set_constraint.matches(a, gp, inf) {
					return -1;
				}
			}
			if a.gparam_type_set(gp).len > 0 {
				score += 10;
			}
			if a.gparam_trait_bounds(gp).len > 0 {
				score += 10;
			}
		}
		for let mut pi usize = 0; pi < (cand_params.len cast usize) && pi < arg_len; pi += 1 {
			let prm front.aosoa.ParamId = .{ raw = a.span_get(cand_params, pi) };
			let ptr = a.param_ty(prm);
			if !typeref_uses_gparams(a, ptr, cand_gparams) {
				let pty *mut middle.types.StType = self.resolve_type(ptr);
				if !middle.types.is_ty.assignable(pty, arg_tys.data[pi]) {
					return -1;
				}
				score += 20;
			}
		}
		score
	}

	fn check_macro_expansion(
		self *mut Self,
		sym *middle.symbol.Symbol,
		fn_type *mut middle.types.StType,
		call front.aosoa.ExprId,
		raw_args front.aosoa.SpanU32
	) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		if !self.flushing_deferred_macros && self.inferred_lit_syms.len > 0 {
			for let mut ai usize = 0; ai < (raw_args.len cast usize); ai += 1 {
				let ae front.aosoa.ExprId = .{ raw = a.span_get(raw_args, ai) };
				if ae.is_null() {
					continue;
				}
				let sty ?*opaque = a.expr_sema_ty(ae);
				if sty != null {
					let st *mut middle.types.StType = (sty mutcast) cast *mut middle.types.StType;
					if st.kind == .IntLit || st.kind == .FloatLit {
						let entry DeferredMacroCall = .{
							sym = sym,
							fn_type = fn_type,
							call = call,
							raw_args = raw_args,
							self_ty = self.current_self_ty
						};
						let _ = self.deferred_macro_calls.push(&a.arena, entry);
						return;
					}
				}
			}
		}
		let mut args = raw_args;
		let mut has_splice = false;
		for let mut ai usize = 0; ai < (raw_args.len cast usize); ai += 1 {
			let ae front.aosoa.ExprId = .{ raw = a.span_get(raw_args, ai) };
			if ae.is_valid() && a.expr_kind(ae) == .VariadicSplice {
				has_splice = true;
				break;
			}
		}
		let method_off usize = if a.expr_flag(call, front.aosoa.expr_flag.is_call.METHOD) {
			1
		} else {
			0
		};
		if has_splice {
			let mut flat = front.aosoa.ValList<u32>.empty();
			defer flat.free_array();
			for let mut ai usize = 0; ai < (raw_args.len cast usize); ai += 1 {
				let ae front.aosoa.ExprId = .{ raw = a.span_get(raw_args, ai) };
				if ae.is_valid() && a.expr_kind(ae) == .VariadicSplice {
					let pack_len usize =
						if (self.macro_varargs.len cast usize) > self.macro_fixed_argc {
						(self.macro_varargs.len cast usize) - self.macro_fixed_argc
					} else {
						0
					};
					for let mut vi usize = 0; vi < pack_len; vi += 1 {
						let idx_e = a.alloc_expr(.Index, a.expr_loc(ae));
						let idx_lit = a.alloc_expr(.IntLit, a.expr_loc(ae));
						a.set_expr_int_val(idx_lit, vi cast u64);
						a.set_expr_lhs(idx_e, front.aosoa.clone.expr(a, ae));
						a.set_expr_rhs(idx_e, idx_lit);
						a.set_variadic_index(idx_e, vi);
						let va_expr front.aosoa.ExprId = .{
							raw = a.span_get(self.macro_varargs, self.macro_fixed_argc + vi)
						};
						if va_expr.is_valid() {
							let va_ty ?*opaque = a.expr_sema_ty(va_expr);
							if va_ty != null {
								a.set_expr_sema_ty(idx_e, va_ty);
							}
						}
						let _ = flat.push(&a.arena, idx_e.raw);
					}
				} else {
					let _ = flat.push(&a.arena, ae.raw);
				}
			}
			args = a.push_u32_span(flat.data[0..flat.len]);
			let call_sp = if method_off <= flat.len {
				a.push_u32_span(flat.data[method_off..flat.len])
			} else {
				args
			};
			a.set_expr_args(call, call_sp);
		}
		let fd = sym.fn_decl;
		let body = front.aosoa.clone.stmt(a, a.fn_body(fd));
		if body.is_null() {
			return;
		}
		let params = a.fn_params(fd);
		let fixed = params.len cast usize;
		let prev_yield ?*mut middle.types.StType = self.current_yield_ty;
		let prev_in_yield = self.in_yield_scope;
		let prev_yield_inf ?*mut middle.types.StType = self.yield_inferred_ty;
		let prev_imported = self.in_imported_mod;
		let prev_variadic = self.macro_varargs;
		let prev_fixed = self.macro_fixed_argc;
		let prev_loop = self.checking_loop;
		let prev_subst = self.generic_subst.len;
		let prev_self_ty ?*mut middle.types.StType = self.current_self_ty;
		let prev_has_macro_loc = self.has_macro_call_loc;
		let prev_macro_loc = self.macro_call_loc;
		let ret *mut middle.types.StType = fn_type.return_type();

		let caller_scope_depth = self.scopes.scopes.len;
		let prev_local_min = self.local_scope_min_depth;
		if self.local_scope_min_depth > caller_scope_depth {
			self.local_scope_min_depth = caller_scope_depth;
		}
		let _ = self.scopes.enter();
		let macro_self ?*mut middle.types.StType = self.find_macro_self_ty(sym);
		if macro_self != null {
			self.current_self_ty = macro_self;
		}
		self.push_macro_substitutions(sym);
		if self.generic_subst.len > prev_subst {
			self.bind_const_parameters(prev_subst, a.fn_loc(fd));
		}
		self.in_yield_scope = true;
		self.current_yield_ty = ret;
		self.yield_inferred_ty = null;
		self.macro_varargs = args;
		self.macro_fixed_argc = fixed;
		self.checking_loop = front.aosoa.null_id.STMT;
		if sym.loc.file.len > 0 && !std.str.eq(sym.loc.file, a.expr_loc(call).file) {
			self.in_imported_mod = true;
		}
		if !self.has_macro_call_loc {
			self.has_macro_call_loc = true;
			self.macro_call_loc = a.expr_loc(call);
		}
		for let mut i usize = 0; i < fixed; i += 1 {
			let param front.aosoa.ParamId = .{ raw = a.span_get(params, i) };
			let mut local middle.symbol.Symbol =
				middle.symbol.Symbol.new(.Param, a.param_name(param), a.param_loc(param));
			local.ty = if i < fn_type.fn_params.len {
				fn_type.fn_params.data[i]
			} else {
				self.tx.unit_t
			};
			if i < (args.len cast usize) {
				let arg front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
				if arg.is_valid() {
					local.macro_arg_expr = arg;
					local.macro_arg_scope_depth = caller_scope_depth;
					if a.expr_kind(arg) == .StringLit {
						local.comptime_str_val = a.expr_str_val(arg);
						local.loc = a.expr_loc(arg);
						if !a.expr_flag(arg, front.aosoa.expr_flag.is_kind.CSTRING) {
							local.has_const_value = true;
							local.const_value_is_str = true;
						}
					} else {
						let cv = self.eval_const(arg);
						if cv.kind == .Str {
							local.has_const_value = true;
							local.const_value_is_str = true;
							local.comptime_str_val = cv.str_val;
							local.loc = a.expr_loc(arg);
						}
					}
				}
			}
			let _ = self.scopes.define(local);
		}
		let _ = self.check_block_value(body, ret);
		a.set_macro_body(call, body);

		self.scopes.leave();
		self.local_scope_min_depth = prev_local_min;
		self.generic_subst.len = prev_subst;
		self.current_self_ty = prev_self_ty;
		self.checking_loop = prev_loop;
		self.macro_varargs = prev_variadic;
		self.macro_fixed_argc = prev_fixed;
		self.current_yield_ty = prev_yield;
		self.in_yield_scope = prev_in_yield;
		self.yield_inferred_ty = prev_yield_inf;
		self.in_imported_mod = prev_imported;
		self.has_macro_call_loc = prev_has_macro_loc;
		self.macro_call_loc = prev_macro_loc;
		if (args.len cast usize) > fixed {
			let call_fixed = if fixed >= method_off { fixed - method_off } else { 0 };
			self.instantiate_variadic_mappers_stmt(body, call, call_fixed);
		}
	}

	fn symbol_type(
		self *SemaContext,
		sym *middle.symbol.Symbol
	) *mut middle.types.StType {
		let ty ?*mut middle.types.StType = sym.ty;
		if ty != null {
			return ty;
		}
		self.tx.poison_t
	}

	fn check_macro_call_sigil(
		self *mut SemaContext,
		is_macro_call bool,
		callee_sym ?*middle.symbol.Symbol,
		loc front.log.SourceLoc
	) {
		let mut is_macro = false;
		if callee_sym != null {
			is_macro = callee_sym.kind == middle.symbol.SymKind.Fn
				&& callee_sym.fn_decl.is_valid()
				&& self.aosoa.fn_flag(callee_sym.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO);
		}
		if is_macro && !is_macro_call {
			front.log.report(
				self.diag,
				front.log.Level.Error,
				loc,
				"macro must be invoked with '!'",
				front.log.DiagCode.InvalidCall
			);
		} else if !is_macro && is_macro_call {
			front.log.report(
				self.diag,
				front.log.Level.Error,
				loc,
				"cannot invoke non-macro with '!'",
				front.log.DiagCode.InvalidCall
			);
		}
	}

	fn bind_inferred_lit_stmt(
		self *mut SemaContext,
		s front.aosoa.StmtId,
		target *mut middle.types.StType
	) {
		if s.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		if a.stmt_expands(s) {
			self.bind_inferred_lit_stmt(a.expansion(s), target);
			return;
		}
		match a.stmt_kind(s) {
			.Block => {
				let tail = a.stmt_tail_expr(s);
				if tail.is_valid() {
					self.bind_inferred_lit(tail, target);
				}
			}
			.If => {
				self.bind_inferred_lit_stmt(a.stmt_then_block(s), target);
				self.bind_inferred_lit_stmt(a.stmt_else_block(s), target);
			}
			.Match => {
				let arms = a.stmt_arms(s);
				for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
					let arm front.aosoa.MatchArmId = .{ raw = a.span_get(arms, i) };
					self.bind_inferred_lit_stmt(a.match_arm_body(arm), target);
				}
			}
			_ => {}
		}
	}

	/// Records an unresolved literal-typed expression associated with `sym`.
	pub fn record_inferred_lit_expr(
		self *mut SemaContext,
		sym *mut middle.symbol.Symbol,
		e front.aosoa.ExprId
	) {
		if e.is_null() {
			return;
		}
		let entry InferredLitExpr = .{ sym = sym, expr = e };
		let _ = self.inferred_lit_exprs.push(&self.aosoa.arena, entry);
	}

	/// Records a bidirectional type-equality edge between two literal expressions.
	pub fn record_inferred_lit_edge(
		self *mut SemaContext,
		a_e front.aosoa.ExprId,
		b_e front.aosoa.ExprId
	) {
		if a_e.is_null() || b_e.is_null() || a_e.raw == b_e.raw {
			return;
		}
		let edge InferredLitEdge = .{ a = a_e, b = b_e };
		let _ = self.inferred_lit_edges.push(&self.aosoa.arena, edge);
	}

	fn bind_inferred_lit_node(
		self *mut SemaContext,
		e front.aosoa.ExprId,
		target *mut middle.types.StType,
		sym_wl *mut front.aosoa.PtrList<middle.symbol.Symbol>,
		expr_wl *mut front.aosoa.ValList<u32>
	) {
		if e.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let sty ?*opaque = a.expr_sema_ty(e);
		if sty != null {
			let cur *mut middle.types.StType = (sty mutcast) cast *mut middle.types.StType;
			if cur.kind != middle.types.TypeKind.IntLit
				&& cur.kind != middle.types.TypeKind.FloatLit {
				return;
			}
		}
		a.set_expr_sema_ty(e, target cast *opaque);
		let _ = expr_wl.push(&a.arena, e.raw);
		let k = a.expr_kind(e);
		let ssym ?*opaque = a.expr_sema_sym(e);
		if k == front.aosoa.ExprKind.Ident && ssym != null {
			let sym *mut middle.symbol.Symbol = (ssym mutcast) cast *mut middle.symbol.Symbol;
			let cur_sym_ty ?*mut middle.types.StType = sym.ty;
			let was_lit bool = cur_sym_ty != null
				&& (cur_sym_ty.kind == middle.types.TypeKind.IntLit
				|| cur_sym_ty.kind == middle.types.TypeKind.FloatLit);
			sym.ty = target;
			if was_lit {
				let _ = sym_wl.push(&a.arena, sym);
			}
			if sym.inferred_var.is_valid() {
				a.set_var_inferred_ty(sym.inferred_var, target cast *opaque);
				let vinit = a.var_init(sym.inferred_var);
				if vinit.is_valid() {
					self.bind_inferred_lit_node(vinit, target, sym_wl, expr_wl);
				}
			}
		} else if k == front.aosoa.ExprKind.Binary {
			self.bind_inferred_lit_node(a.expr_lhs(e), target, sym_wl, expr_wl);
			self.bind_inferred_lit_node(a.expr_rhs(e), target, sym_wl, expr_wl);
		} else if k == front.aosoa.ExprKind.Unary {
			self.bind_inferred_lit_node(a.expr_rhs(e), target, sym_wl, expr_wl);
		} else if k == front.aosoa.ExprKind.Block
			|| k == front.aosoa.ExprKind.If
			|| k == front.aosoa.ExprKind.Match {
			self.bind_inferred_lit_stmt(a.expr_block(e), target);
		}
	}

	/// Executes `bind_inferred_lit`.
	pub fn bind_inferred_lit(
		self *mut SemaContext,
		e front.aosoa.ExprId,
		target *mut middle.types.StType
	) {
		if e.is_null() || target.kind == .IntLit || target.kind == .FloatLit
			|| middle.types.is_ty.poison(target) {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let mut sym_wl front.aosoa.PtrList<middle.symbol.Symbol> =
			front.aosoa.PtrList<middle.symbol.Symbol>.empty();
		let mut expr_wl = front.aosoa.ValList<u32>.empty();
		defer sym_wl.free_array();
		defer expr_wl.free_array();
		self.bind_inferred_lit_node(e, target, &sym_wl, &expr_wl);
		let mut si usize = 0;
		let mut ei usize = 0;
		for si < sym_wl.len || ei < expr_wl.len {
			if si < sym_wl.len {
				let sym *mut middle.symbol.Symbol = sym_wl.data[si];
				si += 1;
				for let mut i usize = 0; i < self.inferred_lit_exprs.len; i += 1 {
					let entry = self.inferred_lit_exprs.data[i];
					if (entry.sym cast *middle.symbol.Symbol) == (sym cast *middle.symbol.Symbol) {
						self.bind_inferred_lit_node(entry.expr, target, &sym_wl, &expr_wl);
					}
				}
			} else {
				let ex = expr_wl.data[ei];
				ei += 1;
				for let mut i usize = 0; i < self.inferred_lit_exprs.len; i += 1 {
					let entry = self.inferred_lit_exprs.data[i];
					if entry.expr.raw == ex {
						let esym *mut middle.symbol.Symbol = entry.sym;
						let esym_ty ?*mut middle.types.StType = esym.ty;
						if esym_ty != null
							&& (esym_ty.kind == middle.types.TypeKind.IntLit
							|| esym_ty.kind == middle.types.TypeKind.FloatLit) {
							esym.ty = target;
							let _ = sym_wl.push(&a.arena, esym);
							if esym.inferred_var.is_valid() {
								a.set_var_inferred_ty(esym.inferred_var, target cast *opaque);
								let vinit = a.var_init(esym.inferred_var);
								if vinit.is_valid() {
									self.bind_inferred_lit_node(vinit, target, &sym_wl, &expr_wl);
								}
							}
						}
					}
				}
				for let mut i usize = 0; i < self.inferred_lit_edges.len; i += 1 {
					let edge = self.inferred_lit_edges.data[i];
					if edge.a.raw == ex {
						self.bind_inferred_lit_node(edge.b, target, &sym_wl, &expr_wl);
					} else if edge.b.raw == ex {
						self.bind_inferred_lit_node(edge.a, target, &sym_wl, &expr_wl);
					}
				}
			}
		}
	}

	/// Validates `const fn` call rules and evaluates `const fn` calls at compile time.
	fn finalize_call_const_check(
		self *mut SemaContext,
		e front.aosoa.ExprId,
		ret_ty *mut middle.types.StType
	) *mut middle.types.StType {
		let a = self.aosoa;
		let lhs = a.expr_lhs(e);
		let resolved ?*opaque = if lhs.is_valid() { a.expr_sema_sym(lhs) } else { null };
		let mut sym ?*middle.symbol.Symbol = null;
		if resolved != null {
			sym = (resolved mutcast) cast *mut middle.symbol.Symbol;
		}
		let is_cfn = sym != null && sym.kind == middle.symbol.SymKind.Fn
			&& sym.fn_decl.is_valid()
			&& a.fn_flag(sym.fn_decl, front.aosoa.decl_flag.fn_decl.CONST);
		let is_macro = sym != null && sym.kind == middle.symbol.SymKind.Fn
			&& sym.fn_decl.is_valid()
			&& a.fn_flag(sym.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO);
		if self.in_const_fn {
			if !is_cfn && !is_macro {
				front.log.report(
					self.diag,
					front.log.Level.Error,
					a.expr_loc(e),
					"`const fn` cannot call non-`const` function",
					front.log.DiagCode.InvalidConstant
				);
			}
			return ret_ty;
		}
		if is_cfn && !middle.types.is_ty.poison(ret_ty)
			&& !(self.in_generic_def && self.expr_depends_on_generic(e)) {
			let cv = ct.eval.expr(self, e, null, ret_ty, 0);
			if cv.kind == CtKind.Invalid {
				front.log.report(
					self.diag,
					front.log.Level.Error,
					a.expr_loc(e),
					"call to `const fn` cannot be evaluated at compile time",
					front.log.DiagCode.InvalidConstant
				);
			}
		}
		ret_ty
	}

	/// Rejects using a `const fn` as a runtime function-pointer value.
	pub fn reject_const_fn_value(self *mut SemaContext, e front.aosoa.ExprId) {
		if e.is_null() {
			return;
		}
		let a = self.aosoa;
		let k = a.expr_kind(e);
		if k != front.aosoa.ExprKind.Ident && k != front.aosoa.ExprKind.Member {
			return;
		}
		let s ?*opaque = a.expr_sema_sym(e);
		if s == null {
			return;
		}
		let sym = s cast *middle.symbol.Symbol;
		if sym.kind == middle.symbol.SymKind.Fn && sym.fn_decl.is_valid()
			&& a.fn_flag(sym.fn_decl, front.aosoa.decl_flag.fn_decl.CONST) {
			front.log.report(
				self.diag,
				front.log.Level.Error,
				a.expr_loc(e),
				"cannot take the address or value of a `const fn`",
				front.log.DiagCode.InvalidConstant
			);
		}
	}

	fn is_packed_lvalue(self *mut SemaContext, e front.aosoa.ExprId) bool {
		let a = self.aosoa;
		let k = a.expr_kind(e);
		if k == front.aosoa.ExprKind.Member || k == front.aosoa.ExprKind.Index {
			let lhs = a.expr_lhs(e);
			let raw_base ?*opaque = a.expr_sema_ty(lhs);
			if raw_base != null {
				let base *mut middle.types.StType =
					(raw_base mutcast) cast *mut middle.types.StType;
				let u *mut middle.types.StType = middle.types.underlying(base);
				if u.is_packed {
					return true;
				}
				if u.kind == middle.types.TypeKind.Struct
					|| u.kind == middle.types.TypeKind.Union
					|| u.kind == middle.types.TypeKind.Array {
					return self.is_packed_lvalue(lhs);
				}
			}
		}
		false
	}

	fn is_valid_atomic_elem_type(
		a *front.aosoa.AoSoAContext,
		k front.aosoa.ExprKind,
		elem_u *mut middle.types.StType
	) bool {
		if elem_u.kind == middle.types.TypeKind.TypeParam {
			return middle.sema.generics.type_param.supports_atomic(
				a,
				.{ raw = elem_u.generic_param_id },
				k
			);
		}
		let is_int bool = (elem_u.kind == middle.types.TypeKind.UInt
			|| elem_u.kind == middle.types.TypeKind.SInt)
			&& (elem_u.width == 8 || elem_u.width == 16 || elem_u.width == 32
				|| elem_u.width == 64);
		if k == front.aosoa.ExprKind.AtomicFetchAdd
			|| k == front.aosoa.ExprKind.AtomicFetchSub {
			return is_int;
		}
		if k == front.aosoa.ExprKind.AtomicFetchAnd
			|| k == front.aosoa.ExprKind.AtomicFetchOr
			|| k == front.aosoa.ExprKind.AtomicFetchXor {
			return is_int || elem_u.kind == middle.types.TypeKind.Bool;
		}
		is_int || elem_u.kind == middle.types.TypeKind.Bool
			|| elem_u.kind == middle.types.TypeKind.Pointer
	}

	fn atomic_ord_strength(ord front.aosoa.AtomicOrdering) u8 {
		match ord {
			.Relaxed => 1,
			.Acquire => 2,
			.Release => 2,
			.AcqRel => 3,
			.SeqCst => 4,
			_ => 0
		}
	}

	fn validate_atomic_orderings(
		self *mut SemaContext,
		e front.aosoa.ExprId,
		k front.aosoa.ExprKind,
		eloc front.log.SourceLoc
	) {
		let a = self.aosoa;
		let ord = a.expr_atomic_ord(e);
		let mut fail_ord = a.expr_atomic_fail_ord(e);
		if ord == front.aosoa.AtomicOrdering.Invalid
			|| fail_ord == front.aosoa.AtomicOrdering.Invalid {
			return;
		}
		if k == front.aosoa.ExprKind.AtomicFence {
			if ord == front.aosoa.AtomicOrdering.Relaxed {
				front.log.report(
					self.diag,
					front.log.Level.Error,
					eloc,
					"@atomic.fence ordering cannot be `relaxed`",
					front.log.DiagCode.InvalidCall
				);
			}
			return;
		}
		if k == front.aosoa.ExprKind.AtomicLoad {
			if ord == front.aosoa.AtomicOrdering.Release
				|| ord == front.aosoa.AtomicOrdering.AcqRel {
				front.log.report(
					self.diag,
					front.log.Level.Error,
					eloc,
					"@atomic.load ordering cannot be `release` or `acq_rel`",
					front.log.DiagCode.InvalidCall
				);
			}
			return;
		}
		if k == front.aosoa.ExprKind.AtomicStore {
			if ord == front.aosoa.AtomicOrdering.Acquire
				|| ord == front.aosoa.AtomicOrdering.AcqRel {
				front.log.report(
					self.diag,
					front.log.Level.Error,
					eloc,
					"@atomic.store ordering cannot be `acquire` or `acq_rel`",
					front.log.DiagCode.InvalidCall
				);
			}
			return;
		}
		if k == front.aosoa.ExprKind.AtomicCas
			|| k == front.aosoa.ExprKind.AtomicCasWeak {
			if fail_ord == front.aosoa.AtomicOrdering.Unspecified {
				if ord == front.aosoa.AtomicOrdering.AcqRel {
					fail_ord = front.aosoa.AtomicOrdering.Acquire;
				} else if ord == front.aosoa.AtomicOrdering.Release {
					fail_ord = front.aosoa.AtomicOrdering.Relaxed;
				} else {
					fail_ord = ord;
				}
				a.set_expr_atomic_fail_ord(e, fail_ord);
			} else {
				if fail_ord == front.aosoa.AtomicOrdering.Release
					|| fail_ord == front.aosoa.AtomicOrdering.AcqRel {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						eloc,
						"@atomic.cas failure ordering cannot be `release` or `acq_rel`",
						front.log.DiagCode.InvalidCall
					);
				} else if atomic_ord_strength(fail_ord) > atomic_ord_strength(ord) {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						eloc,
						"@atomic.cas failure ordering cannot be stronger than success ordering",
						front.log.DiagCode.InvalidCall
					);
				}
			}
		}
	}

	fn check_atomic_builtin(
		self *mut SemaContext,
		e front.aosoa.ExprId,
		k front.aosoa.ExprKind,
		eloc front.log.SourceLoc
	) *mut middle.types.StType {
		let a = self.aosoa;
		self.validate_atomic_orderings(e, k, eloc);
		if k == front.aosoa.ExprKind.AtomicFence {
			return self.tx.unit_t;
		}
		let args = a.expr_args(e);
		let is_cas bool = k == front.aosoa.ExprKind.AtomicCas
			|| k == front.aosoa.ExprKind.AtomicCasWeak;
		let expected_args u32 = if k == front.aosoa.ExprKind.AtomicLoad {
			1
		} else if is_cas {
			3
		} else {
			2
		};
		if args.len != expected_args {
			for let mut i usize = 0; i < (args.len cast usize); i += 1 {
				let _ = self.check_expr(.{ raw = a.span_get(args, i) }, null);
			}
			return self.tx.poison_t;
		}

		let ptr_expr front.aosoa.ExprId = .{ raw = a.span_get(args, 0) };
		let ptr_ty *mut middle.types.StType = self.check_expr(ptr_expr, null);
		if middle.types.is_ty.poison(ptr_ty) {
			return self.tx.poison_t;
		}
		let ptr_u *mut middle.types.StType = middle.types.underlying(ptr_ty);
		if ptr_u.kind != middle.types.TypeKind.Pointer || ptr_u.is_nullable {
			front.log.report(
				self.diag,
				front.log.Level.Error,
				a.expr_loc(ptr_expr),
				"`@atomic` first argument must be a non-null pointer (`*T` or `*mut T`)",
				front.log.DiagCode.TypeMismatch
			);
			return self.tx.poison_t;
		}
		if k != front.aosoa.ExprKind.AtomicLoad && !ptr_u.is_mutable {
			front.log.report(
				self.diag,
				front.log.Level.Error,
				a.expr_loc(ptr_expr),
				"mutating `@atomic` operation requires a mutable pointer `*mut T`",
				front.log.DiagCode.TypeMismatch
			);
			return self.tx.poison_t;
		}
		if a.expr_kind(ptr_expr) == front.aosoa.ExprKind.AddrOf
			&& self.is_packed_lvalue(a.expr_lhs(ptr_expr)) {
			front.log.report(
				self.diag,
				front.log.Level.Error,
				a.expr_loc(ptr_expr),
				"cannot perform `@atomic` operation on a field of a `$mem.repr(packed)` struct",
				front.log.DiagCode.TypeMismatch
			);
			return self.tx.poison_t;
		}

		let elem_ty *mut middle.types.StType = ptr_u.base_type();
		let elem_u *mut middle.types.StType = middle.types.underlying(elem_ty);
		if !is_valid_atomic_elem_type(a, k, elem_u) {
			front.log.report(
				self.diag,
				front.log.Level.Error,
				a.expr_loc(ptr_expr),
				"unsupported pointee type for `@atomic` operation",
				front.log.DiagCode.TypeMismatch
			);
			return self.tx.poison_t;
		}

		for let mut i usize = 1; i < (expected_args cast usize); i += 1 {
			let val_expr front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
			let val_ty *mut middle.types.StType = self.check_expr(val_expr, elem_ty);
			if !middle.types.is_ty.poison(val_ty)
				&& !middle.types.is_ty.assignable(elem_ty, val_ty) {
				front.log.report(
					self.diag,
					front.log.Level.Error,
					a.expr_loc(val_expr),
					"`@atomic` value type does not match pointer element type",
					front.log.DiagCode.TypeMismatch
				);
			} else {
				self.bind_inferred_lit(val_expr, elem_ty);
			}
		}

		if k == front.aosoa.ExprKind.AtomicStore {
			return self.tx.unit_t;
		}
		if is_cas {
			return self.tx.bool_t;
		}
		elem_ty
	}

	fn resolve_member_method(
		self *mut SemaContext,
		e front.aosoa.ExprId,
		u *mut middle.types.StType,
		mem_name []u8,
		eloc front.log.SourceLoc
	) ?*mut middle.types.StType {
		let a = self.aosoa;
		for let mut ci usize = 0; ci < self.impl_consts.len; ci += 1 {
			let ice = self.impl_consts.data[ci];
			if middle.types.eq(ice.target_ty, u) && std.str.eq(ice.name, mem_name) {
				a.set_expr_sema_sym(e, ice.sym cast _);
				return self.symbol_type(ice.sym);
			}
		}
		let msym = self.lookup_impl_method(u, mem_name);
		if msym == null {
			return null;
		}
		let self_ty = self.current_self_ty;
		let in_own_impl = self_ty != null && middle.types.eq(self_ty, u);
		if !self.in_imported_mod && !in_own_impl && u.is_foreign && !msym.is_pub {
			let mut tb [64]u8;
			let tstr = middle.types.format(u, &tb[0], 64);
			let mut mb [160]u8;
			let mut mp usize = 0;
			put.buf.str(&mb[0], &mp, 160, "method `");
			put.buf.str(&mb[0], &mp, 160, mem_name);
			put.buf.str(&mb[0], &mp, 160, "` of `");
			put.buf.str(&mb[0], &mp, 160, tstr);
			put.buf.str(&mb[0], &mp, 160, "` is private");
			front.log.report(self.diag, .Error, eloc, mb[0..mp], .PrivateMember);
		}
		if msym.fn_decl.is_valid()
			&& a.fn_flag(msym.fn_decl, front.aosoa.decl_flag.fn_decl.CONST) {
			front.log.report(
				self.diag,
				.Error,
				eloc,
				"cannot take the address or value of a `const fn`",
				.InvalidConstant
			);
			return self.tx.poison_t;
		}
		msym.used = true;
		a.set_expr_sema_sym(e, msym cast _);
		self.symbol_type(msym)
	}

	/// Executes `check_expr`.
	pub fn check_expr(
		self *mut SemaContext,
		e front.aosoa.ExprId,
		expected ?*mut middle.types.StType
	) *mut middle.types.StType {
		if e.is_null() {
			return self.tx.unit_t;
		}
		let eff_expected ?*mut middle.types.StType = if expected != null
			&& (expected.kind == middle.types.TypeKind.IntLit
			|| expected.kind == middle.types.TypeKind.FloatLit) {
			null
		} else {
			expected
		};
		let mut ty *mut middle.types.StType = self.check_expr_inner(e, eff_expected);
		self.aosoa.set_expr_sema_ty(e, ty cast *opaque);
		if eff_expected != null {
			if (ty.kind == .IntLit || ty.kind == .FloatLit)
				&& sema_numeric_compatible(
					self.aosoa,
					eff_expected,
					ty.kind == middle.types.TypeKind.FloatLit
				) {
				self.bind_inferred_lit(e, eff_expected);
				ty = eff_expected;
			}
		}
		if (ty.kind == .IntLit || ty.kind == .FloatLit)
			&& self.aosoa.expr_kind(e) == front.aosoa.ExprKind.Ident {
			let ssym ?*opaque = self.aosoa.expr_sema_sym(e);
			if ssym != null {
				let sym *mut middle.symbol.Symbol = (ssym mutcast) cast *mut middle.symbol.Symbol;
				let sym_ty ?*mut middle.types.StType = sym.ty;
				if sym_ty != null && (sym_ty.kind == .IntLit || sym_ty.kind == .FloatLit) {
					self.record_inferred_lit_expr(sym, e);
				}
			}
		}
		ty
	}

	/// Executes `check_expr_inner` (check expr inner).
	pub fn check_expr_inner(
		self *mut SemaContext,
		e front.aosoa.ExprId,
		expected ?*mut middle.types.StType
	) *mut middle.types.StType {
		if e.is_null() {
			return self.tx.unit_t;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let ek = a.expr_kind(e);
		let eloc = a.expr_loc(e);
		match ek {
			.IntLit => {
				if expected != null {
					if sema_numeric_compatible(a, expected, false) {
						return expected;
					}
				}
				return self.tx.int_lit_t;
			}
			.FloatLit => {
				if expected != null {
					if sema_numeric_compatible(a, expected, true) {
						return expected;
					}
				}
				return self.tx.float_lit_t;
			}
			.BoolLit => return self.tx.bool_t,
			.CharLit => return self.tx.uint(8),
			.StringLit => {
				let is_cstr = a.expr_flag(e, front.aosoa.expr_flag.is_kind.CSTRING);
				let sval []u8 = a.expr_str_val(e);
				if expected != null {
					let eu *mut middle.types.StType = middle.types.underlying(expected);
					if eu.kind == middle.types.TypeKind.Array {
						let eb *mut middle.types.StType = middle.types.underlying(
							eu.base_type()
						);
						if eb.kind == middle.types.TypeKind.UInt && eb.width == 8 {
							let slen usize = if is_cstr { (sval.len + 1) } else { sval.len };
							if slen == eu.array_len {
								a.set_expr_sema_ty(e, expected cast *opaque);
								return expected;
							}
						}
					}
				}
				if is_cstr {
					return self.tx.many_pointer(self.tx.uint(8), false, false);
				}
				return self.tx.slice(self.tx.uint(8), false, false);
			}
			.NullLit => {
				if expected != null {
					if self.tx.is_pointer(expected) {
						let eu *mut middle.types.StType = middle.types.underlying(expected);
						if eu.is_nullable {
							return expected;
						}
					}
				}
				return self.tx.nullable_pointer(self.tx.opaque_t, false, false);
			}
			.FlagRef => return self.tx.bool_t,
			.SrcFile => {
				let sloc = if self.has_macro_call_loc {
					self.macro_call_loc
				} else {
					eloc
				};
				a.set_expr_str_val(e, sloc.file);
				return self.tx.slice(self.tx.uint(8), false, false);
			}
			.SrcFn => {
				a.set_expr_str_val(e, self.current_fn_name);
				return self.tx.slice(self.tx.uint(8), false, false);
			}
			.SrcLine => {
				let sloc = if self.has_macro_call_loc {
					self.macro_call_loc
				} else {
					eloc
				};
				a.set_expr_int_val(e, if sloc.line > 0 { sloc.line cast u64 } else { 0 });
				return self.tx.usize_t;
			}
			.SrcColumn => {
				let sloc = if self.has_macro_call_loc {
					self.macro_call_loc
				} else {
					eloc
				};
				a.set_expr_int_val(e, if sloc.column > 0 { sloc.column cast u64 } else { 0 });
				return self.tx.usize_t;
			}
			.Stringify => {
				let args = a.expr_args(e);
				let arg0 front.aosoa.ExprId = if args.len == 1 {
					.{ raw = a.span_get(args, 0) }
				} else {
					front.aosoa.null_id.EXPR
				};
				if args.len != 1 || arg0.is_null() {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						eloc,
						"@syn.stringify expects one expression argument",
						front.log.DiagCode.InvalidCall
					);
					return self.tx.poison_t;
				}
				let mut buf = front.aosoa.ValList<u8>.empty();
				syn_stringify.write_expr(self, &buf, arg0, self.scopes.scopes.len, 0);
				let text = if buf.len > 0 { buf.data[0..buf.len] } else { "" };
				a.set_expr_str_val(e, text);
				return self.tx.slice(self.tx.uint(8), false, false);
			}
			.RtTrap => return self.tx.never_t,
			.AtomicLoad | .AtomicStore | .AtomicSwap | .AtomicCas | .AtomicCasWeak
				| .AtomicFetchAdd | .AtomicFetchSub | .AtomicFetchAnd
				| .AtomicFetchOr | .AtomicFetchXor | .AtomicFence => {
				if self.in_pure_fn {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						eloc,
						"atomic operations are not allowed in $fn.pure functions",
						front.log.DiagCode.InvalidAttribute
					);
				}
				return self.check_atomic_builtin(e, a.expr_kind(e), eloc);
			}
			.SrcEmbed => {
				let args = a.expr_args(e);
				let arg0 front.aosoa.ExprId = if args.len == 1 {
					.{ raw = a.span_get(args, 0) }
				} else {
					front.aosoa.null_id.EXPR
				};
				if args.len != 1 || arg0.is_null() {
					front.log.report(
							self.diag,
						front.log.Level.Error,
						eloc,
						"@src.embed expects one file path argument",
						front.log.DiagCode.InvalidCall
					);
					return self.tx.poison_t;
				}
				let mut rel []u8 = "";
				let mut base_file []u8 = eloc.file;
				let arg0k = a.expr_kind(arg0);
				if arg0k == front.aosoa.ExprKind.StringLit
					&& !a.expr_flag(arg0, front.aosoa.expr_flag.is_kind.CSTRING) {
					rel = a.expr_str_val(arg0);
				} else if arg0k == front.aosoa.ExprKind.Ident && a.expr_path(arg0).len == 1 {
					let arg0p = a.expr_path(arg0);
					let psym ?*middle.symbol.Symbol = self.scopes.lookup(
						a.str(.{ raw = a.span_get(arg0p, 0) })
					);
					if psym != null {
						if psym.comptime_str_val.len > 0 {
							rel = psym.comptime_str_val;
							base_file = psym.loc.file;
						} else {
							front.log.report(
								self.diag,
								front.log.Level.Error,
								eloc,
								"@src.embed path must be a string literal",
								front.log.DiagCode.InvalidCall
							);
							return self.tx.poison_t;
						}
					} else {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"@src.embed path must be a string literal",
							front.log.DiagCode.InvalidCall
						);
						return self.tx.poison_t;
					}
				} else {
					front.log.report(
							self.diag,
						front.log.Level.Error,
						eloc,
						"@src.embed path must be a string literal",
						front.log.DiagCode.InvalidCall
					);
					return self.tx.poison_t;
				}
				if rel.len == 0 {
					front.log.report(
							self.diag,
						front.log.Level.Error,
						eloc,
						"@src.embed path must not be empty",
						front.log.DiagCode.InvalidCall
					);
					return self.tx.poison_t;
				}
				let full []u8 = if (rel.len > 0 && rel[0] == '/') {
					rel
				} else {
					middle.resolver.join_path(
						&self.aosoa.arena,
						middle.resolver.dir.of(base_file),
						rel
					)
				};
				let mut bytes []u8 = "";
				if !middle.resolver.read_file_bytes(&self.aosoa.arena, full, &bytes) {
					if middle.resolver.file_exists(&self.aosoa.arena, full) {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"@src.embed: path is a directory",
							front.log.DiagCode.SourceNotFound
						);
					} else {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"@src.embed: file not found",
							front.log.DiagCode.SourceNotFound
						);
					}
					return self.tx.poison_t;
				}
				let _ = self.embed_files.push(&self.aosoa.arena, full);
				a.set_expr_str_val(e, bytes);
				a.set_expr_flag(e, front.aosoa.expr_flag.is_kind.CSTRING, false);
				if expected != null {
					let eu *mut middle.types.StType = middle.types.underlying(expected);
					if eu.kind == middle.types.TypeKind.Array {
						let eb *mut middle.types.StType = middle.types.underlying(
							eu.base_type()
						);
						if eb.kind == middle.types.TypeKind.UInt && eb.width == 8
							&& bytes.len == eu.array_len {
							a.set_expr_sema_ty(e, expected cast *opaque);
							return expected;
						}
					}
				}
				return self.tx.slice(self.tx.uint(8), false, false);
			}
			.Sizeof | .Alignof | .Bitsof | .NameOfType | .LenOf => {
				let lhs = a.expr_lhs(e);
				if ek == front.aosoa.ExprKind.LenOf && lhs.is_valid()
					&& a.expr_kind(lhs) == front.aosoa.ExprKind.VariadicSplice {
					let count = self.macro_varargs.len cast usize;
					a.set_expr_int_val(e, (count -| self.macro_fixed_argc) cast u64);
					a.set_expr_flag(e, front.aosoa.expr_flag.CONSTANT_LENGTH, true);
					return self.tx.usize_t;
				}
				if lhs.is_valid() {
					let lhsk = a.expr_kind(lhs);
					let lhsp = a.expr_path(lhs);
					if lhsk == front.aosoa.ExprKind.TypeValue {
						a.set_expr_sema_ty(
							lhs,
							self.resolve_type(a.expr_layout_type(lhs)) cast *opaque
						);
					} else if lhsk == front.aosoa.ExprKind.Ident && lhsp.len == 1 {
						let name0 []u8 = a.str(.{ raw = a.span_get(lhsp, 0) });
						let subst_ty ?*mut middle.types.StType =
							middle.sema.generics.lookup_generic_subst(
								&self.generic_subst,
								name0
							);
						if subst_ty != null {
							a.set_expr_sema_ty(lhs, subst_ty cast *opaque);
						} else {
							let prim ?*mut middle.types.StType = middle.types.prim_from_name(
								&self.tx,
								name0
							);
							if prim != null {
								a.set_expr_sema_ty(lhs, prim cast *opaque);
							} else {
								let cmp ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
								let mut sym ?*middle.symbol.Symbol = self.scopes.lookup_local(
									name0,
									self.local_scope_min_depth
								);
								if sym == null {
									if cmp != null {
										sym = self.lookup_in_mod_or_parents(cmp, name0);
									}
								}
								if sym == null {
									sym = self.scopes.lookup(name0);
								}
								if sym != null {
									a.set_expr_sema_ty(lhs, self.symbol_type(sym) cast *opaque);
								} else {
									let _ = self.check_expr(lhs, null);
								}
							}
						}
					} else if lhsk == front.aosoa.ExprKind.TupleLit {
						let targs = a.expr_args(lhs);
						let mut telems front.aosoa.PtrList<middle.types.StType> =
							front.aosoa.PtrList<middle.types.StType>.empty();
						for let mut ti usize = 0; ti < (targs.len cast usize); ti += 1 {
							let te front.aosoa.ExprId = .{ raw = a.span_get(targs, ti) };
							let mut ety *mut middle.types.StType = self.tx.poison_t;
							if a.expr_kind(te) == front.aosoa.ExprKind.Ident
								&& a.expr_path(te).len == 1 {
								let ep = a.expr_path(te);
								let nm []u8 = a.str(.{ raw = a.span_get(ep, 0) });
								let p ?*mut middle.types.StType = middle.types.prim_from_name(
									&self.tx,
									nm
								);
								if p != null {
									ety = p;
								} else {
									ety = self.check_expr(te, null);
								}
							} else {
								ety = self.check_expr(te, null);
							}
							let _ = telems.push(&self.aosoa.arena, ety);
						}
						let tt *mut middle.types.StType = self.tx.tuple_of(telems);
						telems.free_array();
						a.set_expr_sema_ty(lhs, tt cast *opaque);
					} else {
						let _ = self.check_expr(lhs, null);
					}
				}
				if lhs.is_valid() {
					let sot_raw ?*opaque = a.expr_sema_ty(lhs);
					if sot_raw != null {
						let sot *mut middle.types.StType =
							(sot_raw mutcast) cast *mut middle.types.StType;
						let sou *mut middle.types.StType = middle.types.underlying(sot);
						if sou.is_opaque || sou.kind == middle.types.TypeKind.Opaque {
						if ek == front.aosoa.ExprKind.Sizeof {
							front.log.report(
							self.diag,
								front.log.Level.Error,
								eloc,
								"cannot compute @of.size for an incomplete or invalid type",
								front.log.DiagCode.TypeMismatch
							);
						} else if ek == front.aosoa.ExprKind.Alignof {
							front.log.report(
							self.diag,
								front.log.Level.Error,
								eloc,
								"cannot compute @of.align for an incomplete or invalid type",
								front.log.DiagCode.TypeMismatch
							);
						} else if ek == front.aosoa.ExprKind.Bitsof {
							front.log.report(
							self.diag,
								front.log.Level.Error,
								eloc,
								"cannot compute @of.bits for an incomplete or invalid type",
								front.log.DiagCode.TypeMismatch
							);
						}
					} else if (ek == front.aosoa.ExprKind.Sizeof
						|| ek == front.aosoa.ExprKind.Alignof
						|| ek == front.aosoa.ExprKind.Bitsof)
						&& !middle.types.has_abstract(sot)
						&& !middle.types.is_ty.poison(sot) {
						let ptr_bytes = (self.tx.pointer_width / 8) cast usize;
						let cval u64 = if ek == front.aosoa.ExprKind.Sizeof {
							middle.types.layout.size(sot, ptr_bytes) cast u64
						} else if ek == front.aosoa.ExprKind.Alignof {
							middle.types.layout.align(sot, ptr_bytes) cast u64
						} else {
							middle.types.layout.bits(sot, ptr_bytes) cast u64
						};
						a.set_expr_int_val(e, cval);
						a.set_expr_flag(e, front.aosoa.expr_flag.CONSTANT_LENGTH, true);
					}
					}
				}
				if ek == front.aosoa.ExprKind.NameOfType {
					return self.tx.slice(self.tx.uint(8), false, false);
				}
				if ek == front.aosoa.ExprKind.LenOf && lhs.is_valid() {
					let lsty_raw ?*opaque = a.expr_sema_ty(lhs);
					if lsty_raw != null {
						let lt *mut middle.types.StType =
							(lsty_raw mutcast) cast *mut middle.types.StType;
						let lu *mut middle.types.StType = middle.types.underlying(lt);
						if lu.kind == .Array {
							a.set_expr_int_val(e, lu.array_len);
							a.set_expr_flag(e, front.aosoa.expr_flag.CONSTANT_LENGTH, true);
						} else if lu.kind != .Poison {
							front.log.report(
								self.diag,
								front.log.Level.Error,
								eloc,
								"@of.len expects `...` or an array type",
								front.log.DiagCode.TypeMismatch
							);
						}
					}
				}
				return self.tx.usize_t;
			}
			.NameOfTag => {
				let lhs = a.expr_lhs(e);
				if lhs.is_valid() {
					let lty *mut middle.types.StType = self.check_expr(lhs, null);
					let lu *mut middle.types.StType = middle.types.underlying(lty);
					if lu.kind != middle.types.TypeKind.Enum
						&& lu.kind != middle.types.TypeKind.Poison {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"@of.name.tag expects an enum value",
							front.log.DiagCode.TypeMismatch
						);
					}
				}
				return self.tx.slice(self.tx.uint(8), false, false);
			}
			.TypeValue => {
				let ltype = a.expr_layout_type(e);
				if ltype.is_valid() {
					let rt *mut middle.types.StType = self.resolve_type(ltype);
					a.set_expr_sema_sym(e, rt cast *opaque);
				}
				return self.tx.type_t;
			}
			.ModEntry => {
				return self.tx.mod_t;
			}
			.ModDecl => {
				let lhs = a.expr_lhs(e);
				let rhs = a.expr_rhs(e);
				let mty *mut middle.types.StType = self.check_expr(lhs, self.tx.mod_t);
				let _ = self.check_expr(rhs, self.tx.slice(self.tx.uint(8), false, false));
				let mu *mut middle.types.StType = middle.types.underlying(mty);
				if mu.kind != middle.types.TypeKind.Module
					&& mu.kind != middle.types.TypeKind.Poison {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						eloc,
						"@of.mod.decl expects a module as its first argument",
						front.log.DiagCode.TypeMismatch
					);
					return self.tx.poison_t;
				}
				let cv = self.eval_const(rhs);
				if cv.kind != middle.sema.const_eval.ConstKind.Str {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						eloc,
						"@of.mod.decl expects a compile-time string name",
						front.log.DiagCode.TypeMismatch
					);
					return self.tx.poison_t;
				}
				let mut sym ?*middle.symbol.Symbol = null;
				if self.scopes.scopes.len > 0 {
					let root_scope *middle.symbol.Scope = self.scopes.scopes.data[0];
					for let mut si usize = 0; si < root_scope.entries.len; si += 1 {
						let cand *middle.symbol.Symbol = root_scope.entries.data[si];
						if std.str.eq(cand.simple, cv.str_val) {
							sym = cand;
							break;
						}
					}
				}
				if sym != null {
					a.set_expr_sema_sym(e, (sym mutcast) cast *opaque);
					return self.symbol_type(sym);
				}
				return self.tx.nullable_pointer(self.tx.opaque_t, false, false);
			}
			.FnParams | .FnRet => {
				let lhs = a.expr_lhs(e);
				let mut fty *mut middle.types.StType = self.tx.poison_t;
				if lhs.is_valid() {
					if a.expr_kind(lhs) == front.aosoa.ExprKind.TypeValue {
						let ltype = a.expr_layout_type(lhs);
						if ltype.is_valid() {
							fty = self.resolve_type(ltype);
							a.set_expr_sema_ty(lhs, fty cast *opaque);
						}
					} else {
						fty = self.check_expr(lhs, null);
					}
				}
				let fu *mut middle.types.StType = middle.types.underlying(fty);
				if fu.kind == middle.types.TypeKind.Poison {
					return self.tx.poison_t;
				}
				if fu.kind != middle.types.TypeKind.Function {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						eloc,
						if ek == front.aosoa.ExprKind.FnParams {
							"@of.fn.params expects a function or function type"
						} else {
							"@of.fn.ret expects a function or function type"
						},
						front.log.DiagCode.TypeMismatch
					);
					return self.tx.poison_t;
				}
				if ek == front.aosoa.ExprKind.FnParams {
					a.set_expr_sema_sym(e, fu cast *opaque);
					a.set_expr_int_val(e, fu.fn_params.len cast u64);
					a.set_expr_flag(e, front.aosoa.expr_flag.CONSTANT_LENGTH, true);
					return self.tx.array_of(self.tx.type_t, fu.fn_params.len);
				}
				a.set_expr_sema_sym(e, fu.return_type() cast *opaque);
				return self.tx.type_t;
			}
			.DiagWarn | .DiagErr => {
				let is_err = ek == front.aosoa.ExprKind.DiagErr;
				let mut msg []u8 = "";
				let mut custom_code []u8 = if is_err { "E_COMPILE_ERROR" } else { "W_GENERAL" };
				let args = a.expr_args(e);
				if args.len >= 2 {
					let a0 front.aosoa.ExprId = .{ raw = a.span_get(args, 0) };
					let a1 front.aosoa.ExprId = .{ raw = a.span_get(args, 1) };
					if a0.is_valid() && a.expr_kind(a0) == front.aosoa.ExprKind.StringLit {
						custom_code = a.expr_str_val(a0);
					}
					if a1.is_valid() && a.expr_kind(a1) == front.aosoa.ExprKind.StringLit {
						msg = a.expr_str_val(a1);
					}
				} else if args.len == 1 {
					let a0 front.aosoa.ExprId = .{ raw = a.span_get(args, 0) };
					if a0.is_valid() && a.expr_kind(a0) == front.aosoa.ExprKind.StringLit {
						msg = a.expr_str_val(a0);
					}
				}
				let mut phase = front.log.Phase.Semantic;
				if (custom_code.len >= 9 && std.str.eq(custom_code[0..9], "E_TARGET_"))
					|| (custom_code.len >= 10 && std.str.eq(custom_code[0..10], "E_BACKEND_"))
					|| (custom_code.len >= 7 && std.str.eq(custom_code[0..7], "E_EMIT_")) {
					phase = front.log.Phase.Backend;
				} else if custom_code.len >= 7 && std.str.eq(custom_code[0..7], "E_LINK_") {
					phase = front.log.Phase.Linker;
				} else if custom_code.len >= 6 && std.str.eq(custom_code[0..6], "E_CLI_") {
					phase = front.log.Phase.Cli;
				}
				let mut dloc = eloc;
				dloc.length = if is_err { 9 } else { 10 };
				front.log.report.custom(
					self.diag,
					if is_err { front.log.Level.Error } else { front.log.Level.Warning },
					dloc,
					msg,
					custom_code,
					phase
				);
				return self.tx.unit_t;
			}
			.VaStart => {
				let args = a.expr_args(e);
				if args.len > 0 {
					let a0 front.aosoa.ExprId = .{ raw = a.span_get(args, 0) };
					let aty *mut middle.types.StType = self.check_expr(a0, null);
					let au *mut middle.types.StType = middle.types.underlying(aty);
					let mut asym ?*middle.symbol.Symbol = null;
					if a0.is_valid() && a.expr_kind(a0) == front.aosoa.ExprKind.Ident
						&& a.expr_path(a0).len == 1 {
						let a0p = a.expr_path(a0);
						asym = self.scopes.lookup(a.str(.{ raw = a.span_get(a0p, 0) }));
					}
					if au.kind != middle.types.TypeKind.VaList {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"@va.start destination must be a local @va.list variable",
							front.log.DiagCode.TypeMismatch
						);
					} else if asym != null {
						if !asym.is_mutable {
						let kstr []u8 = if asym.kind == middle.symbol.SymKind.Param {
							"parameter"
						} else {
							"binding"
						};
						let mut mb [160]u8;
						let mut mp usize = 0;
						put.buf.str(&mb[0], &mp, 160, "@va.start cannot mutate immutable ");
						put.buf.str(&mb[0], &mp, 160, kstr);
						put.buf.str(&mb[0], &mp, 160, " `");
						put.buf.str(&mb[0], &mp, 160, asym.simple);
						put.buf.str(&mb[0], &mp, 160, "`");
						let mut nb [64]u8;
						let mut np usize = 0;
						put.buf.str(&nb[0], &np, 64, kstr);
						put.buf.str(&nb[0], &np, 64, " declared here");
						let mut fb [96]u8;
						let mut fp usize = 0;
						put.buf.str(&fb[0], &fp, 96, "replace with `mut ");
						put.buf.str(&fb[0], &fp, 96, asym.simple);
						put.buf.str(&fb[0], &fp, 96, "`");
						let mut rb [64]u8;
						let mut rp usize = 0;
						put.buf.str(&rb[0], &rp, 64, "mut ");
						put.buf.str(&rb[0], &rp, 64, asym.simple);
						let mut floc = asym.loc;
						floc.length = asym.simple.len cast i32;
						report_mutability_edit(
							self.diag,
							eloc,
							mb[0..mp],
							nb[0..np],
							asym.loc,
							fb[0..fp],
							rb[0..rp],
							floc
						);
						} else if asym.kind == middle.symbol.SymKind.Param {
							front.log.report(
								self.diag,
								front.log.Level.Error,
								eloc,
								"@va.start destination must be a local @va.list variable",
								front.log.DiagCode.TypeMismatch
							);
						}
					}
				}
				return self.tx.unit_t;
			}
			.VaCopy => {
				let args = a.expr_args(e);
				if args.len > 0 {
					let a0 front.aosoa.ExprId = .{ raw = a.span_get(args, 0) };
					let dty *mut middle.types.StType = self.check_expr(a0, null);
					let du *mut middle.types.StType = middle.types.underlying(dty);
					let mut asym ?*middle.symbol.Symbol = null;
					if a0.is_valid() && a.expr_kind(a0) == front.aosoa.ExprKind.Ident
						&& a.expr_path(a0).len == 1 {
						let a0p = a.expr_path(a0);
						asym = self.scopes.lookup(a.str(.{ raw = a.span_get(a0p, 0) }));
					}
					if du.kind != middle.types.TypeKind.VaList {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"@va.copy destination must be a local @va.list variable",
							front.log.DiagCode.TypeMismatch
						);
					} else if asym != null {
						if !asym.is_mutable {
						let kstr []u8 = if asym.kind == middle.symbol.SymKind.Param {
							"parameter"
						} else {
							"binding"
						};
						let mut mb [160]u8;
						let mut mp usize = 0;
						put.buf.str(&mb[0], &mp, 160, "@va.copy cannot mutate immutable ");
						put.buf.str(&mb[0], &mp, 160, kstr);
						put.buf.str(&mb[0], &mp, 160, " `");
						put.buf.str(&mb[0], &mp, 160, asym.simple);
						put.buf.str(&mb[0], &mp, 160, "`");
						let mut nb [64]u8;
						let mut np usize = 0;
						put.buf.str(&nb[0], &np, 64, kstr);
						put.buf.str(&nb[0], &np, 64, " declared here");
						let mut fb [96]u8;
						let mut fp usize = 0;
						put.buf.str(&fb[0], &fp, 96, "replace with `mut ");
						put.buf.str(&fb[0], &fp, 96, asym.simple);
						put.buf.str(&fb[0], &fp, 96, "`");
						let mut rb [64]u8;
						let mut rp usize = 0;
						put.buf.str(&rb[0], &rp, 64, "mut ");
						put.buf.str(&rb[0], &rp, 64, asym.simple);
						let mut floc = asym.loc;
						floc.length = asym.simple.len cast i32;
						report_mutability_edit(
							self.diag,
							eloc,
							mb[0..mp],
							nb[0..np],
							asym.loc,
							fb[0..fp],
							rb[0..rp],
							floc
						);
						} else if asym.kind == middle.symbol.SymKind.Param {
							front.log.report(
								self.diag,
								front.log.Level.Error,
								eloc,
								"@va.copy destination must be a local @va.list variable",
								front.log.DiagCode.TypeMismatch
							);
						}
					}
				}
				if args.len > 1 {
					let a1 front.aosoa.ExprId = .{ raw = a.span_get(args, 1) };
					let _ = self.check_expr(a1, null);
				}
				return self.tx.unit_t;
			}
			.VaEnd => {
				let args = a.expr_args(e);
				if args.len > 0 {
					let a0 front.aosoa.ExprId = .{ raw = a.span_get(args, 0) };
					let ety *mut middle.types.StType = self.check_expr(a0, null);
					let eu *mut middle.types.StType = middle.types.underlying(ety);
					if eu.kind != middle.types.TypeKind.Pointer && a0.is_valid()
						&& a.expr_kind(a0) == front.aosoa.ExprKind.Ident
						&& a.expr_path(a0).len == 1 {
						let a0p = a.expr_path(a0);
						let asym ?*middle.symbol.Symbol = self.scopes.lookup(
							a.str(.{ raw = a.span_get(a0p, 0) })
						);
						if asym != null {
							if !asym.is_mutable {
							let kstr []u8 = if asym.kind == middle.symbol.SymKind.Param {
								"parameter"
							} else {
								"binding"
							};
							let mut mb [160]u8;
							let mut mp usize = 0;
							put.buf.str(&mb[0], &mp, 160, "@va.end cannot mutate immutable ");
							put.buf.str(&mb[0], &mp, 160, kstr);
							put.buf.str(&mb[0], &mp, 160, " `");
							put.buf.str(&mb[0], &mp, 160, asym.simple);
							put.buf.str(&mb[0], &mp, 160, "`");
							let mut nb [64]u8;
							let mut np usize = 0;
							put.buf.str(&nb[0], &np, 64, kstr);
							put.buf.str(&nb[0], &np, 64, " declared here");
							let mut fb [96]u8;
							let mut fp usize = 0;
							put.buf.str(&fb[0], &fp, 96, "replace with `mut ");
							put.buf.str(&fb[0], &fp, 96, asym.simple);
							put.buf.str(&fb[0], &fp, 96, "`");
							let mut rb [64]u8;
							let mut rp usize = 0;
							put.buf.str(&rb[0], &rp, 64, "mut ");
							put.buf.str(&rb[0], &rp, 64, asym.simple);
							let mut floc = asym.loc;
							floc.length = asym.simple.len cast i32;
							report_mutability_edit(
								self.diag,
								eloc,
								mb[0..mp],
								nb[0..np],
								asym.loc,
								fb[0..fp],
								rb[0..rp],
								floc
							);
						}
					}
				}
				}
				return self.tx.unit_t;
			}
			.VaArg => {
				let args = a.expr_args(e);
				if args.len > 0 {
					let a0 front.aosoa.ExprId = .{ raw = a.span_get(args, 0) };
					let aty *mut middle.types.StType = self.check_expr(a0, null);
					let au *mut middle.types.StType = middle.types.underlying(aty);
					if au.kind == middle.types.TypeKind.Pointer {
						if !au.is_mutable {
							front.log.report(
							self.diag,
								front.log.Level.Error,
								eloc,
								"@va.arg requires a mutable pointer to @va.list",
								front.log.DiagCode.TypeMismatch
							);
						}
					} else if a0.is_valid() && a.expr_kind(a0)
						== front.aosoa.ExprKind.Ident && a.expr_path(a0).len == 1 {
						let a0p = a.expr_path(a0);
						let asym ?*middle.symbol.Symbol = self.scopes.lookup(
							a.str(.{ raw = a.span_get(a0p, 0) })
						);
						if asym != null {
							if !asym.is_mutable {
							let kstr []u8 = if asym.kind == middle.symbol.SymKind.Param {
								"parameter"
							} else {
								"binding"
							};
							let mut mb [160]u8;
							let mut mp usize = 0;
							put.buf.str(&mb[0], &mp, 160, "@va.arg cannot mutate immutable ");
							put.buf.str(&mb[0], &mp, 160, kstr);
							put.buf.str(&mb[0], &mp, 160, " `");
							put.buf.str(&mb[0], &mp, 160, asym.simple);
							put.buf.str(&mb[0], &mp, 160, "`");
							let mut nb [64]u8;
							let mut np usize = 0;
							put.buf.str(&nb[0], &np, 64, kstr);
							put.buf.str(&nb[0], &np, 64, " declared here");
							let mut fb [96]u8;
							let mut fp usize = 0;
							put.buf.str(&fb[0], &fp, 96, "replace with `mut ");
							put.buf.str(&fb[0], &fp, 96, asym.simple);
							put.buf.str(&fb[0], &fp, 96, "`");
							let mut rb [64]u8;
							let mut rp usize = 0;
							put.buf.str(&rb[0], &rp, 64, "mut ");
							put.buf.str(&rb[0], &rp, 64, asym.simple);
							let mut floc = asym.loc;
							floc.length = asym.simple.len cast i32;
							report_mutability_edit(
								self.diag,
								eloc,
								mb[0..mp],
								nb[0..np],
								asym.loc,
								fb[0..fp],
								rb[0..rp],
								floc
							);
						}
					}
				}
				}
				let vat = a.expr_va_arg_ty(e);
				if vat.is_valid() {
					return self.resolve_type(vat);
				}
				return self.tx.unit_t;
			}
			.Offsetof => {
				let lhs = a.expr_lhs(e);
				if lhs.is_valid() {
					let ltype = a.expr_layout_type(lhs);
					if a.expr_kind(lhs) == front.aosoa.ExprKind.TypeValue && ltype.is_valid() {
						a.set_expr_sema_ty(lhs, self.resolve_type(ltype) cast *opaque);
					} else {
						a.set_expr_sema_ty(lhs, self.check_expr(lhs, null) cast *opaque);
					}
					let lsty ?*opaque = a.expr_sema_ty(lhs);
					if lsty != null {
						let oty *mut middle.types.StType = (lsty mutcast)
							cast *mut middle.types.StType;
						let ou *mut middle.types.StType = middle.types.underlying(oty);
						if ou.is_opaque {
								front.log.report(
							self.diag,
									front.log.Level.Error,
									eloc,
									"cannot compute @of.offset for an incomplete or invalid type",
									front.log.DiagCode.TypeMismatch
								);
							} else if !self.in_imported_mod && ou.is_foreign
								&& (ou.kind == middle.types.TypeKind.Struct || ou.kind
								== middle.types.TypeKind.Union) {
								let omem []u8 = a.expr_offsetof_member(e);
								let fidx = middle.types.field_index(ou, omem);
								if fidx >= 0 && (fidx cast usize) < ou.field_is_pub.len
									&& !ou.field_is_pub.data[fidx cast usize] {
									let mut tb [64]u8;
									let tstr []u8 = middle.types.format(ou, &tb[0], 64);
									let mut mb [160]u8;
									let mut mp usize = 0;
									put.buf.str(&mb[0], &mp, 160, "field `");
									put.buf.str(&mb[0], &mp, 160, omem);
									put.buf.str(&mb[0], &mp, 160, "` of `");
									put.buf.str(&mb[0], &mp, 160, tstr);
									put.buf.str(&mb[0], &mp, 160, "` is private");
									front.log.report(
							self.diag,
										front.log.Level.Error,
										eloc,
										mb[0..mp],
										front.log.DiagCode.PrivateMember
									);
								}
							}
						}
					}
				return self.tx.usize_t;
			}
			.Ident => {
				let path = a.expr_path(e);
				let gargs = a.expr_generic_args(e);
				if path.len == 1 {
					let name0 []u8 = a.str(.{ raw = a.span_get(path, 0) });
					if std.str.eq(name0, "Self") {
						return self.resolve_self_type(eloc);
					}
					let cmp ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
					let local_sym ?*mut middle.symbol.Symbol = self.scopes.lookup_local(
						name0,
						self.local_scope_min_depth
					);
					if local_sym != null {
						if local_sym.kind == middle.symbol.SymKind.Param || local_sym.kind
							== middle.symbol.SymKind.Var || local_sym.kind == .Const {
							local_sym.used = true;
							a.set_expr_sema_sym(e, local_sym cast *opaque);
							return self.symbol_type(local_sym);
						}
					}
					if cmp != null {
						let msym ?*mut middle.symbol.Symbol = self.lookup_in_mod_or_parents(
							cmp,
							name0
						);
						if msym != null {
							msym.used = true;
							a.set_expr_sema_sym(e, msym cast *opaque);
							if gargs.len > 0
								&& (msym.kind == middle.symbol.SymKind.Struct || msym.kind
								== middle.symbol.SymKind.Union || msym.kind
								== middle.symbol.SymKind.Enum) {
								return self.instantiate_generic_type(msym, gargs, eloc);
							}
							return self.symbol_type(msym);
						}
					}
					let sym ?*mut middle.symbol.Symbol = self.scopes.lookup(name0);
					if sym != null {
						sym.used = true;
						if self.in_pure_fn
							&& ((sym.glob.is_valid()
								&& sym.kind == middle.symbol.SymKind.Var)
								|| sym.is_static) {
							front.log.report(
								self.diag,
								front.log.Level.Error,
								eloc,
								"cannot read global or static variable in $fn.pure function",
								front.log.DiagCode.InvalidAttribute
							);
						}
						if local_sym == null {
							a.set_expr_sema_sym(e, sym cast *opaque);
						}
						if gargs.len > 0
							&& (sym.kind == middle.symbol.SymKind.Struct || sym.kind
							== middle.symbol.SymKind.Union || sym.kind
							== middle.symbol.SymKind.Enum) {
							return self.instantiate_generic_type(sym, gargs, eloc);
						}
						return self.symbol_type(sym);
					}
					let impl_sym ?*mut middle.symbol.Symbol = self.lookup_impl_method(
						self.current_self_ty,
						name0
					);
					if impl_sym != null {
						impl_sym.used = true;
						a.set_expr_sema_sym(e, impl_sym cast *opaque);
						return self.symbol_type(impl_sym);
					}
					for let mut mi usize = 0; mi < self.mod_names.len; mi += 1 {
						if std.str.eq(self.mod_names.data[mi], name0) {
							let mut mb [160]u8;
							let mut mp usize = 0;
							put.buf.str(&mb[0], &mp, 160, "module `");
							put.buf.str(&mb[0], &mp, 160, name0);
							put.buf.str(&mb[0], &mp, 160, "` cannot be used as a value");
							front.log.report(
								self.diag,
								front.log.Level.Error,
								eloc,
								mb[0..mp],
								.InvalidExpression
							);
							return self.tx.poison_t;
						}
					}
					let mut mb [160]u8;
					let mut mp usize = 0;
					put.buf.str(&mb[0], &mp, 160, "undefined identifier `");
					put.buf.str(&mb[0], &mp, 160, name0);
					put.buf.str(&mb[0], &mp, 160, "`");
					let mut best []u8 = "";
					let mut best_d usize = 3;
					if !std.str.eq(name0, "_") {
						for let mut si usize = 0; si < self.scopes.scopes.len; si += 1 {
							let sc *middle.symbol.Scope = self.scopes.scopes.data[si];
							for let mut sj usize = 0; sj < sc.entries.len; sj += 1 {
								let cand *middle.symbol.Symbol = sc.entries.data[sj];
								if cand.simple.len > 0 {
									let d usize = front.log.levenshtein(
										name0,
										cand.simple
									);
									if d < best_d {
										best_d = d;
										best = cand.simple;
									}
								}
							}
						}
					}
					if best.len > 0 {
						let mut hb [128]u8;
						let mut hp usize = 0;
						put.buf.str(&hb[0], &hp, 128, "did you mean `");
						put.buf.str(&hb[0], &hp, 128, best);
						put.buf.str(&hb[0], &hp, 128, "`?");
						let mut fb [128]u8;
						let mut fp usize = 0;
						put.buf.str(&fb[0], &fp, 128, "replace with `");
						put.buf.str(&fb[0], &fp, 128, best);
						put.buf.str(&fb[0], &fp, 128, "`");
						front.log.report.help(
							self.diag,
							front.log.Level.Error,
							front.log.SourceSpan.from_loc(eloc),
							mb[0..mp],
							front.log.DiagCode.UndefinedName,
							hb[0..hp],
							fb[0..fp],
							best,
							front.log.SourceSpan.from_loc(eloc)
						);
					} else {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							mb[0..mp],
							front.log.DiagCode.UndefinedName
						);
					}
					return self.tx.poison_t;
				}
				let qsym ?*mut middle.symbol.Symbol = self.lookup_qualified_span(path, path.len);
				if qsym != null {
					a.set_expr_sema_sym(e, qsym cast *opaque);
					return self.symbol_type(qsym);
				}
				front.log.report(
							self.diag,
					front.log.Level.Error,
					eloc,
					"undefined identifier",
					front.log.DiagCode.UndefinedName
				);
				return self.tx.poison_t;
			}
			.EnumMember => {
				if expected != null {
					let u *mut middle.types.StType = middle.types.underlying(expected);
					if u.kind == middle.types.TypeKind.Enum {
						if middle.types.field_index(u, a.expr_member(e)) >= 0 {
							a.set_expr_sema_ty(e, expected cast *opaque);
							return expected;
						}
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"unknown enum member",
							front.log.DiagCode.UnknownMember
						);
						return self.tx.poison_t;
					}
				}
				return self.tx.poison_t;
			}
			.AddrOf => {
				let lhs = a.expr_lhs(e);
				let mut inner_exp ?*mut middle.types.StType = null;
				let mut mut_ptr = false;
				let mut has_exp_ptr = false;
				if expected != null {
					if self.tx.is_pointer(expected) {
						has_exp_ptr = true;
						inner_exp = middle.types.underlying(expected).base_type();
						mut_ptr = middle.types.underlying(expected).is_mutable;
					}
				}
				let inner *mut middle.types.StType = self.check_expr(lhs, inner_exp);
				if middle.types.is_ty.poison(inner) {
					return self.tx.poison_t;
				}
				let lsym ?*opaque = a.expr_sema_sym(lhs);
				if lsym != null {
					let sym = lsym cast *middle.symbol.Symbol;
					if sym.kind == middle.symbol.SymKind.Const && sym.has_const_value {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"cannot take address of compile-time constant",
							front.log.DiagCode.InvalidAssignment
						);
						return self.tx.poison_t;
					}
					if sym.kind == middle.symbol.SymKind.Fn && sym.fn_decl.is_valid()
						&& a.fn_flag(sym.fn_decl, front.aosoa.decl_flag.fn_decl.CONST) {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"cannot take the address or value of a `const fn`",
							front.log.DiagCode.InvalidConstant
						);
						return self.tx.poison_t;
					}
				}
				let lval_mut = is_ty.assignable_lvalue(self, lhs);
				mut_ptr = if has_exp_ptr {
					(mut_ptr && lval_mut)
				} else {
					lval_mut
				};
				return self.tx.pointer(inner, mut_ptr, false);
			}
			.Deref => {
				let inner *mut middle.types.StType = self.check_expr(a.expr_lhs(e), null);
				if middle.types.is_ty.poison(inner) {
					return self.tx.poison_t;
				}
				let u *mut middle.types.StType = middle.types.underlying(inner);
				if u.kind != middle.types.TypeKind.Pointer {
					front.log.report(
							self.diag,
						front.log.Level.Error,
						eloc,
						"cannot dereference non-pointer type",
						front.log.DiagCode.TypeMismatch
					);
					return self.tx.poison_t;
				}
				if u.is_nullable {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						eloc,
						"cannot dereference nullable pointer; check against `null` first",
						front.log.DiagCode.TypeMismatch
					);
					return self.tx.poison_t;
				}
				let bu *mut middle.types.StType = middle.types.underlying(u.base_type());
				if bu.kind == middle.types.TypeKind.Opaque || bu.is_opaque {
					let mut tb [64]u8;
					let tstr []u8 = middle.types.format(bu, &tb[0], 64);
					let mut mb [160]u8;
					let mut mp usize = 0;
					put.buf.str(
						&mb[0],
						&mp,
						160,
						"cannot dereference pointer to incomplete type `"
					);
					put.buf.str(&mb[0], &mp, 160, tstr);
					put.buf.str(&mb[0], &mp, 160, "`");
					front.log.report(
							self.diag,
						front.log.Level.Error,
						eloc,
						mb[0..mp],
						front.log.DiagCode.TypeMismatch
					);
					return self.tx.poison_t;
				}
				if self.in_pure_fn && (u.is_volatile || !pure_local.ptr(self,a.expr_lhs(e))) {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						eloc,
						"cannot read external or volatile pointer in $fn.pure function",
						front.log.DiagCode.InvalidAttribute
					);
				}
				return u.base_type();
			}
			.Unary => {
				let inner *mut middle.types.StType = self.check_expr(a.expr_rhs(e), expected);
				if middle.types.is_ty.poison(inner) {
					return self.tx.poison_t;
				}
				let uop []u8 = a.expr_unary_op(e);
				let inner_u *mut middle.types.StType = middle.types.underlying(inner);
				if std.str.eq(uop, "!") {
					if inner_u.kind != middle.types.TypeKind.Bool {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"logical '!' requires bool operand",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					return self.tx.bool_t;
				}
				if std.str.eq(uop, "~") {
					let int_ok bool = self.tx.is_int_like(inner)
						|| (inner_u.kind == middle.types.TypeKind.TypeParam
						&& middle.sema.generics.type_param.all.int(
							a,
							.{ raw = inner_u.generic_param_id }
						));
					if !int_ok {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"bitwise '~' requires integer operand",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					if inner.kind == .IntLit || inner.kind == .FloatLit {
						self.record_inferred_lit_edge(e, a.expr_rhs(e));
					}
					return inner;
				}
				let arith_ok bool = self.tx.is_arith(inner)
					|| (inner_u.kind == middle.types.TypeKind.TypeParam
					&& middle.sema.generics.type_param.all.arith(
						a,
						.{ raw = inner_u.generic_param_id }
					));
				if !arith_ok {
					front.log.report(
							self.diag,
						front.log.Level.Error,
						eloc,
						"unary '-' requires numeric operand",
						front.log.DiagCode.TypeMismatch
					);
					return self.tx.poison_t;
				}
				if inner.kind == .IntLit || inner.kind == .FloatLit {
					self.record_inferred_lit_edge(e, a.expr_rhs(e));
				}
				return inner;
			}
			.Binary => {
				let lhs = a.expr_lhs(e);
				let rhs = a.expr_rhs(e);
				let op = a.expr_op(e);
				let is_short_circuit bool = op == front.token.Op.LogicalAnd
					|| op == front.token.Op.LogicalOr;
				let is_bool_op bool = is_short_circuit
					|| op == front.token.Op.Eq
					|| op == front.token.Op.Ne
					|| op == front.token.Op.Lt
					|| op == front.token.Op.Le
					|| op == front.token.Op.Gt
					|| op == front.token.Op.Ge;
				let mut op_expected ?*mut middle.types.StType = null;
				if is_bool_op {
					if is_short_circuit {
						op_expected = self.tx.bool_t;
					}
				} else {
					op_expected = expected;
				}
				let mut lt *mut middle.types.StType = self.tx.unit_t;
				let mut rt *mut middle.types.StType = self.tx.unit_t;
				if is_short_circuit {
					lt = self.check_expr(lhs, op_expected);
					let mut rhs_narrows front.aosoa.ValList<NullNarrowing> =
						front.aosoa.ValList<NullNarrowing>.empty();
					null_narrowings.collect(
						self,
						lhs,
						op == front.token.Op.LogicalAnd,
						&rhs_narrows
					);
					null_narrowings.apply(&self.tx, &rhs_narrows, 0);
					rt = self.check_expr(rhs, lt);
					null_narrowings.restore(&rhs_narrows);
				} else if op_expected == null
					&& (a.expr_kind(lhs) == front.aosoa.ExprKind.EnumMember
					|| a.expr_kind(lhs) == front.aosoa.ExprKind.NullLit) {
					rt = self.check_expr(rhs, null);
					lt = self.check_expr(lhs, rt);
				} else {
					lt = self.check_expr(lhs, op_expected);
					rt = self.check_expr(rhs, lt);
				}
				if lt.kind == middle.types.TypeKind.IntLit
					|| lt.kind == middle.types.TypeKind.FloatLit {
					let refreshed ?*opaque = a.expr_sema_ty(lhs);
					if refreshed != null {
						lt = (refreshed mutcast) cast *mut middle.types.StType;
					}
				}
				if op_expected == null
					&& (lt.kind == middle.types.TypeKind.IntLit
					|| lt.kind == middle.types.TypeKind.FloatLit) {
					if rt.kind != middle.types.TypeKind.IntLit
						&& rt.kind != middle.types.TypeKind.FloatLit
						&& !middle.types.is_ty.poison(rt) {
						let lhsk = a.expr_kind(lhs);
						if lhsk == front.aosoa.ExprKind.IntLit
							|| lhsk == front.aosoa.ExprKind.FloatLit {
							lt = self.check_expr(lhs, rt);
						} else if sema_numeric_compatible(
							a,
							rt,
							lt.kind == middle.types.TypeKind.FloatLit
						) {
							self.bind_inferred_lit(lhs, rt);
							lt = rt;
						}
					}
				} else if (rt.kind == middle.types.TypeKind.IntLit
					|| rt.kind == middle.types.TypeKind.FloatLit)
					&& lt.kind != middle.types.TypeKind.IntLit
					&& lt.kind != middle.types.TypeKind.FloatLit
					&& !middle.types.is_ty.poison(lt)
					&& sema_numeric_compatible(a, lt, rt.kind == middle.types.TypeKind.FloatLit) {
					self.bind_inferred_lit(rhs, lt);
					rt = lt;
				}
				if !is_short_circuit && ((lt.kind == .IntLit && rt.kind == .IntLit)
					|| (lt.kind == .FloatLit && rt.kind == .FloatLit)) {
					self.record_inferred_lit_edge(lhs, rhs);
					if !is_bool_op {
						self.record_inferred_lit_edge(e, lhs);
					}
				}
				if middle.types.is_ty.poison(lt) || middle.types.is_ty.poison(rt) {
					return self.tx.poison_t;
				}
				let opv = a.expr_op_variant(e);
				match op {
					.LogicalAnd | .LogicalOr => {
						if middle.types.underlying(lt).kind != middle.types.TypeKind.Bool
							|| middle.types.underlying(rt).kind != middle.types.TypeKind.Bool {
							front.log.report(
							self.diag,
								front.log.Level.Error,
								eloc,
								"logical operator requires bool operands",
								front.log.DiagCode.TypeMismatch
							);
							return self.tx.poison_t;
						}
						return self.tx.bool_t;
					}
					.Eq | .Ne | .Lt | .Le | .Gt | .Ge => {
						if (op == .Eq || op == .Ne)
							&& ((a.expr_kind(lhs) == front.aosoa.ExprKind.ModDecl
							&& a.expr_kind(rhs) == front.aosoa.ExprKind.NullLit)
							|| (a.expr_kind(rhs) == front.aosoa.ExprKind.ModDecl
							&& a.expr_kind(lhs) == front.aosoa.ExprKind.NullLit)) {
							return self.tx.bool_t;
						}
						if !middle.types.eq(lt, rt) {
							front.log.report(
							self.diag,
								front.log.Level.Error,
								eloc,
								"comparison operands must have identical types",
								front.log.DiagCode.TypeMismatch
							);
							return self.tx.poison_t;
						}
						let lu *mut middle.types.StType = middle.types.underlying(lt);
						if lu.kind == middle.types.TypeKind.TypeParam {
							if !middle.sema.generics.type_param.supports_op(
								a,
								.{ raw = lu.generic_param_id },
								op,
								opv
							) {
								front.log.report(
									self.diag,
									front.log.Level.Error,
									eloc,
									"comparison requires a numeric type-set constraint",
									front.log.DiagCode.TypeMismatch
								);
								return self.tx.poison_t;
							}
							return self.tx.bool_t;
						}
						if lu.kind == middle.types.TypeKind.Slice || lu.kind
							== middle.types.TypeKind.Struct || lu.kind
							== middle.types.TypeKind.Union || lu.kind == middle.types.TypeKind.Array
							|| (lu.kind == middle.types.TypeKind.Enum && lu.is_tagged_enum) {
							let mut mb [128]u8;
							let mut mp usize = 0;
							put.buf.str(
								&mb[0],
								&mp,
								128,
								"comparison operator cannot be applied to "
							);
							put.buf.str(&mb[0], &mp, 128, "aggregate, slice, or tagged enum types");
							front.log.report(
							self.diag,
								front.log.Level.Error,
								eloc,
								mb[0..mp],
								front.log.DiagCode.TypeMismatch
							);
							return self.tx.poison_t;
						}
						return self.tx.bool_t;
					}
					.Add | .Sub | .Mul | .Div | .Mod | .BitAnd | .BitOr | .BitXor | .Shl | .Shr => {
						let lu *mut middle.types.StType = middle.types.underlying(lt);
						let ru *mut middle.types.StType = middle.types.underlying(rt);
						if (op == .Add || op == .Sub)
							&& lu.kind == middle.types.TypeKind.Pointer
							&& (ru.kind == middle.types.TypeKind.UInt || ru.kind
							== middle.types.TypeKind.SInt) {
							return lt;
						}
						if op == .Sub
							&& lu.kind == middle.types.TypeKind.Pointer
							&& ru.kind == middle.types.TypeKind.Pointer {
							return self.tx.isize_t;
						}
						if !middle.types.eq(lt, rt) {
							front.log.report(
							self.diag,
								front.log.Level.Error,
								eloc,
								"binary operator requires operands of the same type",
								front.log.DiagCode.TypeMismatch
							);
							return self.tx.poison_t;
						}
						if lu.kind == middle.types.TypeKind.TypeParam {
							if !middle.sema.generics.type_param.supports_op(
								a,
								.{ raw = lu.generic_param_id },
								op,
								opv
							) {
								front.log.report(
									self.diag,
									front.log.Level.Error,
									eloc,
									"operator invalid for generic type-set constraint",
									front.log.DiagCode.TypeMismatch
								);
								return self.tx.poison_t;
							}
						} else {
							if (op == .Add || op == .Sub || op == .Mul)
								&& (opv == front.token.OpVariant.Wrap || opv
								== front.token.OpVariant.Sat) {
								if lu.kind != middle.types.TypeKind.UInt && lu.kind
									!= middle.types.TypeKind.SInt {
									front.log.report(
										self.diag,
										front.log.Level.Error,
										eloc,
										"operator `+%` requires integer operands",
										front.log.DiagCode.TypeMismatch
									);
									return self.tx.poison_t;
								}
							}
							if (op == .Add || op == .Sub || op == .Mul || op == .Div
								|| op == .Mod) && !self.tx.is_arith(lt) {
								front.log.report(
									self.diag,
									front.log.Level.Error,
									eloc,
									"arithmetic operator requires numeric operands",
									front.log.DiagCode.TypeMismatch
								);
								return self.tx.poison_t;
							}
						}
						if (op == .Div || op == .Mod) && rhs.is_valid()
							&& a.expr_kind(rhs) == front.aosoa.ExprKind.IntLit
							&& a.expr_int_val(rhs) == 0 {
							front.log.report(
							self.diag,
								front.log.Level.Error,
								eloc,
								if op == .Div { "division by zero" } else { "modulo by zero" },
								front.log.DiagCode.DivisionByZero
							);
						}
						if (op == .Shl || op == .Shr) && rhs.is_valid() {
							let rk = a.expr_kind(rhs);
							let r_op = a.expr_rhs(rhs);
							let is_neg_sh bool = rk == front.aosoa.ExprKind.Unary
								&& std.str.eq(a.expr_unary_op(rhs), "-") && r_op.is_valid()
								&& a.expr_kind(r_op) == front.aosoa.ExprKind.IntLit;
							let is_big_sh bool = lu.kind != middle.types.TypeKind.TypeParam
								&& lu.width > 0
								&& rk == front.aosoa.ExprKind.IntLit
								&& (a.expr_int_val(rhs) >= (lu.width cast u64));
							if is_neg_sh || is_big_sh {
								let mut mb [128]u8;
								let mut mp usize = 0;
								put.buf.str(&mb[0], &mp, 128, "shift count out of bounds for ");
								put.buf.u64(&mb[0], &mp, 128, lu.width cast u64);
								put.buf.str(&mb[0], &mp, 128, "-bit operand");
								front.log.report(
							self.diag,
									front.log.Level.Error,
									eloc,
									mb[0..mp],
									front.log.DiagCode.OutOfBounds
								);
							}
						}
						return lt;
					}
				}
			}
			.Assign => {
				let lhs = a.expr_lhs(e);
				let rhs = a.expr_rhs(e);
				if !is_ty.assignable_lvalue(self, lhs) {
					let mut reported_immut = false;
					if lhs.is_valid() {
						match a.expr_kind(lhs) {
							.Ident => {
								let lhsp = a.expr_path(lhs);
								if lhsp.len == 1 {
									let name0 []u8 = a.str(.{ raw = a.span_get(lhsp, 0) });
									let asym ?*middle.symbol.Symbol = self.scopes.lookup(name0);
									if asym != null {
										reported_immut = true;
										if asym.kind == middle.symbol.SymKind.Param {
											let mut mb [160]u8;
											let mut mp usize = 0;
											put.buf.str(
												&mb[0],
												&mp,
												160,
												"cannot assign to immutable parameter `"
											);
											put.buf.str(&mb[0], &mp, 160, name0);
											put.buf.str(&mb[0], &mp, 160, "`");
											let mut fb [128]u8;
											let mut fp usize = 0;
											put.buf.str(&fb[0], &fp, 128, "replace with `mut ");
											put.buf.str(&fb[0], &fp, 128, name0);
											put.buf.str(&fb[0], &fp, 128, "`");
											let mut rb [96]u8;
											let mut rp usize = 0;
											put.buf.str(&rb[0], &rp, 96, "mut ");
											put.buf.str(&rb[0], &rp, 96, name0);
											report_mutability_edit(
												self.diag,
												eloc,
												mb[0..mp],
												"parameter declared here",
												asym.loc,
												fb[0..fp],
												rb[0..rp],
												asym.loc
											);
										} else {
											let mut mb [160]u8;
											let mut mp usize = 0;
											put.buf.str(
												&mb[0],
												&mp,
												160,
												"cannot assign to immutable binding `"
											);
											put.buf.str(&mb[0], &mp, 160, name0);
											put.buf.str(&mb[0], &mp, 160, "`");
											front.log.report(
												self.diag,
												front.log.Level.Error,
												eloc,
												mb[0..mp],
												front.log.DiagCode.ImmutableAssignment
											);
										}
									}
								} else if lhsp.len > 1 {
									let qsym ?*middle.symbol.Symbol = self.lookup_qualified_span(
										lhsp,
										lhsp.len
									);
									if qsym != null && !qsym.is_mutable {
										reported_immut = true;
										front.log.report(
											self.diag,
											front.log.Level.Error,
											eloc,
											"cannot assign to immutable binding",
											front.log.DiagCode.ImmutableAssignment
										);
									}
								}
							}
							.Deref => {
								let sty ?*opaque = a.expr_sema_ty(a.expr_lhs(lhs));
								if sty != null {
									let inner_u = middle.types.underlying(
										(sty mutcast) cast *mut middle.types.StType
									);
									if inner_u.kind == middle.types.TypeKind.Pointer
										&& !inner_u.is_mutable {
										reported_immut = true;
										front.log.report(
											self.diag,
											front.log.Level.Error,
											eloc,
											"cannot assign through immutable pointer",
											front.log.DiagCode.ImmutableAssignment
										);
									}
								}
							}
							.Index | .Member | .TupleIndex => {
								if a.expr_kind(lhs) == front.aosoa.ExprKind.Member {
									let mut chain = front.aosoa.ValList<[]u8>.empty();
									if extract_member_chain(a, lhs, &chain) && chain.len >= 2
										&& self.scopes.lookup(chain.data[0]) == null {
										let qsym ?*middle.symbol.Symbol = self.lookup_qualified(
											&chain,
											chain.len
										);
										chain.free_array();
										if qsym != null && !qsym.is_mutable {
											reported_immut = true;
											front.log.report(
												self.diag,
												front.log.Level.Error,
												eloc,
												"cannot assign to immutable binding",
												front.log.DiagCode.ImmutableAssignment
											);
										}
									} else {
										chain.free_array();
									}
								}
								if !reported_immut {
									let base = a.expr_lhs(lhs);
									let sty ?*opaque = a.expr_sema_ty(base);
									if sty != null {
										let inner_u = middle.types.underlying(
											(sty mutcast) cast *mut middle.types.StType
										);
										if inner_u.kind == middle.types.TypeKind.Pointer
											&& !inner_u.is_mutable {
											reported_immut = true;
											front.log.report(
												self.diag,
												front.log.Level.Error,
												eloc,
												"cannot assign through immutable pointer",
												front.log.DiagCode.ImmutableAssignment
											);
										} else if inner_u.kind == middle.types.TypeKind.Slice
											&& !inner_u.is_mutable {
											reported_immut = true;
											front.log.report(
												self.diag,
												front.log.Level.Error,
												eloc,
												"cannot assign through immutable slice",
												front.log.DiagCode.ImmutableAssignment
											);
										} else if !middle.types.is_ty.poison(inner_u) {
											let bk = a.expr_kind(base);
											if bk == .Ident || bk == .Deref || bk == .Index
												|| bk == .Member || bk == .TupleIndex {
												reported_immut = true;
												front.log.report(
													self.diag,
													front.log.Level.Error,
													eloc,
													"cannot assign to immutable lvalue",
													front.log.DiagCode.ImmutableAssignment
												);
											}
										}
									}
								}
							}
							_ => {}
						}
					}
					if !reported_immut {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"left-hand side of assignment is not a valid lvalue",
							front.log.DiagCode.InvalidAssignment
						);
					}
				}
				let mut lt *mut middle.types.StType = self.check_expr(lhs, null);
				if self.in_pure_fn && !pure_local.expr(self,lhs) {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						eloc,
						"cannot write to external or volatile memory in $fn.pure function",
						front.log.DiagCode.InvalidAttribute
					);
				}
				let mut rt *mut middle.types.StType = self.check_expr(rhs, lt);
				if lt.kind == .IntLit || lt.kind == .FloatLit {
					let refreshed ?*opaque = a.expr_sema_ty(lhs);
					if refreshed != null {
						lt = (refreshed mutcast) cast *mut middle.types.StType;
					}
				}
				if (lt.kind == .IntLit || lt.kind == .FloatLit)
					&& rt.kind != .IntLit && rt.kind != .FloatLit
					&& !middle.types.is_ty.poison(rt)
					&& sema_numeric_compatible(a, rt, lt.kind == .FloatLit) {
					self.bind_inferred_lit(lhs, rt);
					lt = rt;
				} else if (lt.kind == .IntLit && rt.kind == .IntLit)
					|| (lt.kind == .FloatLit && rt.kind == .FloatLit) {
					self.record_inferred_lit_edge(lhs, rhs);
					self.record_inferred_lit_edge(e, lhs);
				}
				let op = a.expr_op(e);
				if a.expr_flag(e, front.aosoa.expr_flag.is_kind.COMPOUND_ASSIGN) {
					let lu_cmp *mut middle.types.StType = middle.types.underlying(lt);
					if lu_cmp.kind == middle.types.TypeKind.TypeParam
						&& !middle.sema.generics.type_param.supports_op(
							a,
							.{ raw = lu_cmp.generic_param_id },
							op,
							a.expr_op_variant(e)
						) {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"compound assignment invalid for generic constraint",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
				}
				if a.expr_flag(e, front.aosoa.expr_flag.is_kind.COMPOUND_ASSIGN)
					&& (op == .Div || op == .Mod) && rhs.is_valid()
					&& a.expr_kind(rhs) == front.aosoa.ExprKind.IntLit
					&& a.expr_int_val(rhs) == 0 {
					front.log.report(
							self.diag,
						front.log.Level.Error,
						eloc,
						if op == .Div { "division by zero" } else { "modulo by zero" },
						front.log.DiagCode.DivisionByZero
					);
				}
				if !middle.types.is_ty.poison(lt) && !middle.types.is_ty.poison(rt)
					&& !middle.types.is_ty.assignable(lt, rt) {
					report.mismatch.ty(
						self,
						a.expr_span(rhs),
						"assignment type mismatch",
						lt,
						rt,
						"assignment target is here",
						a.expr_loc(lhs)
					);
				}
				return lt;
			}
			.Mutcast => {
				let src_ty *mut middle.types.StType = self.check_expr(a.expr_lhs(e), null);
				if middle.types.is_ty.poison(src_ty) {
					return self.tx.poison_t;
				}
				let su *mut middle.types.StType = middle.types.underlying(src_ty);
				if su.kind != middle.types.TypeKind.Pointer
					&& su.kind != middle.types.TypeKind.Slice {
					front.log.report(
							self.diag,
						front.log.Level.Error,
						eloc,
						"mutcast requires a pointer or slice operand",
						front.log.DiagCode.TypeMismatch
					);
					return self.tx.poison_t;
				}
				if su.is_mutable {
					front.log.report(
							self.diag,
						front.log.Level.Error,
						eloc,
						"mutcast operand is already mutable",
						front.log.DiagCode.TypeMismatch
					);
					return self.tx.poison_t;
				}
				if su.kind == middle.types.TypeKind.Slice {
					return self.tx.slice(su.base_type(), true, su.is_volatile);
				}
				return self.tx.pointer_with(
					su.base_type(),
					true,
					su.is_volatile,
					su.is_many,
					su.is_nullable
				);
			}
			.Cast => {
				let lhs = a.expr_lhs(e);
				let src_ty *mut middle.types.StType = self.check_expr(lhs, null);
				let mut dst_ty *mut middle.types.StType = self.tx.poison_t;
				let cty = a.expr_cast_type(e);
				let is_bitcast = a.expr_flag(e, front.aosoa.expr_flag.is_kind.BITCAST);
				if cty.is_valid() {
					dst_ty = self.resolve_type(cty);
					if middle.types.contains_inferred(dst_ty) {
						if expected != null {
							if !middle.types.is_ty.poison(expected)
								&& expected.kind != middle.types.TypeKind.IntLit
								&& expected.kind != middle.types.TypeKind.FloatLit {
								dst_ty = self.unify_inferred(dst_ty, expected);
							}
						}
						if middle.types.contains_inferred(dst_ty)
							&& !middle.types.is_ty.poison(src_ty) {
							dst_ty = self.unify_inferred(dst_ty, src_ty);
						}
						if middle.types.contains_inferred(dst_ty) {
							front.log.report(
								self.diag,
								front.log.Level.Error,
								eloc,
								if is_bitcast {
									"cannot infer target type for bitcast; add an explicit type"
								} else {
									"cannot infer target type for cast; add an explicit type"
								},
								front.log.DiagCode.TypeMismatch
							);
							return self.tx.poison_t;
						}
					}
				} else if expected != null {
					if !middle.types.is_ty.poison(expected)
						&& expected.kind != middle.types.TypeKind.IntLit
						&& expected.kind != middle.types.TypeKind.FloatLit {
						dst_ty = expected;
					} else if middle.types.is_ty.poison(expected) {
						return self.tx.poison_t;
					} else {
						front.log.report(
								self.diag,
							front.log.Level.Error,
							eloc,
							if is_bitcast {
								"cannot infer target type for bitcast; add an explicit type"
							} else {
								"cannot infer target type for cast; add an explicit type"
							},
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
				} else {
					front.log.report(
							self.diag,
						front.log.Level.Error,
						eloc,
						if is_bitcast {
							"cannot infer target type for bitcast; add an explicit type"
						} else {
							"cannot infer target type for cast; add an explicit type"
						},
						front.log.DiagCode.TypeMismatch
					);
					return self.tx.poison_t;
				}
				let src_u *mut middle.types.StType = middle.types.underlying(src_ty);
				let dst_u *mut middle.types.StType = middle.types.underlying(dst_ty);
				if !middle.types.is_ty.poison(src_ty) && !middle.types.is_ty.poison(dst_ty)
					&& (src_u.kind == middle.types.TypeKind.TypeParam
					|| dst_u.kind == middle.types.TypeKind.TypeParam) {
					let src_ok bool = if src_u.kind == middle.types.TypeKind.TypeParam {
						middle.sema.generics.type_param.all.arith(
							a,
							.{ raw = src_u.generic_param_id }
						)
					} else {
						self.tx.is_arith(src_u)
					};
					let dst_ok bool = if dst_u.kind == middle.types.TypeKind.TypeParam {
						middle.sema.generics.type_param.all.arith(
							a,
							.{ raw = dst_u.generic_param_id }
						)
					} else {
						self.tx.is_arith(dst_u)
					};
					let abs_bitcast_ok bool = is_bitcast
						&& (middle.types.has_abstract(src_u)
						|| middle.types.has_abstract(dst_u));
					if !src_ok || !dst_ok || (is_bitcast && !abs_bitcast_ok) {
						let mut sb [64]u8;
						let mut db [64]u8;
						let sstr []u8 = middle.types.format(src_ty, &sb[0], 64);
						let dstr []u8 = middle.types.format(dst_ty, &db[0], 64);
						let mut mb [160]u8;
						let mut mp usize = 0;
						put.buf.str(&mb[0], &mp, 160, "cannot cast between `");
						put.buf.str(&mb[0], &mp, 160, sstr);
						put.buf.str(&mb[0], &mp, 160, "` and `");
						put.buf.str(&mb[0], &mp, 160, dstr);
						put.buf.str(&mb[0], &mp, 160, "`");
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							mb[0..mp],
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					return dst_ty;
				}
				if !middle.types.is_ty.poison(src_ty) && !middle.types.is_ty.poison(dst_ty) {
					if ((src_u.kind == middle.types.TypeKind.Pointer
						&& dst_u.kind == middle.types.TypeKind.Pointer)
						|| (src_u.kind == middle.types.TypeKind.Slice
						&& dst_u.kind == middle.types.TypeKind.Slice))
						&& !src_u.is_mutable && dst_u.is_mutable {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							if is_bitcast {
								"bitcast cannot strip immutability; use 'mutcast'"
							} else {
								"cast cannot strip immutability; use 'mutcast'"
							},
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					if src_u.kind == middle.types.TypeKind.Pointer
						&& dst_u.kind == middle.types.TypeKind.Pointer
						&& src_u.is_nullable && !dst_u.is_nullable {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							if is_bitcast {
								"bitcast cannot strip nullability; check against `null` first"
							} else {
								"cast cannot strip nullability; check against `null` first"
							},
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					if !is_bitcast
						&& (src_u.kind == middle.types.TypeKind.UInt
						|| src_u.kind == middle.types.TypeKind.SInt
						|| src_u.kind == middle.types.TypeKind.IntLit)
						&& dst_u.kind == middle.types.TypeKind.Pointer && !dst_u.is_nullable {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"integer-to-pointer cast requires a nullable pointer type (`?*T` or `?[*]T`)",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
				}
				if !is_bitcast
					&& !middle.types.is_ty.poison(src_ty) && !middle.types.is_ty.poison(dst_ty) {
					let bad_bool bool = (src_u.kind == middle.types.TypeKind.Bool
						&& (dst_u.kind == middle.types.TypeKind.Pointer || dst_u.kind
						== middle.types.TypeKind.Float || dst_u.kind == middle.types.TypeKind.Enum))
						|| (dst_u.kind == middle.types.TypeKind.Bool
						&& (src_u.kind == middle.types.TypeKind.Pointer || src_u.kind
						== middle.types.TypeKind.Float || src_u.kind
						== middle.types.TypeKind.Enum));
					if bad_bool {
						let mut sb [64]u8;
						let mut db [64]u8;
						let sstr []u8 = middle.types.format(src_ty, &sb[0], 64);
						let dstr []u8 = middle.types.format(dst_ty, &db[0], 64);
						let mut mb [160]u8;
						let mut mp usize = 0;
						put.buf.str(&mb[0], &mp, 160, "cannot cast between `");
						put.buf.str(&mb[0], &mp, 160, sstr);
						put.buf.str(&mb[0], &mp, 160, "` and `");
						put.buf.str(&mb[0], &mp, 160, dstr);
						put.buf.str(&mb[0], &mp, 160, "`");
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							mb[0..mp],
							front.log.DiagCode.TypeMismatch
						);
					}
					if src_u.kind == middle.types.TypeKind.Pointer && dst_u.kind
						== middle.types.TypeKind.Pointer && src_u.is_volatile
						&& !dst_u.is_volatile {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"cast cannot discard `volatile` qualifier",
							front.log.DiagCode.TypeMismatch
						);
					}
				}
				if !is_bitcast && dst_u.kind == middle.types.TypeKind.Float {
					let fl = unwrap_float_lit(a, lhs);
					let sig_bits i32 =
						if dst_u.width == 16 { 11 } else if dst_u.width == 32 { 24 } else { 53 };
					if fl.is_valid()
						&& !a.expr_flag(fl, front.aosoa.expr_flag.FLT_LOSSY_OK)
						&& !is_ty.exact_float.bits(a.expr_str_val(fl), sig_bits) {
						let mut tb [64]u8;
						let tstr []u8 = middle.types.format(dst_ty, &tb[0], 64);
						let mut mb [200]u8;
						let mut mp usize = 0;
						put.buf.str(
							&mb[0],
							&mp,
							200,
							"floating-point literal value is not exactly representable in `"
						);
						put.buf.str(&mb[0], &mp, 200, tstr);
						put.buf.str(&mb[0], &mp, 200, "`; append `~` to agree to lossy rounding");
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							mb[0..mp],
							front.log.DiagCode.TypeMismatch
						);
					}
				}
				if !middle.types.is_ty.poison(src_ty)
					&& ((src_u.kind == middle.types.TypeKind.Enum && src_u.is_tagged_enum)
					|| src_u.kind == middle.types.TypeKind.Struct || src_u.kind
					== middle.types.TypeKind.Union || src_u.kind == middle.types.TypeKind.Slice
					|| src_u.kind == middle.types.TypeKind.Array) {
					if is_bitcast {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"bitcast requires scalar types",
							front.log.DiagCode.TypeMismatch
						);
					} else {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"cast operand must be scalar",
							front.log.DiagCode.TypeMismatch
						);
					}
					return self.tx.poison_t;
				}
				if is_bitcast && !middle.types.is_ty.poison(src_ty)
					&& !middle.types.is_ty.poison(dst_ty)
					&& !middle.types.has_abstract(src_ty)
					&& !middle.types.has_abstract(dst_ty) {
					let ptr_bytes = (self.tx.pointer_width / 8) cast usize;
					if middle.types.layout.size(src_ty, ptr_bytes)
						!= middle.types.layout.size(dst_ty, ptr_bytes) {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"bitcast requires source and target types of equal size",
							front.log.DiagCode.TypeMismatch
						);
					}
				}
				return dst_ty;
			}
			.Call => {
				let lhs = a.expr_lhs(e);
				let args = a.expr_args(e);
				let arg_len = args.len cast usize;
				let is_macro_call = a.expr_flag(e, front.aosoa.expr_flag.is_call.MACRO);
				let mut pre_callee_ty ?*mut middle.types.StType = null;
				if lhs.is_valid() && a.expr_kind(lhs) == front.aosoa.ExprKind.Ident
					&& a.expr_path(lhs).len == 1 {
					let lhsp = a.expr_path(lhs);
					let callee_name []u8 = a.str(.{ raw = a.span_get(lhsp, 0) });
					let cmp ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
					let mut sym ?*mut middle.symbol.Symbol = self.scopes.lookup_local(
						callee_name,
						self.local_scope_min_depth
					);
					if sym == null {
						if cmp != null {
							sym = self.lookup_in_mod_or_parents(cmp, callee_name);
						}
					}
					if sym == null {
						sym = self.lookup_impl_method(self.current_self_ty, callee_name);
					}
					if sym == null {
						sym = self.scopes.lookup(callee_name);
					}
					if sym != null {
						if sym.kind == middle.symbol.SymKind.Fn
							&& sym.fn_decl.is_valid() {
						// Check if multiple overloads exist in root scope (Concrete > Constrained
						// Generic > Unconstrained Generic)
						if self.scopes.scopes.len > 0 {
							let root_sc *middle.symbol.Scope = self.scopes.scopes.data[0];
							let sym_var =
								a.fn_flag(sym.fn_decl, front.aosoa.decl_flag.fn_decl.VARIADIC);
							let mut has_overload = !self.fn_accepts_arg_count(
								sym.fn_decl,
								sym_var,
								arg_len
							);
							if !has_overload {
								for let mut si usize = 0; si < root_sc.entries.len; si += 1 {
									let cand *mut middle.symbol.Symbol = root_sc.entries.data[si];
									if cand != sym && cand.kind == middle.symbol.SymKind.Fn
										&& cand.fn_decl.is_valid()
										&& std.str.eq(cand.simple, sym.simple)
										&& SemaContext.mod_paths_equal(
											&cand.mod_path,
											&sym.mod_path
										)
										&& self.fn_accepts_arg_count(
											cand.fn_decl,
											a.fn_flag(
												cand.fn_decl,
												front.aosoa.decl_flag.fn_decl.VARIADIC
											),
											arg_len
										) {
										has_overload = true;
										break;
									}
								}
							}
							if has_overload {
								let mut best_sym *mut middle.symbol.Symbol = sym;
								let mut best_score isize = -1;
								let mut best_exact = false;
								let mut tie_count usize = 0;
								let mut arg_tys_probe front.aosoa.PtrList<middle.types.StType> =
									front.aosoa.PtrList<middle.types.StType>.empty();
								for let mut ai usize = 0; ai < arg_len; ai += 1 {
									let ae front.aosoa.ExprId = .{ raw = a.span_get(args, ai) };
									let _ = arg_tys_probe.push(
										&self.aosoa.arena,
										self.check_expr(ae, null)
									);
								}
								for let mut si usize = 0; si < root_sc.entries.len; si += 1 {
									let cand *mut middle.symbol.Symbol = root_sc.entries.data[si];
									if cand.kind == middle.symbol.SymKind.Fn
										&& cand.fn_decl.is_valid()
										&& std.str.eq(cand.simple, sym.simple)
										&& SemaContext.mod_paths_equal(
											&cand.mod_path,
											&sym.mod_path
										) {
										let sc isize = self.score_overload_candidate(
											cand,
											&arg_tys_probe
										);
										let cand_exact = (a.fn_params(cand.fn_decl).len cast usize)
											== arg_len;
										if sc > best_score {
											best_score = sc;
											best_sym = cand;
											best_exact = cand_exact;
											tie_count = 1;
										} else if sc >= 0 && sc == best_score {
											if cand_exact && !best_exact {
												best_sym = cand;
												best_exact = true;
												tie_count = 1;
											} else if cand_exact == best_exact {
												tie_count += 1;
											}
										}
									}
								}
								if best_score >= 0 && tie_count > 1 {
									let mut mb [160]u8;
									let mut mp usize = 0;
									put.buf.str(
										&mb[0],
										&mp,
										160,
										"ambiguous call to overloaded function `"
									);
									put.buf.str(&mb[0], &mp, 160, sym.simple);
									put.buf.str(&mb[0], &mp, 160, "`");
									front.log.report(
										self.diag,
										front.log.Level.Error,
										eloc,
										mb[0..mp],
										front.log.DiagCode.InvalidCall
									);
									arg_tys_probe.free_array();
									return self.tx.poison_t;
								}
								if self.in_generic_def {
									let bu *mut middle.types.StType = middle.types.underlying(
										self.symbol_type(best_sym)
									);
									let mut best_matches = bu.kind == .Function
										&& self.fn_accepts_arg_count(
											best_sym.fn_decl,
											bu.fn_variadic,
											arg_len
										);
									if best_matches {
										for let mut ai usize = 0; ai < arg_len; ai += 1 {
											if !middle.types.is_ty.assignable(
												bu.fn_params.data[ai],
												arg_tys_probe.data[ai]
											) {
												best_matches = false;
												break;
											}
										}
									}
									if !best_matches {
										let mut cands = front.aosoa.PtrList<
											middle.symbol.Symbol
										>.empty();
										for let mut si usize = 0; si < root_sc.entries.len;
											si += 1 {
											let cand *mut middle.symbol.Symbol =
												root_sc.entries.data[si];
											if cand.kind == middle.symbol.SymKind.Fn
												&& cand.fn_decl.is_valid()
												&& std.str.eq(cand.simple, sym.simple)
												&& SemaContext.mod_paths_equal(
													&cand.mod_path,
													&sym.mod_path
												) {
												let _ = cands.push(&self.aosoa.arena, cand);
											}
										}
										let ts_sym ?*mut middle.symbol.Symbol =
											type_set_overload.match_call(
												self,
												&cands,
												&arg_tys_probe,
												sym.simple
											);
										cands.free_array();
										if ts_sym != null {
											best_sym = ts_sym;
										}
									}
								}
								arg_tys_probe.free_array();
								sym = best_sym;
								sym.used = true;
								let sym_ty *mut middle.types.StType = self.symbol_type(sym);
								a.set_expr_sema_sym(lhs, sym cast *opaque);
								a.set_expr_sema_ty(lhs, sym_ty cast *opaque);
								pre_callee_ty = sym_ty;
							}
						}
						}
					}
					if sym != null {
						if sym.kind == middle.symbol.SymKind.Fn
							&& sym.fn_decl.is_valid()
							&& a.fn_generic_params(sym.fn_decl).len > 0 {
							let isym ?*mut middle.symbol.Symbol = self.instantiate_generic_fn(
								sym,
								args,
								a.expr_generic_args(lhs),
								expected,
								a.expr_span(e)
							);
							if isym != null {
								self.check_macro_call_sigil(is_macro_call, sym, eloc);
								a.set_expr_sema_sym(lhs, isym cast *opaque);
								a.set_expr_sema_ty(lhs, self.symbol_type(isym) cast *opaque);
								let iu *mut middle.types.StType = middle.types.underlying(
									self.symbol_type(isym)
								);
								if iu.kind == middle.types.TypeKind.Function {
									for let mut i usize = 0; i < arg_len; i += 1 {
										let mut param_ty ?*mut middle.types.StType = null;
										if i < iu.fn_params.len {
											param_ty = iu.fn_params.data[i];
										}
										let ae front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
										let arg_ty *mut middle.types.StType = self.check_expr(
											ae,
											param_ty
										);
										if param_ty != null {
											if !middle.types.is_ty.poison(arg_ty)
												&& !middle.types.is_ty.assignable(
													param_ty,
													arg_ty
												) {
												report.mismatch.argument(
													self,
													ae,
													i,
													i,
													isym,
													param_ty,
													arg_ty
												);
											}
										}
									}
									if isym.fn_decl.is_valid() && arg_len < iu.fn_params.len {
										self.materialize_default_args(e, isym, iu, arg_len, 0);
									}
									return finalize_call_const_check(self, e, iu.return_type());
								}
							}
						} else if sym.kind == middle.symbol.SymKind.Fn
							&& sym.fn_decl.is_null() && sym.ty != null {
							let su *mut middle.types.StType = middle.types.underlying(
								self.symbol_type(sym)
							);
							if su.kind == middle.types.TypeKind.Function {
								a.set_expr_sema_sym(lhs, sym cast *opaque);
								a.set_expr_sema_ty(lhs, su cast *opaque);
								return finalize_call_const_check(self, e, su.return_type());
							}
						}
					}
				}
				if lhs.is_valid() && a.expr_kind(lhs) == front.aosoa.ExprKind.EnumMember {
					if expected != null {
						let eu *mut middle.types.StType = middle.types.underlying(expected);
						if eu.kind == middle.types.TypeKind.Enum
							&& eu.is_tagged_enum {
							let vidx = middle.types.field_index(eu, a.expr_member(lhs));
							if vidx >= 0 {
								if is_macro_call {
									self.check_macro_call_sigil(true, null, eloc);
								}
								let vinfo middle.types.EnumVariantInfo =
									eu.enum_variants.data[vidx cast usize];
								for let mut i usize = 0; i < arg_len; i += 1 {
									let mut pty ?*mut middle.types.StType = null;
									if i < vinfo.field_types.len {
										pty = vinfo.field_types.data[i];
									}
									let ae front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
									let aty *mut middle.types.StType = self.check_expr(ae, pty);
									if pty != null {
										if !middle.types.is_ty.poison(aty)
											&& !middle.types.is_ty.assignable(pty, aty) {
											report.mismatch.argument(
												self,
												ae,
												i,
												i,
												null,
												pty,
												aty
											);
										}
									}
								}
								a.set_expr_sema_ty(lhs, expected cast *opaque);
								a.set_expr_sema_ty(e, expected cast *opaque);
								return expected;
							}
						}
					}
				}
				if lhs.is_valid() && a.expr_kind(lhs) == front.aosoa.ExprKind.Member {
					let mut chain front.aosoa.ValList<[]u8> =
						front.aosoa.ValList<[]u8>.empty();
					let is_chain = extract_member_chain(a, lhs, &chain);
					if is_chain && chain.len >= 2 && self.scopes.lookup(chain.data[0]) == null {
						let trait_hit []u8 = self.resolve_trait_chain(&chain, chain.len - 1);
						if trait_hit.len > 0 && arg_len >= 1 {
							let mname []u8 = chain.data[chain.len - 1];
							let trait_lhs_e = a.expr_lhs(lhs);
							let tr_gargs_sp = a.expr_generic_args(trait_lhs_e);
							let mut tr_gargs = front.aosoa.PtrList<middle.types.StType>.empty();
							for let mut gi usize = 0; gi < (tr_gargs_sp.len cast usize); gi += 1 {
								let ga front.aosoa.GenericArgId = .{
									raw = a.span_get(tr_gargs_sp, gi)
								};
								let atr = a.garg_ty(ga);
								if atr.is_valid() {
									let _ = tr_gargs.push(
										&self.aosoa.arena,
										self.resolve_type(atr)
									);
								}
							}
							let arg0 front.aosoa.ExprId = .{ raw = a.span_get(args, 0) };
							let arg0_ty *mut middle.types.StType = self.check_expr(arg0, null);
							if !middle.types.is_ty.poison(arg0_ty) {
								let mut tbase *mut middle.types.StType =
									middle.types.underlying(arg0_ty);
								if tbase.kind == middle.types.TypeKind.Pointer {
									tbase = middle.types.underlying(tbase.base_type());
								}
								let mut tr_args_ptr ?*front.aosoa.PtrList<middle.types.StType> =
									null;
								if tr_gargs.len > 0 {
									tr_args_ptr = &tr_gargs;
								}
								let tres = self.lookup_impl_method_detailed(
									tbase,
									mname,
									true,
									is_macro_call,
									trait_hit,
									tr_args_ptr
								);
								let mut tsym ?*mut middle.symbol.Symbol = tres.sym;
								if tsym != null && tbase.kind == .TypeParam
									&& tsym.fn_decl.is_valid()
									&& a.fn_generic_params(tsym.fn_decl).len > 0 {
									let prev_self ?*mut middle.types.StType = self.current_self_ty;
									self.current_self_ty = tbase;
									let inst_t = self.instantiate_generic_fn(
										tsym,
										args,
										a.expr_generic_args(lhs),
										expected,
										a.expr_span(e)
									);
									self.current_self_ty = prev_self;
									if inst_t != null {
										tsym = inst_t;
									}
								}
								if tsym == null {
									for let mut gi usize = 0; gi < self.generic_methods.len
										&& tsym == null; gi += 1 {
										let gme = self.generic_methods.data[gi];
										if !gme.is_inherent
											&& std.str.eq(gme.trait_name, trait_hit)
											&& middle.types.eq(gme.target_ty, tbase)
											&& std.str.eq(a.fn_name(gme.fn_decl), mname)
											&& a.fn_flag(
												gme.fn_decl,
												front.aosoa.decl_flag.fn_decl.MACRO
											) == is_macro_call {
											let prev_self ?*mut middle.types.StType =
												self.current_self_ty;
											self.current_self_ty = tbase;
											let mut osym = middle.symbol.Symbol.new(
												.Fn,
												mname,
												a.fn_loc(gme.fn_decl)
											);
											osym.fn_decl = gme.fn_decl;
											osym.mod_path = gme.mod_path;
											osym.is_imported = gme.is_imported;
											osym.is_pub = true;
											tsym = self.instantiate_generic_fn(
												&osym,
												args,
												a.expr_generic_args(lhs),
												expected,
												a.expr_span(e)
											);
											self.current_self_ty = prev_self;
											break;
										}
									}
								}
								if tsym != null {
									let tu *mut middle.types.StType = middle.types.underlying(
										self.symbol_type(tsym)
									);
									if tu.kind == middle.types.TypeKind.Function {
										a.set_expr_flag(
											e,
											front.aosoa.expr_flag.is_call.METHOD,
											false
										);
										self.check_macro_call_sigil(is_macro_call, tsym, eloc);
										a.set_expr_sema_sym(lhs, tsym cast *opaque);
										a.set_expr_sema_ty(
											lhs,
											self.symbol_type(tsym) cast *opaque
										);
										let exp_a = tu.fn_params.len;
										let min_a = if tsym.fn_decl.is_valid() {
											self.min_required_args(tsym.fn_decl)
										} else {
											exp_a
										};
										if (!tu.fn_variadic
											&& (arg_len < min_a || arg_len > exp_a))
											|| (tu.fn_variadic && arg_len < min_a) {
											report.call_arity(
												self,
												e,
												tsym,
												arg_len,
												if arg_len < min_a { min_a } else { exp_a },
												0,
												tu.fn_variadic
											);
											chain.free_array();
											return finalize_call_const_check(
												self,
												e,
												tu.return_type()
											);
										}
										for let mut i usize = 0; i < arg_len; i += 1 {
											let mut pty ?*mut middle.types.StType = null;
											if i < tu.fn_params.len {
												pty = tu.fn_params.data[i];
											}
											let ae front.aosoa.ExprId = .{
												raw = a.span_get(args, i)
											};
											let aty *mut middle.types.StType = self.check_expr(
												ae,
												pty
											);
											if pty != null && !middle.types.is_ty.poison(aty)
												&& !middle.types.is_ty.assignable(pty, aty) {
												report.mismatch.argument(
													self,
													ae,
													i,
													i,
													tsym,
													pty,
													aty
												);
											}
										}
										if tsym.fn_decl.is_valid() && arg_len < exp_a {
											self.materialize_default_args(
												e,
												tsym,
												tu,
												arg_len,
												0
											);
										}
										if tsym.fn_decl.is_valid()
											&& a.fn_flag(
												tsym.fn_decl,
												front.aosoa.decl_flag.fn_decl.MACRO
											) {
											let prev_ms = self.current_self_ty;
											self.current_self_ty = tbase;
											let def_args = a.expr_default_args(e);
											let mut comb front.aosoa.ValList<u32> =
												front.aosoa.ValList<u32>.empty();
											for let mut ai usize = 0; ai < arg_len; ai += 1 {
												let _ = comb.push(
													&a.arena,
													a.span_get(args, ai)
												);
											}
											for let mut di usize = 0;
												di < (def_args.len cast usize); di += 1 {
												let _ = comb.push(
													&a.arena,
													a.span_get(def_args, di)
												);
											}
											let comb_sp = a.push_u32_span(comb.data[0..comb.len]);
											comb.free_array();
											self.check_macro_expansion(tsym, tu, e, comb_sp);
											self.current_self_ty = prev_ms;
										}
										chain.free_array();
										return finalize_call_const_check(
											self,
											e,
											tu.return_type()
										);
									}
								}
							}
						}
						let mut qsym ?*mut middle.symbol.Symbol = self.lookup_qualified(
							&chain,
							chain.len
						);
						if qsym != null && qsym.kind == middle.symbol.SymKind.Fn
							&& qsym.fn_decl.is_valid()
							&& !a.fn_flag(qsym.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO) {
							let target_name []u8 = chain.data[chain.len - 1];
							let mod_len = chain.len - 1;
							let mut has_q_ov = false;
							for let mut si usize = 0; si < self.imported_syms.len; si += 1 {
								let qs = self.imported_syms.data[si];
								if qs.sym != qsym && qs.sym.kind == middle.symbol.SymKind.Fn
									&& qs.sym.fn_decl.is_valid()
									&& std.str.eq(qs.sym.simple, target_name)
									&& qs.mod_path.len == mod_len {
									let mut mm = true;
									for let mut mj usize = 0; mj < mod_len; mj += 1 {
										if !std.str.eq(qs.mod_path.data[mj], chain.data[mj]) {
											mm = false;
											break;
										}
									}
									if mm {
										has_q_ov = true;
										break;
									}
								}
							}
							if has_q_ov {
								let mut arg_tys_probe front.aosoa.PtrList<middle.types.StType> =
									front.aosoa.PtrList<middle.types.StType>.empty();
								for let mut ai usize = 0; ai < arg_len; ai += 1 {
									let ae front.aosoa.ExprId = .{ raw = a.span_get(args, ai) };
									let _ = arg_tys_probe.push(
										&self.aosoa.arena,
										self.check_expr(ae, null)
									);
								}
								let mut best_q *mut middle.symbol.Symbol = qsym;
								let mut best_q_score isize = self.score_overload_candidate(
									qsym,
									&arg_tys_probe
								);
								let mut best_q_exact = qsym.fn_decl.is_valid()
									&& (a.fn_params(qsym.fn_decl).len cast usize) == arg_len;
								let mut tie_count usize = if best_q_score >= 0 { 1 } else { 0 };
								for let mut si usize = 0; si < self.imported_syms.len; si += 1 {
									let qs = self.imported_syms.data[si];
									if qs.sym != qsym && qs.sym.kind == middle.symbol.SymKind.Fn
										&& qs.sym.fn_decl.is_valid()
										&& std.str.eq(qs.sym.simple, target_name)
										&& qs.mod_path.len == mod_len {
										let mut mm = true;
										for let mut mj usize = 0; mj < mod_len; mj += 1 {
											if !std.str.eq(qs.mod_path.data[mj], chain.data[mj]) {
												mm = false;
												break;
											}
										}
										if mm {
											let sc isize = self.score_overload_candidate(
												qs.sym,
												&arg_tys_probe
											);
											let cand_exact = (a.fn_params(qs.sym.fn_decl).len
												cast usize) == arg_len;
											if sc > best_q_score {
												best_q_score = sc;
												best_q = qs.sym;
												best_q_exact = cand_exact;
												tie_count = 1;
											} else if sc >= 0 && sc == best_q_score {
												if cand_exact && !best_q_exact {
													best_q = qs.sym;
													best_q_exact = true;
													tie_count = 1;
												} else if cand_exact == best_q_exact {
													tie_count += 1;
												}
											}
										}
									}
								}
								if best_q_score >= 0 && tie_count > 1 {
									let mut mb [160]u8;
									let mut mp usize = 0;
									put.buf.str(
										&mb[0],
										&mp,
										160,
										"ambiguous call to overloaded function `"
									);
									put.buf.str(&mb[0], &mp, 160, target_name);
									put.buf.str(&mb[0], &mp, 160, "`");
									front.log.report(
										self.diag,
										front.log.Level.Error,
										eloc,
										mb[0..mp],
										front.log.DiagCode.InvalidCall
									);
									arg_tys_probe.free_array();
									return self.tx.poison_t;
								}
								arg_tys_probe.free_array();
								qsym = best_q;
							}
						}
						if qsym != null {
							if qsym.kind == middle.symbol.SymKind.Fn
								&& qsym.fn_decl.is_valid()
								&& a.fn_generic_params(qsym.fn_decl).len > 0 {
								let inst_q ?*mut middle.symbol.Symbol = self.instantiate_generic_fn(
									qsym,
									args,
									a.expr_generic_args(lhs),
									expected,
									a.expr_span(e)
								);
								if inst_q != null {
									qsym = inst_q;
								}
							}
						}
						if qsym != null {
							let mut qu *mut middle.types.StType = middle.types.underlying(
								self.symbol_type(qsym)
							);
							if qu.kind == middle.types.TypeKind.Function {
								// Check if another overload in imported_syms matches arg types
								// better
								let mut exact_match = if qsym.fn_decl.is_valid() {
									self.fn_accepts_arg_count(
										qsym.fn_decl,
										qu.fn_variadic,
										arg_len
									)
								} else {
									arg_len == qu.fn_params.len
								};
								if exact_match {
									for let mut ai usize = 0; ai < arg_len; ai += 1 {
										let ae front.aosoa.ExprId = .{ raw = a.span_get(args, ai) };
										let aty *mut middle.types.StType = self.check_expr(
											ae,
											qu.fn_params.data[ai]
										);
										if !middle.types.is_ty.assignable(
											qu.fn_params.data[ai],
											aty
										) {
											exact_match = false;
											break;
										}
									}
								}
								if !exact_match {
									let target_name []u8 = chain.data[chain.len - 1];
									let mod_len = chain.len - 1;
									let mut found_ov = false;
									let mut cands = front.aosoa.PtrList<
										middle.symbol.Symbol
									>.empty();
									for let mut si usize = 0; si
										< self.imported_syms.len; si += 1 {
										let qs = self.imported_syms.data[si];
										if qs.sym.kind == middle.symbol.SymKind.Fn
											&& std.str.eq(qs.sym.simple, target_name)
											&& qs.mod_path.len == mod_len {
											let mut mm = true;
											for let mut mj usize = 0; mj < mod_len; mj += 1 {
												if !std.str.eq(
													qs.mod_path.data[mj],
													chain.data[mj]
												) {
													mm = false;
													break;
												}
											}
											if mm {
												if self.in_generic_def {
													let _ = cands.push(&self.aosoa.arena, qs.sym);
												}
												let cqu *mut middle.types.StType =
													middle.types.underlying(
														self.symbol_type(qs.sym)
													);
												if cqu.kind
													== middle.types.TypeKind.Function
													&& (if qs.sym.fn_decl.is_valid() {
														self.fn_accepts_arg_count(
															qs.sym.fn_decl,
															cqu.fn_variadic,
															arg_len
														)
													} else {
														cqu.fn_params.len == arg_len
													}) {
													let mut ok_ov = true;
													for let mut ai usize = 0; ai
														< arg_len; ai += 1 {
														let ae front.aosoa.ExprId = .{
															raw = a.span_get(args, ai)
														};
														let aty *mut middle.types.StType =
															self.check_expr(
																ae,
																cqu.fn_params.data[ai]
															);
														if !middle.types.is_ty.assignable(
															cqu.fn_params.data[ai],
															aty
														) {
															ok_ov = false;
															break;
														}
													}
													if ok_ov {
														qsym = qs.sym;
														qu = cqu;
														found_ov = true;
														break;
													}
												}
											}
										}
									}
									if !found_ov && self.in_generic_def && cands.len > 0 {
										let mut qarg_tys = front.aosoa.PtrList<
											middle.types.StType
										>.empty();
										for let mut ai usize = 0; ai < arg_len; ai += 1 {
											let ae front.aosoa.ExprId = .{
												raw = a.span_get(args, ai)
											};
											let _ = qarg_tys.push(
												&self.aosoa.arena,
												self.check_expr(ae, null)
											);
										}
										let ts_sym ?*mut middle.symbol.Symbol =
											type_set_overload.match_call(
												self,
												&cands,
												&qarg_tys,
												target_name
											);
										qarg_tys.free_array();
										if ts_sym != null {
											qsym = ts_sym;
											qu = middle.types.underlying(
												self.symbol_type(qsym)
											);
										}
									}
									cands.free_array();
								}
							}
							chain.free_array();
							a.set_expr_sema_sym(lhs, qsym cast *opaque);
							a.set_expr_sema_ty(lhs, self.symbol_type(qsym) cast *opaque);
							if qu.kind == middle.types.TypeKind.Function {
								self.check_macro_call_sigil(is_macro_call, qsym, eloc);
								if qsym.fn_decl.is_valid()
									&& a.fn_flag(
										qsym.fn_decl,
										front.aosoa.decl_flag.fn_decl.MACRO
									) {
									let min_qm = self.min_required_args(qsym.fn_decl);
									if (!qu.fn_variadic
										&& (arg_len < min_qm || arg_len > qu.fn_params.len))
										|| (qu.fn_variadic && arg_len < min_qm) {
										report.call_arity(
											self,
											e,
											qsym,
											arg_len,
											if arg_len < min_qm {
												min_qm
											} else {
												qu.fn_params.len
											},
											0,
											qu.fn_variadic
										);
										return finalize_call_const_check(self, e, qu.return_type());
									}
									for let mut i usize = 0; i < arg_len; i += 1 {
										let _ = self.check_expr(
											.{ raw = a.span_get(args, i) },
											null
										);
									}
									if arg_len < qu.fn_params.len {
										self.materialize_default_args(e, qsym, qu, arg_len, 0);
									}
									let qdef_args = a.expr_default_args(e);
									if qdef_args.len > 0 {
										let mut comb front.aosoa.ValList<u32> =
											front.aosoa.ValList<u32>.empty();
										for let mut ai usize = 0; ai < arg_len; ai += 1 {
											let _ = comb.push(&a.arena, a.span_get(args, ai));
										}
										for let mut di usize = 0; di < (qdef_args.len cast usize);
											di += 1 {
											let _ = comb.push(
												&a.arena,
												a.span_get(qdef_args, di)
											);
										}
										let comb_sp = a.push_u32_span(comb.data[0..comb.len]);
										comb.free_array();
										self.check_macro_expansion(qsym, qu, e, comb_sp);
									} else {
										self.check_macro_expansion(qsym, qu, e, args);
									}
									return finalize_call_const_check(self, e, qu.return_type());
								}
								let min_args_q usize = if qsym.fn_decl.is_valid() {
									self.min_required_args(qsym.fn_decl)
								} else {
									qu.fn_params.len
								};
								if (!qu.fn_variadic
									&& (arg_len < min_args_q || arg_len > qu.fn_params.len))
									|| (qu.fn_variadic && arg_len < min_args_q) {
									report.call_arity(
										self,
										e,
										qsym,
										arg_len,
										if arg_len < min_args_q {
											min_args_q
										} else {
											qu.fn_params.len
										},
										0,
										qu.fn_variadic
									);
									return finalize_call_const_check(self, e, qu.return_type());
								}
								for let mut i usize = 0; i < arg_len; i += 1 {
									let mut param_ty ?*mut middle.types.StType = null;
									if i < qu.fn_params.len {
										param_ty = qu.fn_params.data[i];
									}
									let ae front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
									let arg_ty *mut middle.types.StType = self.check_expr(
										ae,
										param_ty
									);
									if param_ty != null {
										if !middle.types.is_ty.poison(arg_ty)
											&& !middle.types.is_ty.assignable(param_ty, arg_ty) {
											report.mismatch.argument(
												self,
												ae,
												i,
												i,
												qsym,
												param_ty,
												arg_ty
											);
										}
									}
								}
								if qsym.fn_decl.is_valid() && arg_len < qu.fn_params.len {
									self.materialize_default_args(e, qsym, qu, arg_len, 0);
								}
								return finalize_call_const_check(self, e, qu.return_type());
							}
						}
					}
					chain.free_array();

					let rcv_expr = a.expr_lhs(lhs);
					let mem_name []u8 = a.expr_member(lhs);
					let lhs_gargs = a.expr_generic_args(lhs);
					let recv_ty *mut middle.types.StType = self.check_expr(rcv_expr, null);
					if !middle.types.is_ty.poison(recv_ty) {
						let mut base_u *mut middle.types.StType = middle.types.underlying(
							recv_ty
						);
						if base_u.kind == middle.types.TypeKind.Enum
							&& base_u.is_tagged_enum {
							let vidx = middle.types.field_index(base_u, mem_name);
							if vidx >= 0 {
								if is_macro_call {
									self.check_macro_call_sigil(true, null, eloc);
								}
								let vinfo middle.types.EnumVariantInfo =
									base_u.enum_variants.data[vidx cast usize];
								for let mut i usize = 0; i < arg_len; i += 1 {
									let mut pty ?*mut middle.types.StType = null;
									if i < vinfo.field_types.len {
										pty = vinfo.field_types.data[i];
									}
									let ae front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
									let aty *mut middle.types.StType = self.check_expr(ae, pty);
									if pty != null {
										if !middle.types.is_ty.poison(aty)
											&& !middle.types.is_ty.assignable(pty, aty) {
											report.mismatch.argument(
												self,
												ae,
												i,
												i,
												null,
												pty,
												aty
											);
										}
									}
								}
								a.set_expr_sema_ty(lhs, recv_ty cast *opaque);
								return recv_ty;
							}
						}
						if base_u.kind == middle.types.TypeKind.Pointer {
							base_u = middle.types.underlying(base_u.base_type());
						}
						if base_u.generic_args.len == 0 && expected != null {
							let eu *mut middle.types.StType = middle.types.underlying(
								expected
							);
							let eu_sym_opt ?*opaque = eu.generic_origin_sym;
							if eu.generic_origin_name.len > 0 && (
								(eu_sym_opt != null
									&& middle.types.eq(
										(eu_sym_opt cast *middle.symbol.Symbol).ty,
										base_u
									))
								|| (eu_sym_opt == null
									&& std.str.eq(eu.generic_origin_name, base_u.name))
							) {
								base_u = eu;
							}
						}
						let mres = self.lookup_impl_method_detailed(
							base_u,
							mem_name,
							true,
							is_macro_call,
							"",
							null
						);
						if mres.is_ambiguous {
							let mut mb [220]u8;
							let mut mp usize = 0;
							put.buf.str(&mb[0], &mp, 220, "ambiguous method `");
							put.buf.str(&mb[0], &mp, 220, mem_name);
							put.buf.str(&mb[0], &mp, 220, "` from traits `");
							put.buf.str(&mb[0], &mp, 220, mres.conflict_a);
							put.buf.str(&mb[0], &mp, 220, "` and `");
							put.buf.str(&mb[0], &mp, 220, mres.conflict_b);
							put.buf.str(&mb[0], &mp, 220, "`; disambiguate with `");
							put.buf.str(&mb[0], &mp, 220, mres.conflict_a);
							put.buf.str(&mb[0], &mp, 220, ".");
							put.buf.str(&mb[0], &mp, 220, mem_name);
							put.buf.str(&mb[0], &mp, 220, "(...)`");
							front.log.report(
								self.diag,
								front.log.Level.Error,
								eloc,
								mb[0..mp],
								front.log.DiagCode.InvalidCall
							);
							return self.tx.poison_t;
						}
						let mut msym ?*mut middle.symbol.Symbol = mres.sym;
						if msym != null && base_u.kind == .TypeParam && msym.fn_decl.is_valid()
							&& a.fn_generic_params(msym.fn_decl).len > 0 {
							let prev_self ?*mut middle.types.StType = self.current_self_ty;
							self.current_self_ty = base_u;
							let mprms = a.fn_params(msym.fn_decl);
							let mut call_args = args;
							if mprms.len > 0 && SemaContext.is_receiver_param_type(
								self.resolve_type(a.param_ty(.{ raw = a.span_get(mprms, 0) })),
								base_u
							) {
								let mut all_args = front.aosoa.ValList<u32>.empty();
								let _ = all_args.push(&a.arena, rcv_expr.raw);
								for let mut ai usize = 0; ai < arg_len; ai += 1 {
									let _ = all_args.push(&a.arena, a.span_get(args, ai));
								}
								call_args = a.push_u32_span(all_args.data[0..all_args.len]);
								all_args.free_array();
							}
							let inst_m = self.instantiate_generic_fn(
								msym,
								call_args,
								lhs_gargs,
								expected,
								a.expr_span(e)
							);
							self.current_self_ty = prev_self;
							if inst_m != null {
								msym = inst_m;
							}
						}
						if msym == null {
							let mut is_assoc_rcv = false;
							if a.expr_kind(rcv_expr) == .Ident && a.expr_path(rcv_expr).len == 1 {
								let rp = a.expr_path(rcv_expr);
								if std.str.eq(a.str(.{ raw = a.span_get(rp, 0) }), "Self") {
									is_assoc_rcv = true;
								}
							}
							let rsym_g ?*opaque = a.expr_sema_sym(rcv_expr);
							if rsym_g != null {
								let rsym = rsym_g cast *middle.symbol.Symbol;
								if rsym.kind == .Struct || rsym.kind == .Union
									|| rsym.kind == .Enum || rsym.kind == .TypeBinding {
									is_assoc_rcv = true;
								}
							}
							for let mut gi usize = 0; gi < self.generic_methods.len && msym == null;
								gi += 1 {
								let gme = self.generic_methods.data[gi];
								if middle.types.eq(gme.target_ty, base_u)
									&& std.str.eq(a.fn_name(gme.fn_decl), mem_name)
									&& a.fn_flag(
										gme.fn_decl,
										front.aosoa.decl_flag.fn_decl.MACRO
									) == is_macro_call {
									let prev_self ?*mut middle.types.StType = self.current_self_ty;
									self.current_self_ty = base_u;
									let mut osym = middle.symbol.Symbol.new(
										.Fn,
										mem_name,
										a.fn_loc(gme.fn_decl)
									);
									osym.fn_decl = gme.fn_decl;
									osym.mod_path = gme.mod_path;
									osym.is_imported = gme.is_imported;
									osym.is_pub = gme.is_pub;
									let mprms = a.fn_params(gme.fn_decl);
									let mut call_args = args;
									if !is_assoc_rcv && mprms.len > 0
										&& SemaContext.is_receiver_param_type(
											self.resolve_type(
												a.param_ty(.{ raw = a.span_get(mprms, 0) })
											),
											base_u
										) {
										let mut all_args = front.aosoa.ValList<u32>.empty();
										let _ = all_args.push(&a.arena, rcv_expr.raw);
										for let mut ai usize = 0; ai < arg_len; ai += 1 {
											let _ = all_args.push(&a.arena, a.span_get(args, ai));
										}
										call_args = a.push_u32_span(all_args.data[0..all_args.len]);
										all_args.free_array();
									}
									msym = self.instantiate_generic_fn(
										&osym,
										call_args,
										lhs_gargs,
										expected,
										a.expr_span(e)
									);
									self.current_self_ty = prev_self;
									break;
								}
							}
							if msym == null && base_u.generic_origin_name.len > 0 {
								for let mut gi usize = 0; gi < self.generic_impls.len
									&& msym == null; gi += 1 {
									let ge = self.generic_impls.data[gi];
									let imp = ge.imp;
									let imp_tty = a.impl_target_type(imp);
									if self.generic_impl_matches_type(&ge, base_u) {
										let mut m = front.aosoa.null_id.decl.FN;
										let imp_methods = a.impl_methods(imp);
										let mj_len = imp_methods.len cast usize;
										for let mut mj usize = 0; mj < mj_len; mj += 1 {
											let cand front.aosoa.FnDeclId = .{
												raw = a.span_get(imp_methods, mj)
											};
											if std.str.eq(a.fn_name(cand), mem_name)
												&& a.fn_generic_params(cand).len > 0
												&& a.fn_flag(
													cand,
													front.aosoa.decl_flag.fn_decl.MACRO
												) == is_macro_call {
												m = cand;
												break;
											}
										}
										if m.is_null() && !a.impl_is_inherent(imp)
											&& a.impl_trait_name(imp).len > 0 {
											let itn []u8 = a.impl_trait_name(imp);
											for let mut ti usize = 0; ti < self.traits.len;
												ti += 1 {
												let tdecl = self.traits.data[ti];
												if std.str.eq(a.trait_name(tdecl), itn) {
													let tmethods = a.trait_methods(tdecl);
													for let mut tm usize = 0;
														tm < (tmethods.len cast usize); tm += 1 {
														let dm front.aosoa.FnDeclId = .{
															raw = a.span_get(tmethods, tm)
														};
														if std.str.eq(a.fn_name(dm), mem_name)
															&& a.fn_body(dm).is_valid()
															&& a.fn_generic_params(dm).len > 0
															&& a.fn_flag(
																dm,
																front.aosoa.decl_flag.fn_decl.MACRO
															) == is_macro_call {
															m = dm;
															break;
														}
													}
													break;
												}
											}
										}
										if m.is_valid() {
											let prev_len = self.generic_subst.len;
											let prev_self ?*mut middle.types.StType =
												self.current_self_ty;
											self.current_self_ty = base_u;
											let imp_gps = a.impl_generic_params(imp);
											let imp_tga = a.typeref_generic_args(imp_tty);
											let cnt usize = if imp_gps.len > 0 {
												imp_gps.len cast usize
											} else {
												imp_tga.len cast usize
											};
											for let mut k usize = 0;
												k < cnt && k < base_u.generic_args.len; k += 1 {
												let mut gname []u8 = "";
												if imp_gps.len > 0 {
													let gp front.aosoa.GenericParamId = .{
														raw = a.span_get(imp_gps, k)
													};
													gname = a.gparam_name(gp);
												} else {
													let garg front.aosoa.GenericArgId = .{
														raw = a.span_get(imp_tga, k)
													};
													let ga = a.garg_ty(garg);
													if ga.is_valid() {
														let gap = a.typeref_path(ga);
														if gap.len > 0 {
															gname = a.str(.{
																raw = a.span_get(gap, 0)
															});
														}
													}
												}
												let _ = self.generic_subst.push(
													&self.aosoa.arena,
													make_type_subst(
														gname,
														base_u.generic_args.data[k]
													)
												);
											}
											let mut osym = middle.symbol.Symbol.new(
												.Fn,
												mem_name,
												a.fn_loc(m)
											);
											osym.fn_decl = m;
											osym.mod_path = ge.mod_path;
											osym.is_imported = ge.is_imported;
											osym.is_pub = a.fn_flag(
												m,
												front.aosoa.decl_flag.fn_decl.PUB
											) || (!a.impl_is_inherent(imp)
												&& a.impl_trait_name(imp).len > 0);
											let mprms = a.fn_params(m);
											let mut call_args = args;
											if !is_assoc_rcv && mprms.len > 0
												&& SemaContext.is_receiver_param_type(
													self.resolve_type(
														a.param_ty(.{ raw = a.span_get(mprms, 0) })
													),
													base_u
												) {
												let mut all_args = front.aosoa.ValList<u32>.empty();
												let _ = all_args.push(&a.arena, rcv_expr.raw);
												for let mut ai usize = 0; ai < arg_len; ai += 1 {
													let _ = all_args.push(
														&a.arena,
														a.span_get(args, ai)
													);
												}
												call_args = a.push_u32_span(
													all_args.data[0..all_args.len]
												);
												all_args.free_array();
											}
											msym = self.instantiate_generic_fn(
												&osym,
												call_args,
												lhs_gargs,
												expected,
												a.expr_span(e)
											);
											self.current_self_ty = prev_self;
											self.generic_subst.len = prev_len;
											break;
										}
									}
								}
							}
						}
						if msym == null {
							let fidx_c isize = if base_u.kind == middle.types.TypeKind.Struct
								|| base_u.kind == middle.types.TypeKind.Union {
								middle.types.field_index(base_u, mem_name)
							} else {
								-1
							};
							let priv_field bool = !self.in_imported_mod && fidx_c >= 0
								&& base_u.is_foreign
								&& (fidx_c cast usize) < base_u.field_is_pub.len
								&& !base_u.field_is_pub.data[fidx_c cast usize];
							let has_field = fidx_c >= 0 && !priv_field;
							if priv_field {
								let mut tb [64]u8;
								let tstr []u8 = middle.types.format(base_u, &tb[0], 64);
								let mut mb [160]u8;
								let mut mp usize = 0;
								put.buf.str(&mb[0], &mp, 160, "field `");
								put.buf.str(&mb[0], &mp, 160, mem_name);
								put.buf.str(&mb[0], &mp, 160, "` of `");
								put.buf.str(&mb[0], &mp, 160, tstr);
								put.buf.str(&mb[0], &mp, 160, "` is private");
								front.log.report(
							self.diag,
									front.log.Level.Error,
									eloc,
									mb[0..mp],
									front.log.DiagCode.PrivateMember
								);
								return self.tx.poison_t;
							}
							if !has_field {
								msym = self.lookup_impl_method_filtered(
									base_u,
									mem_name,
									true,
									!is_macro_call
								);
							}
							if msym == null {
								if has_field {
									let fty *mut middle.types.StType =
										base_u.fields.data[fidx_c cast usize];
									a.set_expr_sema_ty(lhs, fty cast *opaque);
									let fu *mut middle.types.StType = middle.types.underlying(
										fty
									);
									if fu.kind == middle.types.TypeKind.Function {
										for let mut ai usize = 0; ai < arg_len; ai += 1 {
											let mut pt ?*mut middle.types.StType = null;
											if ai < fu.fn_params.len {
												pt = fu.fn_params.data[ai];
											}
											let _ = self.check_expr(
												.{ raw = a.span_get(args, ai) },
												pt
											);
										}
										return finalize_call_const_check(self, e, fu.return_type());
									}
									for let mut ai usize = 0; ai < arg_len; ai += 1 {
										let _ = self.check_expr(
											.{ raw = a.span_get(args, ai) },
											null
										);
									}
									return self.tx.poison_t;
								} else if base_u.kind == middle.types.TypeKind.Struct
									|| base_u.kind == middle.types.TypeKind.Union
									|| base_u.kind == middle.types.TypeKind.Enum {
								let mut tb [64]u8;
								let tstr []u8 = middle.types.format(base_u, &tb[0], 64);
								let mut mb [200]u8;
								let mut mp usize = 0;
								put.buf.str(&mb[0], &mp, 200, "no field or method `");
								put.buf.str(&mb[0], &mp, 200, mem_name);
								put.buf.str(&mb[0], &mp, 200, "` found for type `");
								put.buf.str(&mb[0], &mp, 200, tstr);
								put.buf.str(&mb[0], &mp, 200, "`");
								front.log.report(
							self.diag,
									front.log.Level.Error,
									eloc,
									mb[0..mp],
									front.log.DiagCode.InvalidCall
								);
								return self.tx.poison_t;
							}
						}
						}
						if msym != null {
							let mu *mut middle.types.StType = middle.types.underlying(
								self.symbol_type(msym)
							);
							if mu.kind == middle.types.TypeKind.Function {
								let mut is_assoc = false;
								if a.expr_kind(rcv_expr) == front.aosoa.ExprKind.Ident
									&& a.expr_path(rcv_expr).len == 1 {
									let rp = a.expr_path(rcv_expr);
									if std.str.eq(a.str(.{ raw = a.span_get(rp, 0) }), "Self") {
										is_assoc = true;
									}
								}
								let rsym_v ?*opaque = a.expr_sema_sym(rcv_expr);
								if rsym_v != null {
									let rsym *middle.symbol.Symbol = rsym_v
										cast *middle.symbol.Symbol;
									if rsym.kind == middle.symbol.SymKind.Struct || rsym.kind
										== middle.symbol.SymKind.Union
										|| rsym.kind == middle.symbol.SymKind.Enum || rsym.kind
										== middle.symbol.SymKind.TypeBinding {
										is_assoc = true;
									}
								}
								if !is_assoc {
									if mu.fn_params.len == 0
										|| !SemaContext.is_receiver_param_type(
											mu.fn_params.data[0],
											base_u
										) {
										let mut tb [64]u8;
										let tstr []u8 = middle.types.format(base_u, &tb[0], 64);
										let mut mb [200]u8;
										let mut mp usize = 0;
										put.buf.str(&mb[0], &mp, 200, "`");
										put.buf.str(&mb[0], &mp, 200, mem_name);
										put.buf.str(
											&mb[0],
											&mp,
											200,
											"` is an associated function, not a method; call as `"
										);
										put.buf.str(&mb[0], &mp, 200, tstr);
										put.buf.str(&mb[0], &mp, 200, ".");
										put.buf.str(&mb[0], &mp, 200, mem_name);
										put.buf.str(&mb[0], &mp, 200, "(...)`");
										front.log.report(
											self.diag,
											front.log.Level.Error,
											eloc,
											mb[0..mp],
											front.log.DiagCode.InvalidCall
										);
										return self.tx.poison_t;
									}
									let p0u *mut middle.types.StType =
										middle.types.underlying(mu.fn_params.data[0]);
									let rcv_u *mut middle.types.StType =
										middle.types.underlying(recv_ty);
									if p0u.kind == middle.types.TypeKind.Pointer
										&& p0u.is_mutable {
										if rcv_u.kind == middle.types.TypeKind.Pointer {
											if !rcv_u.is_mutable {
												let mut mb [200]u8;
												let mut mp usize = 0;
												put.buf.str(
													&mb[0],
													&mp,
													200,
													"cannot call `*mut Self` method `"
												);
												put.buf.str(&mb[0], &mp, 200, mem_name);
												put.buf.str(
													&mb[0],
													&mp,
													200,
													"` through immutable pointer"
												);
												front.log.report.note(
													self.diag,
													front.log.Level.Error,
													eloc,
													mb[0..mp],
													front.log.DiagCode.InvalidCall,
													"method declared here",
													msym.loc
												);
												return self.tx.poison_t;
											}
										} else if !is_ty.assignable_lvalue(self, rcv_expr) {
											let rcv_k = a.expr_kind(rcv_expr);
											let is_place = rcv_k == .Ident || rcv_k == .Member
												|| rcv_k == .TupleIndex || rcv_k == .Deref
												|| rcv_k == .Index;
											let mut mb [200]u8;
											let mut mp usize = 0;
											put.buf.str(
												&mb[0],
												&mp,
												200,
												"cannot call `*mut Self` method `"
											);
											put.buf.str(&mb[0], &mp, 200, mem_name);
											if is_place {
												put.buf.str(
													&mb[0],
													&mp,
													200,
													"` on immutable or temporary place"
												);
											} else {
												put.buf.str(
													&mb[0],
													&mp,
													200,
													"` on rvalue temporary"
												);
											}
											front.log.report.note(
												self.diag,
												front.log.Level.Error,
												eloc,
												mb[0..mp],
												front.log.DiagCode.InvalidCall,
												"receiver must be a mutable lvalue",
												msym.loc
											);
											return self.tx.poison_t;
										}
									}
								}
								a.set_expr_flag(e, front.aosoa.expr_flag.is_call.METHOD, !is_assoc);
								self.check_macro_call_sigil(is_macro_call, msym, eloc);
								a.set_expr_sema_sym(lhs, msym cast *opaque);
								a.set_expr_sema_ty(lhs, self.symbol_type(msym) cast *opaque);
								let param_off usize = if is_assoc { 0 } else { 1 };
								let expected_args usize = if mu.fn_params.len >= param_off {
									mu.fn_params.len - param_off
								} else {
									0
								};
								let min_total_m usize = if msym.fn_decl.is_valid() {
									self.min_required_args(msym.fn_decl)
								} else {
									mu.fn_params.len
								};
								let min_args_m usize = if min_total_m >= param_off {
									min_total_m - param_off
								} else {
									0
								};
								if (!mu.fn_variadic
									&& (arg_len < min_args_m || arg_len > expected_args))
									|| (mu.fn_variadic && arg_len < min_args_m) {
									report.call_arity(
										self,
										e,
										msym,
										arg_len,
										if arg_len < min_args_m {
											min_args_m
										} else {
											expected_args
										},
										param_off,
										mu.fn_variadic
									);
									return finalize_call_const_check(self, e, mu.return_type());
								}
								for let mut i usize = 0; i < arg_len; i += 1 {
									let pidx = i + param_off;
									let mut param_ty ?*mut middle.types.StType = null;
									if pidx < mu.fn_params.len {
										param_ty = mu.fn_params.data[pidx];
									}
									let ae front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
									let arg_ty *mut middle.types.StType = self.check_expr(
										ae,
										param_ty
									);
									if param_ty != null {
										if !middle.types.is_ty.poison(arg_ty)
											&& !middle.types.is_ty.assignable(param_ty, arg_ty) {
											let pu *mut middle.types.StType =
												middle.types.underlying(param_ty);
											let au *mut middle.types.StType =
												middle.types.underlying(arg_ty);
											if pu.kind == middle.types.TypeKind.Pointer
												&& au.kind == middle.types.TypeKind.Pointer
												&& pu.is_mutable && !au.is_mutable {
											let mut tb [64]u8;
											let tname []u8 = middle.types.format(
												base_u,
												&tb[0],
												64
											);
											let mut ab [64]u8;
											let mut pb [64]u8;
											let astr []u8 = middle.types.format(
												arg_ty,
												&ab[0],
												64
											);
											let pstr []u8 = middle.types.format(
												param_ty,
												&pb[0],
												64
											);
											let mut mb [200]u8;
											let mut mp usize = 0;
											put.buf.str(
												&mb[0],
												&mp,
												200,
												"no matching public function for call to `"
											);
											put.buf.str(&mb[0], &mp, 200, tname);
											put.buf.str(&mb[0], &mp, 200, ".");
											put.buf.str(&mb[0], &mp, 200, mem_name);
											put.buf.str(&mb[0], &mp, 200, "` with ");
											put.buf.u64(&mb[0], &mp, 200, arg_len cast u64);
											put.buf.str(&mb[0], &mp, 200, " argument(s)");
											let mut nb [240]u8;
											let mut np usize = 0;
											put.buf.str(
												&nb[0],
												&np,
												240,
												"candidate function not viable: "
											);
											put.buf.str(
												&nb[0],
												&np,
												240,
												"cannot convert argument "
											);
											put.buf.u64(&nb[0], &np, 240, (i + 1) cast u64);
											put.buf.str(&nb[0], &np, 240, " from '");
											put.buf.str(&nb[0], &np, 240, astr);
											put.buf.str(&nb[0], &np, 240, "' to '");
											put.buf.str(&nb[0], &np, 240, pstr);
											put.buf.str(
												&nb[0],
												&np,
												240,
												"' (cannot convert immutable pointer "
											);
											put.buf.str(&nb[0], &np, 240, "to mutable pointer)");
											front.log.report.note(
												self.diag,
												front.log.Level.Error,
												eloc,
												mb[0..mp],
												front.log.DiagCode.InvalidCall,
												nb[0..np],
												msym.loc
											);
										} else {
											report.mismatch.argument(
												self,
												ae,
												i,
												pidx,
												msym,
												param_ty,
												arg_ty
											);
										}
									}
									}
								}
								if msym.fn_decl.is_valid() && arg_len < expected_args {
									self.materialize_default_args(
										e,
										msym,
										mu,
										arg_len,
										param_off
									);
								}
								if msym.fn_decl.is_valid()
									&& a.fn_flag(
										msym.fn_decl,
										front.aosoa.decl_flag.fn_decl.MACRO
									) {
									let def_args = a.expr_default_args(e);
									let mut comb front.aosoa.ValList<u32> =
										front.aosoa.ValList<u32>.empty();
									if !is_assoc {
										let _ = comb.push(&a.arena, rcv_expr.raw);
									}
									for let mut ai usize = 0; ai < arg_len; ai += 1 {
										let _ = comb.push(&a.arena, a.span_get(args, ai));
									}
									for let mut di usize = 0;
										di < (def_args.len cast usize); di += 1 {
										let _ = comb.push(&a.arena, a.span_get(def_args, di));
									}
									let comb_sp = a.push_u32_span(comb.data[0..comb.len]);
									comb.free_array();
									let prev_ms ?*mut middle.types.StType = self.current_self_ty;
									self.current_self_ty = base_u;
									self.check_macro_expansion(msym, mu, e, comb_sp);
									self.current_self_ty = prev_ms;
								}
								return finalize_call_const_check(self, e, mu.return_type());
							}
						}
					}
				}
				let callee_ty *mut middle.types.StType = if pre_callee_ty != null {
					pre_callee_ty
				} else {
					self.check_expr(lhs, null)
				};
				if middle.types.is_ty.poison(callee_ty) {
					return self.tx.poison_t;
				}
				let u *mut middle.types.StType = middle.types.underlying(callee_ty);
				if u.kind != middle.types.TypeKind.Function {
					front.log.report(
							self.diag,
						front.log.Level.Error,
						eloc,
						"call of non-function value",
						front.log.DiagCode.InvalidCall
					);
					return self.tx.poison_t;
				}
				let mut call_sym ?*middle.symbol.Symbol = null;
				if lhs.is_valid() {
					let lsym_raw ?*opaque = a.expr_sema_sym(lhs);
					if lsym_raw != null {
						call_sym = lsym_raw cast *middle.symbol.Symbol;
					}
				}
				self.check_macro_call_sigil(is_macro_call, call_sym, eloc);
				let cname_fn []u8 = if lhs.is_valid()
					&& a.expr_kind(lhs) == front.aosoa.ExprKind.Ident
					&& a.expr_path(lhs).len > 0 {
					let lp = a.expr_path(lhs);
					a.str(.{ raw = a.span_get(lp, (lp.len - 1) cast usize) })
				} else {
					""
				};
				let min_args_c usize = if call_sym != null && call_sym.fn_decl.is_valid() {
					self.min_required_args(call_sym.fn_decl)
				} else {
					u.fn_params.len
				};
				if (!u.fn_variadic && (arg_len < min_args_c || arg_len > u.fn_params.len))
					|| (u.fn_variadic && arg_len < min_args_c) {
					report.call_arity(
						self,
						e,
						call_sym,
						arg_len,
						if arg_len < min_args_c { min_args_c } else { u.fn_params.len },
						0,
						u.fn_variadic
					);
					return finalize_call_const_check(self, e, u.return_type());
				}
				for let mut i usize = 0; i < arg_len; i += 1 {
					let mut param_ty ?*mut middle.types.StType = null;
					if i < u.fn_params.len {
						param_ty = u.fn_params.data[i];
					}
					let ae front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
					let arg_ty *mut middle.types.StType = self.check_expr(
						ae,
						param_ty
					);
					if param_ty != null {
						let pu *mut middle.types.StType = middle.types.underlying(param_ty);
						if pu.kind == middle.types.TypeKind.Float {
							let fl = unwrap_float_lit(a, ae);
							let sig_bits i32 =
								if pu.width == 16 { 11 } else if pu.width == 32 { 24 } else { 53 };
							if fl.is_valid()
								&& !a.expr_flag(fl, front.aosoa.expr_flag.FLT_LOSSY_OK)
								&& !is_ty.exact_float.bits(a.expr_str_val(fl), sig_bits) {
								let mut tb [64]u8;
								let tstr []u8 = middle.types.format(param_ty, &tb[0], 64);
								let mut mb [220]u8;
								let mut mp usize = 0;
								put.buf.str(&mb[0], &mp, 220, "argument ");
								put.buf.u64(&mb[0], &mp, 220, (i + 1) cast u64);
								put.buf.str(&mb[0], &mp, 220, " of call to `");
								put.buf.str(&mb[0], &mp, 220, cname_fn);
								put.buf.str(
									&mb[0],
									&mp,
									220,
									"` has a value not exactly representable in `"
								);
								put.buf.str(&mb[0], &mp, 220, tstr);
								put.buf.str(
									&mb[0],
									&mp,
									220,
									"`; append `~` to agree to lossy rounding"
								);
								front.log.report(
							self.diag,
									front.log.Level.Error,
									a.expr_loc(ae),
									mb[0..mp],
									front.log.DiagCode.TypeMismatch
								);
							}
						}
					}
					if param_ty != null {
						if !middle.types.is_ty.poison(arg_ty)
							&& !middle.types.is_ty.assignable(param_ty, arg_ty) {
							let pu2 *mut middle.types.StType =
								middle.types.underlying(param_ty);
							let au2 *mut middle.types.StType = middle.types.underlying(arg_ty);
							if pu2.kind == middle.types.TypeKind.Pointer
								&& au2.kind == middle.types.TypeKind.Pointer && pu2.is_mutable
								&& !au2.is_mutable {
							let mut ab [64]u8;
							let mut pb [64]u8;
							let astr []u8 = middle.types.format(arg_ty, &ab[0], 64);
							let pstr []u8 = middle.types.format(param_ty, &pb[0], 64);
							let mut mb [200]u8;
							let mut mp usize = 0;
							put.buf.str(
								&mb[0],
								&mp,
								200,
								"no matching public function for call to `"
							);
							put.buf.str(&mb[0], &mp, 200, cname_fn);
							put.buf.str(&mb[0], &mp, 200, "` with ");
							put.buf.u64(&mb[0], &mp, 200, arg_len cast u64);
							put.buf.str(&mb[0], &mp, 200, " argument(s)");
							let mut nb [240]u8;
							let mut np usize = 0;
							put.buf.str(
								&nb[0],
								&np,
								240,
								"candidate function not viable: cannot convert argument "
							);
							put.buf.u64(&nb[0], &np, 240, (i + 1) cast u64);
							put.buf.str(&nb[0], &np, 240, " from '");
							put.buf.str(&nb[0], &np, 240, astr);
							put.buf.str(&nb[0], &np, 240, "' to '");
							put.buf.str(&nb[0], &np, 240, pstr);
							put.buf.str(
								&nb[0],
								&np,
								240,
								"' (cannot convert immutable pointer to mutable pointer)"
							);
							front.log.report.note(
								self.diag,
								front.log.Level.Error,
								eloc,
								mb[0..mp],
								front.log.DiagCode.InvalidCall,
								nb[0..np],
								eloc
							);
						} else {
							report.mismatch.argument(
								self,
								ae,
								i,
								i,
								call_sym,
								param_ty,
								arg_ty
							);
						}
					}
					}
				}
				if call_sym != null && call_sym.fn_decl.is_valid() && arg_len < u.fn_params.len {
					self.materialize_default_args(e, call_sym, u, arg_len, 0);
				}
				if lhs.is_valid() {
					let resolved ?*opaque = a.expr_sema_sym(lhs);
					if resolved != null {
						let sym = resolved cast *middle.symbol.Symbol;
						if sym.kind == .Fn && sym.fn_decl.is_valid()
							&& a.fn_flag(sym.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO) {
							let def_args = a.expr_default_args(e);
							if def_args.len > 0 {
								let mut comb front.aosoa.ValList<u32> =
									front.aosoa.ValList<u32>.empty();
								for let mut ai usize = 0; ai < (args.len cast usize); ai += 1 {
									let _ = comb.push(&a.arena, a.span_get(args, ai));
								}
								for let mut di usize = 0; di < (def_args.len cast usize); di += 1 {
									let _ = comb.push(&a.arena, a.span_get(def_args, di));
								}
								let comb_sp = a.push_u32_span(comb.data[0..comb.len]);
								comb.free_array();
								self.check_macro_expansion(sym, u, e, comb_sp);
							} else {
								self.check_macro_expansion(sym, u, e, args);
							}
						}
					}
				}
				if self.in_pure_fn && !self.in_const_fn && !u.is_pure {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						eloc,
						"cannot call non-$fn.pure function from $fn.pure function",
						front.log.DiagCode.InvalidAttribute
					);
				}
				return finalize_call_const_check(self, e, u.return_type());
			}
			.TupleIndex => {
				let lhs = a.expr_lhs(e);
				let base_ty *mut middle.types.StType = self.check_expr(lhs, null);
				if middle.types.is_ty.poison(base_ty) {
					return self.tx.poison_t;
				}
				let mut u *mut middle.types.StType = middle.types.underlying(base_ty);
				if u.kind == middle.types.TypeKind.Pointer {
					if u.is_nullable {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"cannot index tuple through nullable pointer; check against `null` first",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					if u.is_many {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"cannot index tuple through many-item pointer",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					if self.in_pure_fn && (u.is_volatile || !pure_local.ptr(self,lhs)) {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"cannot read external or volatile pointer in $fn.pure function",
							front.log.DiagCode.InvalidAttribute
						);
					}
					u = middle.types.underlying(u.base_type());
				}
				if u.kind != middle.types.TypeKind.Tuple {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						eloc,
						"tuple index requires a tuple type",
						front.log.DiagCode.TypeMismatch
					);
					return self.tx.poison_t;
				}
				let idx = a.expr_int_val(e) cast usize;
				if idx >= u.fields.len {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						eloc,
						"tuple index out of bounds",
						front.log.DiagCode.TypeMismatch
					);
					return self.tx.poison_t;
				}
				return u.fields.data[idx];
			}
			.Member => {
				let mut chain front.aosoa.ValList<[]u8> =
					front.aosoa.ValList<[]u8>.empty();
				let gargs = a.expr_generic_args(e);
				if extract_member_chain(a, e, &chain) && chain.len >= 2
					&& self.scopes.lookup(chain.data[0]) == null {
					let qsym ?*mut middle.symbol.Symbol = self.lookup_qualified(&chain, chain.len);
					if qsym != null {
						chain.free_array();
						a.set_expr_sema_sym(e, qsym cast *opaque);
						if gargs.len > 0
							&& (qsym.kind == middle.symbol.SymKind.Struct || qsym.kind
							== middle.symbol.SymKind.Union || qsym.kind
							== middle.symbol.SymKind.Enum) {
							let gty *mut middle.types.StType = self.instantiate_generic_type(
								qsym,
								gargs,
								eloc
							);
							a.set_expr_sema_ty(e, gty cast *opaque);
							return gty;
						}
						let rty *mut middle.types.StType = self.symbol_type(qsym);
						a.set_expr_sema_ty(e, rty cast *opaque);
						return rty;
					}
				}
				chain.free_array();
				let base_ty *mut middle.types.StType = self.check_expr(a.expr_lhs(e), null);
				if middle.types.is_ty.poison(base_ty) {
					return self.tx.poison_t;
				}
				let mut u *mut middle.types.StType = middle.types.underlying(base_ty);
				if u.kind == middle.types.TypeKind.Pointer {
					if u.is_nullable {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"cannot access member through nullable pointer; check against `null` first",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					if self.in_pure_fn
						&& (u.is_volatile
						|| (!self.in_const_fn && !pure_local.ptr(self,a.expr_lhs(e)))) {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"cannot read external or volatile pointer in $fn.pure function",
							front.log.DiagCode.InvalidAttribute
						);
					}
					u = middle.types.underlying(u.base_type());
				}
				let mem_name []u8 = a.expr_member(e);
				if u.kind == middle.types.TypeKind.TypeParam {
					let msym ?*mut middle.symbol.Symbol = self.lookup_impl_method(u, mem_name);
					if msym != null {
						a.set_expr_sema_sym(e, msym cast *opaque);
						let mty ?*mut middle.types.StType = msym.ty;
						if mty != null {
							return mty;
						}
						return self.tx.poison_t;
					}
				}
				if u.kind == middle.types.TypeKind.Slice {
					if std.str.eq(mem_name, "ptr") {
						return self.tx.many_pointer(u.base_type(), u.is_mutable, u.is_volatile);
					}
					if std.str.eq(mem_name, "len") {
						return self.tx.usize_t;
					}
				}
				if u.kind == middle.types.TypeKind.Array
					&& std.str.eq(mem_name, "len") {
					return self.tx.usize_t;
				}
				if u.kind == middle.types.TypeKind.Struct
					|| u.kind == middle.types.TypeKind.Union {
					let fidx = middle.types.field_index(u, mem_name);
					if fidx >= 0 {
						let self_ty ?*mut middle.types.StType = self.current_self_ty;
						let in_own_impl bool = self_ty != null && middle.types.eq(self_ty, u);
						if !self.in_imported_mod && !in_own_impl && u.is_foreign
							&& (fidx cast usize) < u.field_is_pub.len
							&& !u.field_is_pub.data[fidx cast usize] {
							let mut tb [64]u8;
							let tstr []u8 = middle.types.format(u, &tb[0], 64);
							let mut mb [160]u8;
							let mut mp usize = 0;
							put.buf.str(&mb[0], &mp, 160, "field `");
							put.buf.str(&mb[0], &mp, 160, mem_name);
							put.buf.str(&mb[0], &mp, 160, "` of `");
							put.buf.str(&mb[0], &mp, 160, tstr);
							put.buf.str(&mb[0], &mp, 160, "` is private");
							front.log.report(
							self.diag,
								front.log.Level.Error,
								eloc,
								mb[0..mp],
								front.log.DiagCode.PrivateMember
							);
						}
						return u.fields.data[fidx cast usize];
					}
					let resolved = self.resolve_member_method(e, u, mem_name, eloc);
					if resolved != null {
						return resolved;
					}
					let mut mb [160]u8;
					let mut mp usize = 0;
					put.buf.str(&mb[0], &mp, 160, "no field `");
					put.buf.str(&mb[0], &mp, 160, mem_name);
					put.buf.str(&mb[0], &mp, 160, "` on aggregate");
					let mut best []u8 = "";
					let mut best_d usize = 3;
					for let mut fi usize = 0; fi < u.field_names.len; fi += 1 {
						let fn_n []u8 = u.field_names.data[fi];
						let d = front.log.levenshtein(mem_name, fn_n);
						if d < best_d {
							best_d = d;
							best = fn_n;
						}
					}
					if best.len > 0 {
						let mut hb [128]u8;
						let mut hp usize = 0;
						put.buf.str(&hb[0], &hp, 128, "did you mean `");
						put.buf.str(&hb[0], &hp, 128, best);
						put.buf.str(&hb[0], &hp, 128, "`?");
						let mut fb [128]u8;
						let mut fp usize = 0;
						put.buf.str(&fb[0], &fp, 128, "replace with `");
						put.buf.str(&fb[0], &fp, 128, best);
						put.buf.str(&fb[0], &fp, 128, "`");
						front.log.report.help(
							self.diag,
							front.log.Level.Error,
							front.log.SourceSpan.from_loc(eloc),
							mb[0..mp],
							front.log.DiagCode.UnknownMember,
							hb[0..hp],
							fb[0..fp],
							best,
							front.log.SourceSpan.from_loc(eloc)
						);
					} else {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							mb[0..mp],
							front.log.DiagCode.UnknownMember
						);
					}
					return self.tx.poison_t;
				}
				if u.kind == middle.types.TypeKind.Enum {
					let midx = middle.types.field_index(u, mem_name);
					if midx < 0 {
						let resolved = self.resolve_member_method(e, u, mem_name, eloc);
						if resolved != null {
							return resolved;
						}
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"unknown enum member",
							front.log.DiagCode.UnknownMember
						);
						return self.tx.poison_t;
					}
					return base_ty;
				}
				front.log.report(
							self.diag,
					front.log.Level.Error,
					eloc,
					"member access on unsupported type",
					front.log.DiagCode.UnknownMember
				);
				return self.tx.poison_t;
			}
			.Index => {
				let lhs = a.expr_lhs(e);
				let rhs = a.expr_rhs(e);
				let idx_low = a.expr_index_low(e);
				if lhs.is_valid() && a.expr_kind(lhs) == front.aosoa.ExprKind.VariadicSplice {
					let result middle.sema.const_eval.ConstVal =
						self.evaluate_expansion(rhs, self.tx.usize_t);
					if result.kind != .Int {
						let loop = index_counter_loop(a, rhs);
						if loop.is_valid() {
							let insertion front.log.SourceSpan = front.log.SourceSpan.at(
								a.stmt_loc(loop)
							);
							front.log.report.help(
								self.diag,
								.Error,
								a.expr_span(e),
								"variadic index requires a compile-time integer",
								.InvalidCall,
								"expand the loop to make its counter available at compile time",
								"insert `const ` before `for`",
								"const ",
								insertion
							);
						} else {
							front.log.report(
								self.diag,
								.Error,
								eloc,
								"variadic index requires a compile-time integer",
								.InvalidCall
							);
						}
						return self.tx.poison_t;
					}
					let idx_u = result.int_val;
					let va_len = self.macro_varargs.len cast usize;
					let n_va usize = if va_len > self.macro_fixed_argc {
						va_len - self.macro_fixed_argc
					} else {
						0
					};
					if (idx_u cast usize) >= n_va {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"variadic index `...` out of bounds",
							front.log.DiagCode.InvalidCall
						);
						return self.tx.poison_t;
					}
					a.set_variadic_index(e, idx_u cast usize);
					let va_idx = self.macro_fixed_argc + (idx_u cast usize);
					let arg_e front.aosoa.ExprId = .{
						raw = a.span_get(self.macro_varargs, va_idx)
					};
					if arg_e.is_valid() {
						let arg_sty ?*opaque = a.expr_sema_ty(arg_e);
						if arg_sty != null {
							return (arg_sty mutcast) cast *mut middle.types.StType;
						}
					}
					return self.check_expr(arg_e, expected);
				}
				let base_ty *mut middle.types.StType = self.check_expr(lhs, null);
				let _ = self.check_expr(rhs, self.tx.usize_t);
				if idx_low.is_valid() {
					let _ = self.check_expr(idx_low, self.tx.usize_t);
					let bu *mut middle.types.StType = middle.types.underlying(base_ty);
					if bu.kind != middle.types.TypeKind.UInt && bu.kind
						!= middle.types.TypeKind.SInt {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"bit-slice requires an integer operand",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					let cv_h = self.eval_const(rhs);
					let cv_l = self.eval_const(idx_low);
					if cv_h.kind != middle.sema.const_eval.ConstKind.Int || cv_l.kind
						!= middle.sema.const_eval.ConstKind.Int {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"bit-slice bound must be a compile-time integer constant",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					let hs = cv_h.int_val cast i64;
					let ls = cv_l.int_val cast i64;
					if hs < 0 || ls < 0 {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"bit-slice bound must be nonnegative",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					if hs < ls {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"bit-slice high bound must be greater than or equal to low bound",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					if hs >= (bu.width cast i64) {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"bit-slice bound is outside the integer width",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					let w = ((hs - ls) + 1) cast i32;
					let rty *mut middle.types.StType = self.tx.uint(w);
					a.set_expr_sema_ty(e, rty cast *opaque);
					return rty;
				}
				let u *mut middle.types.StType = middle.types.underlying(base_ty);
				if self.in_pure_fn && (u.kind == middle.types.TypeKind.Pointer
					|| u.kind == middle.types.TypeKind.Slice)
					&& (u.is_volatile || !pure_local.ptr(self,lhs)) {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						eloc,
						"cannot read external or volatile memory through pointer/slice in $fn.pure function",
						front.log.DiagCode.InvalidAttribute
					);
				}
				if (u.kind == middle.types.TypeKind.Array || u.kind
					== middle.types.TypeKind.Slice)
					&& rhs.is_valid() {
					let rk = a.expr_kind(rhs);
					let r_op = a.expr_rhs(rhs);
					let is_neg_idx bool = rk == front.aosoa.ExprKind.Unary
						&& std.str.eq(a.expr_unary_op(rhs), "-") && r_op.is_valid()
						&& a.expr_kind(r_op) == front.aosoa.ExprKind.IntLit;
					if is_neg_idx {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							if u.kind == .Array {
								"array index cannot be negative"
							} else {
								"slice index cannot be negative"
							},
							front.log.DiagCode.OutOfBounds
						);
					} else if u.kind == middle.types.TypeKind.Array && rk
						== front.aosoa.ExprKind.IntLit
						&& (a.expr_int_val(rhs) cast usize) >= u.array_len {
						let mut mb [160]u8;
						let mut mp usize = 0;
						put.buf.str(&mb[0], &mp, 160, "array index ");
						put.buf.u64(&mb[0], &mp, 160, a.expr_int_val(rhs));
						put.buf.str(&mb[0], &mp, 160, " is out of bounds for array of length ");
						put.buf.u64(&mb[0], &mp, 160, u.array_len cast u64);
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							mb[0..mp],
							front.log.DiagCode.OutOfBounds
						);
					}
				}
				if u.kind == middle.types.TypeKind.Pointer {
					if u.is_nullable {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"cannot index nullable pointer; check against `null` first",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					if !u.is_many {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"cannot index single-item pointer `*T`; use `[*]T`",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
				}
				if u.kind == middle.types.TypeKind.Pointer || u.kind
					== middle.types.TypeKind.Array || u.kind == middle.types.TypeKind.Slice {
					return u.base_type();
				}
				return self.tx.poison_t;
			}
			.Slice => {
				let lhs = a.expr_lhs(e);
				let rhs = a.expr_rhs(e);
				let idx_low = a.expr_index_low(e);
				let base_ty *mut middle.types.StType = self.check_expr(lhs, null);
				if rhs.is_valid() {
					let _ = self.check_expr(rhs, self.tx.usize_t);
				}
				if idx_low.is_valid() {
					let _ = self.check_expr(idx_low, self.tx.usize_t);
				}
				let u *mut middle.types.StType = middle.types.underlying(base_ty);
				if u.kind == middle.types.TypeKind.Pointer || u.kind
					== middle.types.TypeKind.Array || u.kind == middle.types.TypeKind.Slice {
					if u.kind == middle.types.TypeKind.Pointer && u.is_nullable {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"cannot slice nullable pointer; check against `null` first",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					if u.kind == middle.types.TypeKind.Pointer && !u.is_many {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"cannot slice single-item pointer `*T`; use `[*]T`",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					if u.kind == middle.types.TypeKind.Pointer && idx_low.is_null() {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							eloc,
							"slicing a pointer requires an explicit end bound",
							front.log.DiagCode.TypeMismatch
						);
						return self.tx.poison_t;
					}
					if u.kind == middle.types.TypeKind.Array {
						let mut has_low bool = rhs.is_null();
						let mut low_v u64 = 0;
						if rhs.is_valid() {
							let cv_l = self.eval_const(rhs);
							if cv_l.kind == middle.sema.const_eval.ConstKind.Int {
								has_low = true;
								low_v = cv_l.int_val;
							}
						}
						let mut has_high bool = idx_low.is_null();
						let mut high_v = u.array_len cast u64;
						if idx_low.is_valid() {
							let cv_h = self.eval_const(idx_low);
							if cv_h.kind == middle.sema.const_eval.ConstKind.Int {
								has_high = true;
								high_v = cv_h.int_val;
							}
						}
						if (has_low && low_v > (u.array_len cast u64))
							|| (has_high && high_v > (u.array_len cast u64)) {
							front.log.report(
							self.diag,
								front.log.Level.Error,
								eloc,
								"slice end bound is out of bounds for array",
								front.log.DiagCode.TypeMismatch
							);
							return self.tx.poison_t;
						}
						if has_low && has_high && low_v > high_v {
							front.log.report(
							self.diag,
								front.log.Level.Error,
								eloc,
								"slice start bound exceeds end bound",
								front.log.DiagCode.TypeMismatch
							);
							return self.tx.poison_t;
						}
					}
					let mut sm = u.is_mutable;
					if u.kind == middle.types.TypeKind.Array {
						sm = is_ty.assignable_lvalue(self, lhs);
					}
					return self.tx.slice(u.base_type(), sm, u.is_volatile);
				}
				return self.tx.poison_t;
			}
			.StructLit => {
				let lhs = a.expr_lhs(e);
				let mut target_ty ?*mut middle.types.StType = expected;
				let mut gsym ?*mut middle.symbol.Symbol = null;
				if lhs.is_valid() {
					target_ty = self.check_expr(lhs, null);
					let lsym_ptr ?*opaque = a.expr_sema_sym(lhs);
					if lsym_ptr != null {
						gsym = (lsym_ptr mutcast) cast *mut middle.symbol.Symbol;
					}
				} else if target_ty != null {
					if middle.types.contains_inferred(target_ty)
						&& target_ty.generic_origin_name.len > 0 {
						let tsym_opt ?*opaque = target_ty.generic_origin_sym;
						if tsym_opt != null {
							gsym = (tsym_opt mutcast) cast *mut middle.symbol.Symbol;
						} else {
							gsym = self.scopes.lookup(target_ty.generic_origin_name);
						}
					}
				}
				let fnames = a.expr_field_names(e);
				let args = a.expr_args(e);
				if gsym != null {
					let mut gsym_is_generic = false;
					if gsym.kind == middle.symbol.SymKind.Struct && gsym.st.is_valid() {
						gsym_is_generic = a.struct_generic_params(gsym.st).len > 0;
					} else if gsym.kind == middle.symbol.SymKind.Union && gsym.un.is_valid() {
						gsym_is_generic = a.union_generic_params(gsym.un).len > 0;
					}
					let mut needs_ty_inf bool = target_ty == null;
					if target_ty != null {
						needs_ty_inf = target_ty.generic_args.len == 0
							|| middle.types.contains_inferred(target_ty);
					}
					if gsym_is_generic && needs_ty_inf {
						let gparams front.aosoa.SpanU32 =
							if gsym.kind == middle.symbol.SymKind.Struct {
							a.struct_generic_params(gsym.st)
						} else {
							a.union_generic_params(gsym.un)
						};
					let gp_len = gparams.len cast usize;
					let mut arg_val_tys front.aosoa.PtrList<middle.types.StType> =
						front.aosoa.PtrList<middle.types.StType>.empty();
					for let mut i usize = 0; i < (args.len cast usize); i += 1 {
						let _ = arg_val_tys.push(
							&self.aosoa.arena,
							self.check_expr(.{ raw = a.span_get(args, i) }, null)
						);
					}
					let mut resolved front.aosoa.PtrList<middle.types.StType> =
						front.aosoa.PtrList<middle.types.StType>.empty();
					let fcnt usize = (if gsym.kind == middle.symbol.SymKind.Struct {
						a.struct_field_count(gsym.st)
					} else {
						a.union_field_count(gsym.un)
					}) cast usize;
					let mut valid_exp = false;
					if expected != null {
						valid_exp = !middle.types.is_ty.poison(expected)
							&& expected.generic_args.len == gp_len;
					}
					for let mut gi usize = 0; gi < gp_len; gi += 1 {
						let gp front.aosoa.GenericParamId = .{ raw = a.span_get(gparams, gi) };
						let gname []u8 = a.gparam_name(gp);
						let mut inf ?*mut middle.types.StType = null;
						if target_ty != null {
							if gi < target_ty.generic_args.len
								&& !middle.types.contains_inferred(
									target_ty.generic_args.data[gi]
								) {
								inf = target_ty.generic_args.data[gi];
							}
						}
						if inf == null && expected != null && valid_exp {
							if !middle.types.contains_inferred(expected.generic_args.data[gi]) {
								inf = expected.generic_args.data[gi];
							}
						}
						if inf == null {
							let n_chk usize = if (fnames.len cast usize) < arg_val_tys.len {
								fnames.len cast usize
							} else {
								arg_val_tys.len
							};
							for let mut i usize = 0; i < n_chk; i += 1 {
								let fn_i []u8 = a.str(.{ raw = a.span_get(fnames, i) });
								let mut fld_tr front.aosoa.TypeRefId = .{ raw = 0 };
								for let mut fi usize = 0; fi < fcnt; fi += 1 {
									let fname []u8 = if gsym.kind == middle.symbol.SymKind.Struct {
										a.struct_field_name(gsym.st, fi)
									} else {
										a.union_field_name(gsym.un, fi)
									};
									if std.str.eq(fname, fn_i) {
										fld_tr = if gsym.kind == middle.symbol.SymKind.Struct {
											a.struct_field_type(gsym.st, fi)
										} else {
											a.union_field_type(gsym.un, fi)
										};
										break;
									}
								}
								if fld_tr.is_valid() {
									let cand ?*mut middle.types.StType = infer.param.ty(
										a,
										gname,
										fld_tr,
										arg_val_tys.data[i]
									);
									if cand != null {
										if inf == null {
											inf = cand;
										} else if cand.kind != middle.types.TypeKind.IntLit
											&& cand.kind != middle.types.TypeKind.FloatLit
											&& (inf.kind == middle.types.TypeKind.IntLit
											|| inf.kind == middle.types.TypeKind.FloatLit) {
											inf = cand;
										}
									}
								}
							}
						}
						let _ = resolved.push(
							&self.aosoa.arena,
							if inf != null { inf } else { self.tx.inferred_t }
						);
					}
					arg_val_tys.free_array();
					let mut all_ok = true;
					for let mut gi usize = 0; gi < resolved.len; gi += 1 {
						if middle.types.contains_inferred(resolved.data[gi]) {
							all_ok = false;
							break;
						}
					}
					if all_ok {
						target_ty = self.instantiate_generic_type_resolved(
							gsym,
							resolved,
							front.aosoa.EMPTY_SPAN,
							eloc
						);
					} else {
						resolved.free_array();
					}
					}
				}
				if target_ty != null {
					let u *mut middle.types.StType = middle.types.underlying(target_ty);
					if u.kind == middle.types.TypeKind.Union && !self.in_imported_mod
						&& u.is_foreign {
						for let mut i usize = 0; i < (fnames.len cast usize); i += 1 {
							let fn_i []u8 = a.str(.{ raw = a.span_get(fnames, i) });
							let fidx = middle.types.field_index(u, fn_i);
							if fidx >= 0 && (fidx cast usize) < u.field_is_pub.len
								&& !u.field_is_pub.data[fidx cast usize] {
								let mut tb [64]u8;
								let tstr []u8 = middle.types.format(u, &tb[0], 64);
								let mut mb [160]u8;
								let mut mp usize = 0;
								put.buf.str(&mb[0], &mp, 160, "union variant `");
								put.buf.str(&mb[0], &mp, 160, fn_i);
								put.buf.str(&mb[0], &mp, 160, "` of `");
								put.buf.str(&mb[0], &mp, 160, tstr);
								put.buf.str(&mb[0], &mp, 160, "` is private");
								front.log.report(
							self.diag,
									front.log.Level.Error,
									eloc,
									mb[0..mp],
									front.log.DiagCode.PrivateMember
								);
							}
						}
					}
					if (u.kind == middle.types.TypeKind.Struct || u.kind
						== middle.types.TypeKind.Union) {
						if u.kind == middle.types.TypeKind.Struct && !self.in_imported_mod
							&& u.is_foreign {
							for let mut fi usize = 0; fi < u.field_names.len; fi += 1 {
								if fi < u.field_is_pub.len && !u.field_is_pub.data[fi] {
									let mut tb [64]u8;
									let tstr []u8 = middle.types.format(u, &tb[0], 64);
									let mut mb [220]u8;
									let mut mp usize = 0;
									put.buf.str(&mb[0], &mp, 220, "cannot construct `");
									put.buf.str(&mb[0], &mp, 220, tstr);
									put.buf.str(
										&mb[0],
										&mp,
										220,
										"` with a literal outside its declaring module: field `"
									);
									put.buf.str(&mb[0], &mp, 220, u.field_names.data[fi]);
									put.buf.str(&mb[0], &mp, 220, "` is private");
									front.log.report(
							self.diag,
										front.log.Level.Error,
										eloc,
										mb[0..mp],
										front.log.DiagCode.PrivateMember
									);
								}
							}
						}
						for let mut i usize = 0; i < (fnames.len cast usize); i += 1 {
							let fn_i []u8 = a.str(.{ raw = a.span_get(fnames, i) });
							let fidx = middle.types.field_index(u, fn_i);
							if fidx < 0 {
								front.log.report(
							self.diag,
									front.log.Level.Error,
									eloc,
									"unknown field in struct literal",
									front.log.DiagCode.UnknownMember
								);
							} else {
								let fty *mut middle.types.StType = u.fields.data[fidx cast usize];
								let ae front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
								let vty *mut middle.types.StType = self.check_expr(ae, fty);
								if !middle.types.is_ty.poison(vty)
									&& !middle.types.is_ty.assignable(fty, vty) {
									report.mismatch.ty(
										self,
										a.expr_span(ae),
										"struct field initializer type mismatch",
										fty,
										vty,
										"",
										front.log.SourceLoc.empty()
									);
								}
							}
						}
						a.set_expr_sema_ty(e, target_ty cast *opaque);
						return target_ty;
					}
				}
				return if target_ty != null { target_ty } else { self.tx.poison_t };
			}
			.VariantInit => {
				let lhs = a.expr_lhs(e);
				let mut ety ?*mut middle.types.StType = expected;
				if lhs.is_valid() {
					let lht *mut middle.types.StType = self.check_expr(lhs, null);
					let lhu *mut middle.types.StType = middle.types.underlying(lht);
					if lhu.kind == middle.types.TypeKind.Enum {
						ety = lht;
					}
				}
				if ety != null {
					let eu *mut middle.types.StType = middle.types.underlying(ety);
					if eu.kind == middle.types.TypeKind.Enum {
					let vidx = middle.types.field_index(eu, a.expr_member(e));
					if vidx >= 0 && (vidx cast usize) < eu.enum_variants.len {
						let vi *middle.types.EnumVariantInfo =
							&eu.enum_variants.data[vidx cast usize];
						let fnames = a.expr_field_names(e);
						let args = a.expr_args(e);
						for let mut i usize = 0; i < (fnames.len cast usize); i += 1 {
							let fn_i []u8 = a.str(.{ raw = a.span_get(fnames, i) });
							let mut fidx isize = -1;
							for let mut k usize = 0; k < vi.field_names.len; k += 1 {
								if std.str.eq(vi.field_names.data[k], fn_i) {
									fidx = k cast isize;
									break;
								}
							}
							if fidx < 0 {
								front.log.report(
							self.diag,
									front.log.Level.Error,
									eloc,
									"unknown field in enum variant",
									front.log.DiagCode.UnknownMember
								);
							} else {
								let fty *mut middle.types.StType =
									vi.field_types.data[fidx cast usize];
								let ae front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
								let vty *mut middle.types.StType = self.check_expr(ae, fty);
								if !middle.types.is_ty.poison(vty)
									&& !middle.types.is_ty.assignable(fty, vty) {
									report.mismatch.ty(
										self,
										a.expr_span(ae),
										"variant field initializer type mismatch",
										fty,
										vty,
										"",
										front.log.SourceLoc.empty()
									);
								}
							}
						}
						a.set_expr_sema_ty(e, ety cast *opaque);
						return ety;
					}
					front.log.report(
							self.diag,
						front.log.Level.Error,
						eloc,
						"unknown enum variant",
						front.log.DiagCode.UnknownMember
					);
					return self.tx.poison_t;
				}
				}
				front.log.report(
							self.diag,
					front.log.Level.Error,
					eloc,
					"cannot infer enum type for variant initializer",
					front.log.DiagCode.TypeMismatch
				);
				return self.tx.poison_t;
			}
			.TupleLit => {
				let args = a.expr_args(e);
				if args.len == 0 {
					return self.tx.unit_t;
				}
				let mut exp_tuple ?*mut middle.types.StType = null;
				if expected != null {
					let eu *mut middle.types.StType = middle.types.underlying(expected);
					if eu.kind == middle.types.TypeKind.Tuple
						&& eu.fields.len == (args.len cast usize) {
						exp_tuple = eu;
					}
				}
				let mut elems front.aosoa.PtrList<middle.types.StType> =
					front.aosoa.PtrList<middle.types.StType>.empty();
				for let mut i usize = 0; i < (args.len cast usize); i += 1 {
					let ae front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
					let mut elem_exp ?*mut middle.types.StType = null;
					if exp_tuple != null {
						elem_exp = exp_tuple.fields.data[i];
					}
					let ety *mut middle.types.StType = self.check_expr(ae, elem_exp);
					if middle.types.underlying(ety).kind == middle.types.TypeKind.Opaque {
						front.log.report(
							self.diag,
							front.log.Level.Error,
							a.expr_loc(ae),
							"incomplete `opaque` type cannot be used as a tuple element",
							front.log.DiagCode.TypeMismatch
						);
					}
					let _ = elems.push(&self.aosoa.arena, ety);
				}
				let tt *mut middle.types.StType = self.tx.tuple_of(elems);
				elems.free_array();
				return tt;
			}
			.ArrayLit => {
				let args = a.expr_args(e);
				if args.len == 0 {
					return if expected != null {
						expected
					} else {
						self.tx.slice(self.tx.unit_t, false, false)
					};
				}
				let mut elem_expected ?*mut middle.types.StType = null;
				if expected != null {
					let u *mut middle.types.StType = middle.types.underlying(expected);
					if u.kind == middle.types.TypeKind.Array || u.kind
						== middle.types.TypeKind.Slice {
						elem_expected = u.base_type();
					}
				}
				if elem_expected != null {
					if !middle.types.is_ty.inferred(elem_expected)
						&& !middle.types.is_ty.poison(elem_expected)
						&& elem_expected.kind != middle.types.TypeKind.IntLit
						&& elem_expected.kind != middle.types.TypeKind.FloatLit {
						let first_ty *mut middle.types.StType = self.check_expr(
							.{ raw = a.span_get(args, 0) },
							elem_expected
						);
						for let mut i usize = 1; i < (args.len cast usize); i += 1 {
							let _ = self.check_expr(.{ raw = a.span_get(args, i) }, first_ty);
						}
						return self.tx.array_of(first_ty, args.len cast usize);
					}
				}
				let mut concrete_elem ?*mut middle.types.StType = null;
				let mut first_e front.aosoa.ExprId = front.aosoa.null_id.EXPR;
				let mut first_ty *mut middle.types.StType = self.tx.unit_t;
				for let mut i usize = 0; i < (args.len cast usize); i += 1 {
					let ae front.aosoa.ExprId = .{ raw = a.span_get(args, i) };
					let ety *mut middle.types.StType = self.check_expr(ae, concrete_elem);
					if i == 0 {
						first_e = ae;
						first_ty = ety;
					} else if concrete_elem == null
						&& ((first_ty.kind == .IntLit && ety.kind == .IntLit)
						|| (first_ty.kind == .FloatLit && ety.kind == .FloatLit)) {
						self.record_inferred_lit_edge(first_e, ae);
					}
					if concrete_elem == null
						&& !middle.types.is_ty.poison(ety)
						&& !middle.types.is_ty.inferred(ety)
						&& ety.kind != middle.types.TypeKind.IntLit
						&& ety.kind != middle.types.TypeKind.FloatLit {
						concrete_elem = ety;
						for let mut j usize = 0; j < i; j += 1 {
							let prev_e front.aosoa.ExprId = .{ raw = a.span_get(args, j) };
							self.bind_inferred_lit(prev_e, ety);
						}
					}
				}
				let final_elem *mut middle.types.StType = if concrete_elem != null {
					concrete_elem
				} else {
					first_ty
				};
				return self.tx.array_of(final_elem, args.len cast usize);
			}
			.VariadicSplice => return if expected != null { expected } else { self.tx.unit_t },
			.Block => {
				let blk = a.expr_block(e);
				if blk.is_valid() && a.stmt_kind(blk) == front.aosoa.StmtKind.For {
					self.check_stmt(blk);
					return self.tx.unit_t;
				}
				let prev_in_yield = self.in_yield_scope;
				let prev_yield ?*mut middle.types.StType = self.current_yield_ty;
				let prev_yield_inf ?*mut middle.types.StType = self.yield_inferred_ty;
				self.in_yield_scope = true;
				self.current_yield_ty = expected;
				self.yield_inferred_ty = null;
				let res_ty *mut middle.types.StType = self.check_stmt_value(blk, expected);
				self.in_yield_scope = prev_in_yield;
				self.current_yield_ty = prev_yield;
				self.yield_inferred_ty = prev_yield_inf;
				return res_ty;
			}
			.If => {
				let prev_in_yield = self.in_yield_scope;
				let prev_yield ?*mut middle.types.StType = self.current_yield_ty;
				let prev_yield_inf ?*mut middle.types.StType = self.yield_inferred_ty;
				self.in_yield_scope = true;
				self.current_yield_ty = expected;
				self.yield_inferred_ty = null;
				let res_ty *mut middle.types.StType =
					self.check_stmt_value(a.expr_block(e), expected);
				self.in_yield_scope = prev_in_yield;
				self.current_yield_ty = prev_yield;
				self.yield_inferred_ty = prev_yield_inf;
				return res_ty;
			}
			.Match => {
				let prev_in_yield = self.in_yield_scope;
				let prev_yield ?*mut middle.types.StType = self.current_yield_ty;
				let prev_yield_inf ?*mut middle.types.StType = self.yield_inferred_ty;
				self.in_yield_scope = true;
				self.current_yield_ty = expected;
				self.yield_inferred_ty = null;
				let res_ty *mut middle.types.StType =
					self.check_match_value(a.expr_block(e), expected);
				self.in_yield_scope = prev_in_yield;
				self.current_yield_ty = prev_yield;
				self.yield_inferred_ty = prev_yield_inf;
				return res_ty;
			}
			_ => return self.tx.unit_t
		}
	}
}
