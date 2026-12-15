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
import "std/str.sl";

const let MAX_EXPANSION_ITERATIONS usize = 1024;

struct NullNarrowing {
	sym *mut middle.symbol.Symbol,
	orig_ty *mut middle.types.StType
}

fn try_push_null_narrowing(
	self *mut SemaContext,
	id_expr front.aosoa.ExprId,
	out *mut front.aosoa.ValList<NullNarrowing>
) {
	let a *front.aosoa.AoSoAContext = self.aosoa;
	if id_expr.is_null() || a.expr_kind(id_expr) != front.aosoa.ExprKind.Ident {
		return;
	}
	let path = a.expr_path(id_expr);
	if path.len != 1 {
		return;
	}
	let name []u8 = a.str(.{ raw = a.span_get(path, 0) });
	let sym ?*mut middle.symbol.Symbol = self.scopes.lookup(name);
	if sym == null {
		return;
	}
	let ty ?*mut middle.types.StType = sym.ty;
	if ty == null {
		return;
	}
	let pu *mut middle.types.StType = middle.types.underlying(ty);
	if pu.kind != middle.types.TypeKind.Pointer || !pu.is_nullable {
		return;
	}
	let _ = out.push(&self.aosoa.arena, .{ sym = sym, orig_ty = ty });
}

/// Nullability narrowing helpers.
pub mod null_narrowings {
	/// Helper `collect`.
	pub fn collect(
		self *mut SemaContext,
		cond front.aosoa.ExprId,
		want_non_null bool,
		out *mut front.aosoa.ValList<NullNarrowing>
	) {
		if cond.is_null() {
			return;
		}
		let a *front.aosoa.AoSoAContext = self.aosoa;
		match a.expr_kind(cond) {
			.Unary => {
				if std.str.eq(a.expr_unary_op(cond), "!") {
					collect(self, a.expr_rhs(cond), !want_non_null, out);
				}
			}
			.Binary => {
				let op = a.expr_op(cond);
				let lhs = a.expr_lhs(cond);
				let rhs = a.expr_rhs(cond);
				if want_non_null && op == front.token.Op.LogicalAnd {
					collect(self, lhs, true, out);
					collect(self, rhs, true, out);
				} else if !want_non_null && op == front.token.Op.LogicalOr {
					collect(self, lhs, false, out);
					collect(self, rhs, false, out);
				} else if (want_non_null && op == front.token.Op.Ne)
					|| (!want_non_null && op == front.token.Op.Eq) {
					if rhs.is_valid() && a.expr_kind(rhs) == front.aosoa.ExprKind.NullLit {
						try_push_null_narrowing(self, lhs, out);
					} else if lhs.is_valid() && a.expr_kind(lhs) == front.aosoa.ExprKind.NullLit {
						try_push_null_narrowing(self, rhs, out);
					}
				}
			}
			_ => {}
		}
	}

	/// Helper `apply`.
	pub fn apply(
		tx *mut middle.types.TypeContext,
		list *front.aosoa.ValList<NullNarrowing>,
		start usize
	) {
		for let mut i usize = start; i < list.len; i += 1 {
			let narrowing = list.data[i];
			let pu *mut middle.types.StType = middle.types.underlying(narrowing.orig_ty);
			narrowing.sym.ty = tx.pointer_with(
				pu.base_type(),
				pu.is_mutable,
				pu.is_volatile,
				pu.is_many,
				false
			);
		}
	}

	/// Helper `restore`.
	pub fn restore(list *front.aosoa.ValList<NullNarrowing>) {
		let mut i = list.len;
		for i > 0 {
			i -= 1;
			list.data[i].sym.ty = list.data[i].orig_ty;
		}
	}
}

struct SeenPattern {
	value u64,
	loc front.log.SourceLoc
}

/// Pattern binding helpers.
pub mod pattern {
	/// Helper `record_match`.
	pub fn record_match(
		self *SemaContext,
		seen *mut front.aosoa.ValList<SeenPattern>,
		value u64,
		loc front.log.SourceLoc
	) {
		for let mut i usize = 0; i < seen.len; i += 1 {
			let earlier = seen.data[i];
			if earlier.value == value {
				front.log.report.note(
					self.diag,
					.Error,
					loc,
					"duplicate pattern in match",
					.InvalidControlFlow,
					"this value is already covered here",
					earlier.loc
				);
				return;
			}
		}
		let _ = seen.push(&self.aosoa.arena, .{ value = value, loc = loc });
	}

	/// Helper `bind_tuple`.
	pub fn bind_tuple(
		self *mut SemaContext,
		pat front.aosoa.TuplePatternId,
		ty *mut middle.types.StType,
		is_const bool,
		is_static bool,
		is_tl bool,
		loc front.log.SourceLoc
	) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let pk = front.aosoa.tuple_pattern.kind(a, pat);
		let ploc = front.aosoa.tuple_pattern.loc(a, pat);
		match pk {
			.Wildcard => {}
			.Binding => {
				let bname = front.aosoa.tuple_pattern.name(a, pat);
				let is_m = front.aosoa.tuple_pattern.is_mut(a, pat);
				let mut sym middle.symbol.Symbol = middle.symbol.Symbol.new(
					if is_const { middle.symbol.SymKind.Const } else { middle.symbol.SymKind.Var },
					bname,
					ploc
				);
				sym.ty = ty;
				sym.is_mutable = is_m;
				sym.is_static = is_static;
				let _ = is_tl;
				let existing ?*mut middle.symbol.Symbol = self.scopes.lookup_current(bname);
				if existing != null {
					front.log.report.note(
						self.diag,
						front.log.Level.Error,
						ploc,
						"duplicate variable declaration in same scope",
						front.log.DiagCode.DuplicateDeclaration,
						"previous declaration here",
						existing.loc
					);
				} else {
					let def_sym = self.scopes.define(sym);
					if def_sym != null {
						front.aosoa.tuple_pattern.sym.set(a, pat, def_sym cast ?*opaque);
					}
				}
			}
			.Tuple => {
				let children = front.aosoa.tuple_pattern.children(a, pat);
				let u *mut middle.types.StType = middle.types.underlying(ty);
				if middle.types.is_ty.poison(ty) {
					for let mut i usize = 0; i < (children.len cast usize); i += 1 {
						bind_tuple(
							self,
							.{ raw = a.span_get(children, i) },
							self.tx.poison_t,
							is_const,
							is_static,
							is_tl,
							loc
						);
					}
					return;
				}
				if u.kind != middle.types.TypeKind.Tuple {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						ploc,
						"tuple pattern requires a tuple type",
						front.log.DiagCode.TypeMismatch
					);
					return;
				}
				if u.fields.len != (children.len cast usize) {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						ploc,
						"tuple pattern arity does not match tuple type",
						front.log.DiagCode.TypeMismatch
					);
					return;
				}
				for let mut i usize = 0; i < (children.len cast usize); i += 1 {
					bind_tuple(
						self,
						.{ raw = a.span_get(children, i) },
						u.fields.data[i],
						is_const,
						is_static,
						is_tl,
						loc
					);
				}
			}
		}
	}
}

fn report_missing_enum_patterns(
	self *SemaContext,
	loc front.log.SourceLoc,
	enum_ty *middle.types.StType,
	seen *front.aosoa.ValList<SeenPattern>
) {
	let mut notes front.aosoa.ValList<front.log.RelatedNote> =
		front.aosoa.ValList<front.log.RelatedNote>.empty();
	for let mut i usize = 0; i < enum_ty.field_names.len; i += 1 {
		let mut covered = false;
		for let mut j usize = 0; j < seen.len; j += 1 {
			if seen.data[j].value == (i cast u64) {
				covered = true;
				break;
			}
		}
		if !covered {
			let _ = notes.push(&self.aosoa.arena, front.log.RelatedNote.at(
				enum_ty.field_names.data[i],
				front.log.SourceLoc.empty()
			));
		}
	}
	let mut diag front.log.Diagnostic = front.log.Diagnostic.make(
		.Error,
		.InvalidControlFlow,
		"non-exhaustive match on enum; missing variants are listed below",
		front.log.SourceSpan.from_loc(loc)
	);
	diag.related = notes.data[0..notes.len];
	diag.help = "add arms for the missing variants or add a wildcard arm";
	front.log.emit(self.diag, diag);
}

fn expansion_error(self *mut SemaContext, loc front.log.SourceLoc, message []u8) {
	front.log.report(self.diag, .Error, loc, message, .InvalidControlFlow);
}

fn set_expansion_constant(
	sym *mut middle.symbol.Symbol,
	value middle.sema.const_eval.ConstVal
) {
	sym.has_const_value = true;
	sym.const_int_val = if value.kind == .Bool {
		if value.bool_val { 1 } else { 0 }
	} else {
		value.int_val
	};
	sym.const_bool_val = value.bool_val;
	sym.const_value_is_float = value.kind == .Float;
	sym.const_flt_val = value.flt_val;
	sym.const_value_is_str = value.kind == .Str;
	sym.comptime_str_val = value.str_val;
}

impl SemaContext {
	fn evaluate_expansion(
		self *mut SemaContext,
		e front.aosoa.ExprId,
		expected ?*mut middle.types.StType
	) middle.sema.const_eval.ConstVal {
		let ty *mut middle.types.StType = self.check_expr(e, expected);
		if middle.types.is_ty.poison(ty)
			|| (expected != null && !middle.types.is_ty.assignable(expected, ty)) {
			return middle.sema.const_eval.make_const.invalid();
		}
		self.eval_const(e)
	}

	fn expr_depends_on_generic(self *SemaContext, e front.aosoa.ExprId) bool {
		if e.is_null() {
			return false;
		}
		let a *front.aosoa.AoSoAContext = self.aosoa;
		let st_ptr ?*opaque = a.expr_sema_ty(e);
		if st_ptr != null
			&& middle.types.has_abstract((st_ptr mutcast) cast *mut middle.types.StType) {
			return true;
		}
		match a.expr_kind(e) {
			.Ident => {
				let ep = a.expr_path(e);
				if ep.len == 1 {
					let ename []u8 = a.str(.{ raw = a.span_get(ep, 0) });
					let sym ?*middle.symbol.Symbol = self.scopes.lookup(ename);
					if sym != null && sym.kind == .Const && !sym.has_const_value
						&& sym.is_expansion_binding {
						return true;
					}
				}
				return false;
			}
			.Unary => return self.expr_depends_on_generic(a.expr_rhs(e)),
			.Binary => {
				return self.expr_depends_on_generic(a.expr_lhs(e))
					|| self.expr_depends_on_generic(a.expr_rhs(e));
			}
			.Call => {
				if self.expr_depends_on_generic(a.expr_lhs(e)) {
					return true;
				}
				let args = a.expr_args(e);
				for let mut i usize = 0; i < (args.len cast usize); i += 1 {
					if self.expr_depends_on_generic(.{ raw = a.span_get(args, i) }) {
						return true;
					}
				}
				return false;
			}
			.Sizeof | .Alignof | .Bitsof | .Offsetof | .LenOf | .TypeValue => return true,
			.Member => return self.expr_depends_on_generic(a.expr_lhs(e)),
			.Cast | .Mutcast => return self.expr_depends_on_generic(a.expr_lhs(e)),
			_ => return false
		}
	}

	fn choose_expansion(self *mut SemaContext, s front.aosoa.StmtId) front.aosoa.StmtId {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let cond = a.stmt_cond(s);
		let v = self.evaluate_expansion(cond, self.tx.bool_t);
		if v.kind != .Bool && self.in_generic_def && self.expr_depends_on_generic(cond) {
			self.saw_deferred_expansion = true;
			return front.aosoa.null_id.STMT;
		}
		let chosen front.aosoa.StmtId = if v.kind != .Bool {
			expansion_error(
				self, a.expr_loc(cond), "compile-time condition must be a constant bool"
			);
			front.aosoa.null_id.STMT
		} else if v.bool_val {
			a.stmt_then_block(s)
		} else {
			a.stmt_else_block(s)
		};
		a.set_expansion(s, chosen);
		chosen
	}

	fn bind_expansion_counters(
		self *mut SemaContext,
		s front.aosoa.StmtId,
		counters *mut front.aosoa.PtrList<middle.symbol.Symbol>
	) bool {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let inits = a.stmt_for_inits(s);
		for let mut i usize = 0; i < (inits.len cast usize); i += 1 {
			let init front.aosoa.StmtId = .{ raw = a.span_get(inits, i) };
			let kind = a.stmt_kind(init);
			if kind != .VarDecl && kind != .ConstDecl {
				return false;
			}
			let vars = a.stmt_vars(init);
			for let mut j usize = 0; j < (vars.len cast usize); j += 1 {
				let var front.aosoa.VarDeclId = .{ raw = a.span_get(vars, j) };
				let tr = a.var_ty(var);
				let init_expr = a.var_init(var);
				let mut expected ?*mut middle.types.StType = null;
				if tr.is_valid() {
					expected = self.resolve_type(tr);
				}
				if init_expr.is_null() {
					return false;
				}
				let value middle.sema.const_eval.ConstVal =
					self.evaluate_expansion(init_expr, expected);
				if value.kind == .Invalid {
					return false;
				}
				let mut sym middle.symbol.Symbol =
					middle.symbol.Symbol.new(.Const, a.var_name(var), a.var_loc(var));
				sym.ty = if expected != null {
					expected
				} else if value.kind == .Int {
					self.tx.isize_t
				} else if value.kind == .Bool {
					self.tx.bool_t
				} else {
					self.tx.float_ty(64)
				};
				sym.is_mutable = a.var_flag(var, front.aosoa.attr_flag.var.MUTABLE);
				set_expansion_constant(&sym, value);
				let counter ?*mut middle.symbol.Symbol = self.scopes.define(sym);
				if counter == null || !counters.push(&a.arena, counter) {
					return false;
				}
			}
		}
		true
	}

	fn step_expansion(self *mut SemaContext, e front.aosoa.ExprId) bool {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		if a.expr_kind(e) != .Assign {
			return self.evaluate_expansion(e, null).kind != .Invalid;
		}
		let target = a.expr_lhs(e);
		if target.is_null() || a.expr_kind(target) != .Ident {
			return false;
		}
		let path = a.expr_path(target);
		if path.len != 1 {
			return false;
		}
		let sym ?*mut middle.symbol.Symbol =
			self.scopes.lookup_current(a.str(.{ raw = a.span_get(path, 0) }));
		if sym == null || !sym.is_mutable {
			return false;
		}
		let value middle.sema.const_eval.ConstVal =
			self.evaluate_expansion(a.expr_rhs(e), sym.ty);
		if value.kind == .Invalid {
			return false;
		}
		set_expansion_constant(sym, value);
		true
	}

	fn check_expanded_for(self *mut SemaContext, s front.aosoa.StmtId) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let loc = a.stmt_loc(s);
		let cond = a.stmt_for_cond(s);
		let steps = a.stmt_for_steps(s);
		let body = a.stmt_loop_body(s);
		let mut counters front.aosoa.PtrList<middle.symbol.Symbol> =
			front.aosoa.PtrList<middle.symbol.Symbol>.empty();
		let mut iterations = front.aosoa.ValList<u32>.empty();
		let _ = self.scopes.enter();
		defer self.scopes.leave();
		defer counters.free_array();
		defer iterations.free_array();

		if !self.bind_expansion_counters(s, &counters) {
			expansion_error(self, loc, "unsupported compile-time loop initializer");
			return;
		}
		if cond.is_null() {
			expansion_error(self, loc, "compile-time loop requires a condition");
			return;
		}
		let previous = self.checking_loop;
		let prev_counters ?*front.aosoa.PtrList<middle.symbol.Symbol> = self.expansion_counters;
		self.checking_loop = s;
		self.expansion_counters = &counters;
		if self.expansion_depth == 0 {
			self.expansion_iterations = 0;
		}
		self.expansion_depth += 1;
		defer {
			self.checking_loop = previous;
			self.expansion_counters = prev_counters;
			self.expansion_depth -= 1;
		}
		for {
			let value middle.sema.const_eval.ConstVal =
				self.evaluate_expansion(cond, self.tx.bool_t);
			if value.kind != .Bool {
				expansion_error(
					self, a.expr_loc(cond), "compile-time loop requires a constant bool"
				);
				return;
			}
			if !value.bool_val {
				break;
			}
			if self.expansion_iterations == MAX_EXPANSION_ITERATIONS {
				expansion_error(self, loc, "compile-time loop exceeded the expansion limit");
				return;
			}
			self.expansion_iterations += 1;
			let iteration = front.aosoa.clone.stmt(a, body);
			let _ = self.scopes.enter();
			for let mut i usize = 0; i < counters.len; i += 1 {
				let mut binding = *counters.data[i];
				binding.is_mutable = false;
				binding.is_expansion_binding = true;
				let _ = self.scopes.define(binding);
			}
			self.check_stmt(iteration);
			self.scopes.leave();
			let _ = iterations.push(&a.arena, iteration.raw);
			if front.log.has_error(self.diag) {
				return;
			}
			for let mut i usize = 0; i < (steps.len cast usize); i += 1 {
				let step front.aosoa.ExprId = .{ raw = a.span_get(steps, i) };
				if !self.step_expansion(step) {
					expansion_error(self, a.expr_loc(step), "unsupported compile-time loop step");
					return;
				}
			}
		}
		let expanded = a.alloc_stmt(.Block, loc);
		a.set_stmt_body(expanded, a.push_u32_span(iterations.data[0..iterations.len]));
		a.set_expansion(s, expanded);
	}

	fn find_expansion_counter(
		self *mut SemaContext,
		name []u8
	) ?*mut middle.symbol.Symbol {
		let counters ?*front.aosoa.PtrList<middle.symbol.Symbol> = self.expansion_counters;
		if counters == null {
			return null;
		}
		for let mut i usize = 0; i < counters.len; i += 1 {
			let c *mut middle.symbol.Symbol = counters.data[i];
			if std.str.eq(c.simple, name) {
				return c;
			}
		}
		null
	}

	fn eval_expanded_assign(self *mut SemaContext, e front.aosoa.ExprId) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let target = a.expr_lhs(e);
		if target.is_null() || a.expr_kind(target) != .Ident {
			expansion_error(self, a.expr_loc(e), "unsupported compile-time assignment target");
			return;
		}
		let path = a.expr_path(target);
		if path.len != 1 {
			expansion_error(self, a.expr_loc(e), "unsupported compile-time assignment target");
			return;
		}
		let name []u8 = a.str(.{ raw = a.span_get(path, 0) });
		let sym ?*mut middle.symbol.Symbol = self.scopes.lookup(name);
		let counter ?*mut middle.symbol.Symbol = self.find_expansion_counter(name);
		let can_mutate bool = if sym != null && sym.is_mutable {
			true
		} else {
			counter != null && counter.is_mutable
		};
		if sym == null || !can_mutate {
			expansion_error(
				self,
				a.expr_loc(e),
				"target of compile-time assignment is not mutable"
			);
			return;
		}
		let value middle.sema.const_eval.ConstVal =
			self.evaluate_expansion(a.expr_rhs(e), sym.ty);
		if value.kind == .Invalid {
			expansion_error(
				self,
				a.expr_loc(e),
				"compile-time assignment requires a constant value"
			);
			return;
		}
		let mut next_sym = *sym;
		set_expansion_constant(&next_sym, value);
		let _ = self.scopes.rebind(next_sym);
		if counter != null && counter != sym {
			set_expansion_constant(counter, value);
		}
	}

	fn eval_expanded_block(self *mut SemaContext, s front.aosoa.StmtId) {
		if s.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let kind = a.stmt_kind(s);
		if kind == .If && a.stmt_flag(s, front.aosoa.stmt_flag.EXPAND) {
			self.eval_expanded_block(self.choose_expansion(s));
			return;
		}
		if kind == .Block {
			let _ = self.scopes.enter();
			defer self.scopes.leave();
			let body = a.stmt_body(s);
			for let mut i usize = 0; i < (body.len cast usize); i += 1 {
				self.eval_expanded_block(.{ raw = a.span_get(body, i) });
			}
			let tail = a.stmt_tail_expr(s);
			if tail.is_valid() {
				if a.expr_kind(tail) == .Assign {
					self.eval_expanded_assign(tail);
				} else {
					let _ = self.check_expr(tail, null);
				}
			}
			return;
		}
		if kind == .ExprStmt {
			let e = a.stmt_expr(s);
			if e.is_valid() {
				if a.expr_kind(e) == .Assign {
					self.eval_expanded_assign(e);
				} else {
					let _ = self.check_expr(e, null);
				}
			}
			return;
		}
		if kind == .VarDecl || kind == .ConstDecl {
			let vars = a.stmt_vars(s);
			for let mut j usize = 0; j < (vars.len cast usize); j += 1 {
				let var front.aosoa.VarDeclId = .{ raw = a.span_get(vars, j) };
				let tr = a.var_ty(var);
				let init_expr = a.var_init(var);
				let mut expected ?*mut middle.types.StType = null;
				if tr.is_valid() {
					expected = self.resolve_type(tr);
				}
				if init_expr.is_null() {
					expansion_error(
						self,
						a.var_loc(var),
						"compile-time variable requires an initializer"
					);
					return;
				}
				let value middle.sema.const_eval.ConstVal =
					self.evaluate_expansion(init_expr, expected);
				if value.kind == .Invalid {
					expansion_error(
						self,
						a.var_loc(var),
						"compile-time variable requires a constant initializer"
					);
					return;
				}
				let mut sym middle.symbol.Symbol =
					middle.symbol.Symbol.new(.Const, a.var_name(var), a.var_loc(var));
				sym.ty = if expected != null {
					expected
				} else if value.kind == .Int {
					self.tx.isize_t
				} else if value.kind == .Bool {
					self.tx.bool_t
				} else if value.kind == .Str {
					self.tx.slice(self.tx.uint(8), false, false)
				} else {
					self.tx.float_ty(64)
				};
				sym.is_mutable = a.var_flag(var, front.aosoa.attr_flag.var.MUTABLE);
				sym.is_expansion_binding = true;
				set_expansion_constant(&sym, value);
				let _ = self.scopes.define(sym);
			}
			return;
		}
		expansion_error(self, a.stmt_loc(s), "unsupported statement inside compile-time block");
	}
}

impl SemaContext {
	fn report_discard_error(
		self *mut SemaContext,
		loc front.log.SourceLoc,
		callee_name []u8,
		msg []u8
	) {
		let mut mb [256]u8;
		let mut mp usize = 0;
		put.buf.str(&mb[0], &mp, 256, "do not discard return value");
		if callee_name.len > 0 {
			put.buf.str(&mb[0], &mp, 256, " of `");
			put.buf.str(&mb[0], &mp, 256, callee_name);
			put.buf.str(&mb[0], &mp, 256, "`");
		}
		if msg.len > 0 {
			put.buf.str(&mb[0], &mp, 256, ": ");
			put.buf.str(&mb[0], &mp, 256, msg);
		}
		front.log.report(
			self.diag,
			front.log.Level.Error,
			loc,
			mb[0..mp],
			front.log.DiagCode.DiscardedReturnValue
		);
	}

	fn check_discarded_expr(self *mut SemaContext, e front.aosoa.ExprId) {
		if e.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		if a.expr_kind(e) == front.aosoa.ExprKind.Block {
			let blk = a.expr_block(e);
			if blk.is_valid() && a.stmt_kind(blk) == front.aosoa.StmtKind.Block {
				self.check_discarded_expr(a.stmt_tail_expr(blk));
			}
			return;
		}
		if a.expr_kind(e) != front.aosoa.ExprKind.Call {
			return;
		}
		let rt_ptr ?*opaque = a.expr_sema_ty(e);
		if rt_ptr == null {
			return;
		}
		let ret_ty *mut middle.types.StType = (rt_ptr mutcast) cast *mut middle.types.StType;
		let ru *mut middle.types.StType = middle.types.underlying(ret_ty);
		if middle.types.is_ty.unit(ret_ty)
			|| ret_ty.kind == middle.types.TypeKind.Never
			|| ret_ty.kind == middle.types.TypeKind.Poison
			|| middle.types.is_ty.unit(ru)
			|| ru.kind == middle.types.TypeKind.Never
			|| ru.kind == middle.types.TypeKind.Poison {
			return;
		}
		let lhs = a.expr_lhs(e);
		let mut callee_name []u8 = "";
		if lhs.is_valid() {
			let sym_ptr ?*opaque = a.expr_sema_sym(lhs);
			if sym_ptr != null {
				let sym = sym_ptr cast *middle.symbol.Symbol;
				callee_name = sym.simple;
				if sym.fn_decl.is_valid() {
					let fn_disc attr.DiscardAttrInfo = attr.discard(
						null,
						a,
						a.fn_attrs(sym.fn_decl),
						false
					);
					if fn_disc.kind == attr.DiscardAttrKind.Allow {
						return;
					}
					if fn_disc.kind == attr.DiscardAttrKind.Require {
						self.report_discard_error(a.expr_loc(e), callee_name, fn_disc.msg);
						return;
					}
				}
			}
			let lty_ptr ?*opaque = a.expr_sema_ty(lhs);
			if lty_ptr != null {
				let lty *mut middle.types.StType = (lty_ptr mutcast) cast *mut middle.types.StType;
				let lu *mut middle.types.StType = middle.types.underlying(lty);
				if lu.kind == middle.types.TypeKind.Function {
					if lu.allows_discard {
						return;
					}
					if lu.no_discard {
						self.report_discard_error(a.expr_loc(e), callee_name, lu.no_discard_msg);
						return;
					}
				}
			}
		}
		if ret_ty.no_discard {
			self.report_discard_error(a.expr_loc(e), callee_name, ret_ty.no_discard_msg);
		} else {
			self.report_discard_error(a.expr_loc(e), callee_name, ru.no_discard_msg);
		}
	}

	/// Executes `check_stmt`.
	pub fn check_stmt(self *mut SemaContext, s front.aosoa.StmtId) {
		if s.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let sk = a.stmt_kind(s);
		let sloc = a.stmt_loc(s);
		match sk {
			.Block => {
				if a.stmt_flag(s, front.aosoa.stmt_flag.EXPAND) {
					self.eval_expanded_block(s);
					let empty = a.alloc_stmt(.Block, sloc);
					a.set_expansion(s, empty);
					return;
				}
				let _ = self.scopes.enter();
				let mut exit_narrows front.aosoa.ValList<NullNarrowing> =
					front.aosoa.ValList<NullNarrowing>.empty();
				let body = a.stmt_body(s);
				for let mut i usize = 0; i < (body.len cast usize); i += 1 {
					let st front.aosoa.StmtId = .{ raw = a.span_get(body, i) };
					self.check_stmt(st);
					if st.is_valid() && a.stmt_kind(st) == front.aosoa.StmtKind.If
						&& !a.stmt_flag(st, front.aosoa.stmt_flag.EXPAND)
						&& a.stmt_else_block(st).is_null()
						&& middle.sema.control_flow.stmt.exits_block(
							a,
							a.stmt_then_block(st)
						) {
						let prev_len = exit_narrows.len;
						null_narrowings.collect(
							self,
							a.stmt_cond(st),
							false,
							&exit_narrows
						);
						null_narrowings.apply(&self.tx, &exit_narrows, prev_len);
					}
				}
				let tail = a.stmt_tail_expr(s);
				if tail.is_valid() {
					let tail_ty *mut middle.types.StType = self.check_expr(tail, null);
					if s.raw != self.suppress_tail_discard_stmt {
						let tail_u *mut middle.types.StType = middle.types.underlying(tail_ty);
						if a.expr_kind(tail) != front.aosoa.ExprKind.Assign
							&& !middle.types.is_ty.poison(tail_ty)
							&& !middle.types.is_ty.unit(tail_u)
							&& tail_u.kind != middle.types.TypeKind.Never {
							let mut tb [64]u8;
							let tstr []u8 = middle.types.format(tail_ty, &tb[0], 64);
							let mut mb [200]u8;
							let mut mp usize = 0;
							put.buf.str(
								&mb[0],
								&mp,
								200,
								"unused non-unit expression of type `"
							);
							put.buf.str(&mb[0], &mp, 200, tstr);
							put.buf.str(
								&mb[0],
								&mp,
								200,
								"` in statement block; add `return` or `;`"
							);
							front.log.report(
								self.diag,
								front.log.Level.Error,
								a.expr_loc(tail),
								mb[0..mp],
								front.log.DiagCode.TypeMismatch
							);
						} else {
							self.check_discarded_expr(tail);
						}
					}
				}
				null_narrowings.restore(&exit_narrows);
				self.scopes.leave();
			}
			.ExprStmt => {
				let ex = a.stmt_expr(s);
				let _ = self.check_expr(ex, null);
				self.check_discarded_expr(ex);
			}
			.VarDecl | .ConstDecl => {
				let vars = a.stmt_vars(s);
				for let mut i usize = 0; i < (vars.len cast usize); i += 1 {
					let vid front.aosoa.VarDeclId = .{ raw = a.span_get(vars, i) };
					if i == 0 {
						validate.attrs(
							self.diag,
							a,
							a.var_attrs(vid),
							validate.AttrTarget.LocalVar
						);
					}
					let vname []u8 = a.var_name(vid);
					let vloc = a.var_loc(vid);
					let vty_tr = a.var_ty(vid);
					let vinit = a.var_init(vid);
					let inf_ptr ?*opaque = a.var_inferred_ty(vid);
					let is_c = a.var_flag(vid, front.aosoa.attr_flag.var.CONST);
					let is_m = a.var_flag(vid, front.aosoa.attr_flag.var.MUTABLE);
					let is_st = a.var_flag(vid, front.aosoa.attr_flag.var.STATIC);
					let is_tl = a.var_flag(vid, front.aosoa.attr_flag.var.THREAD_LOCAL);
					if self.in_pure_fn && (is_st || is_tl) {
						front.log.report(
							self.diag,
							.Error,
							vloc,
							"static variables are not allowed in $fn.pure functions",
							.InvalidAttribute
						);
					}
					let pat = a.var_pattern(vid);
					if pat.is_valid() {
						if is_c || is_st || is_tl {
							front.log.report(
								self.diag,
								.Error,
								vloc,
								"const, static, or thread_local tuple destructuring is unsupported",
								.InvalidConstant
							);
						}
						let mut ann_ty ?*mut middle.types.StType = null;
						if vty_tr.is_valid() {
							ann_ty = self.resolve_type(vty_tr);
						}
						let mut init_ty *mut middle.types.StType = self.tx.poison_t;
						if vinit.is_valid() {
							init_ty = self.check_expr(vinit, ann_ty);
							if ann_ty != null && !middle.types.is_ty.poison(init_ty)
								&& !middle.types.is_ty.assignable(ann_ty, init_ty) {
								report.mismatch.ty(
									self,
									a.expr_span(vinit),
									"tuple destructuring type mismatch",
									ann_ty,
									init_ty,
									"type annotation here",
									a.typeref_loc(vty_tr)
								);
							}
						}
						let bind_ty = if ann_ty != null { ann_ty } else { init_ty };
						a.set_var_inferred_ty(vid, bind_ty cast *opaque);
						pattern.bind_tuple(self, pat, bind_ty, is_c, is_st, is_tl, vloc);
						continue;
					}

					let mut vty *mut middle.types.StType = self.tx.unit_t;
					let mut has_vty = false;
					if vty_tr.is_valid() {
						vty = self.resolve_type(vty_tr);
						has_vty = true;
						if middle.types.underlying(vty).kind == middle.types.TypeKind.Opaque {
							front.log.report(
								self.diag,
								front.log.Level.Error,
								vloc,
								"cannot declare variable of incomplete `opaque` type",
								front.log.DiagCode.TypeMismatch
							);
							vty = self.tx.poison_t;
						}
						if middle.types.contains_inferred(vty) && vinit.is_null() {
							front.log.report(
						self.diag,
								front.log.Level.Error,
								vloc,
								"cannot infer type for `_`; add an initializer",
								front.log.DiagCode.TypeMismatch
							);
							vty = self.tx.poison_t;
						}
					} else if inf_ptr != null {
						vty = (inf_ptr mutcast) cast *mut middle.types.StType;
						has_vty = true;
					} else if vinit.is_null() {
						front.log.report(
						self.diag,
							front.log.Level.Error,
							vloc,
							"local variable without type annotation requires an initializer",
							front.log.DiagCode.TypeMismatch
						);
						vty = self.tx.poison_t;
						has_vty = true;
					}
					let mut has_inferred_arr_len = false;
					if vty_tr.is_valid()
						&& a.typeref_kind(vty_tr) == front.aosoa.TypeRefKind.Array
						&& a.typeref_flag(vty_tr, front.aosoa.typeref_flag.ARRAY_LEN_INFERRED)
						&& vinit.is_valid() {
						let elem *mut middle.types.StType =
							self.resolve_type(a.typeref_base(vty_tr));
						let ik = a.expr_kind(vinit);
						if ik == front.aosoa.ExprKind.ArrayLit {
							vty = self.tx.array_of(elem, a.expr_args(vinit).len cast usize);
							has_vty = true;
						} else if ik == front.aosoa.ExprKind.StringLit {
							let slen usize = a.expr_str_val(vinit).len
								+ (if a.expr_flag(
									vinit,
									front.aosoa.expr_flag.is_kind.CSTRING
								) {
									1
								} else {
									0
								});
							vty = self.tx.array_of(elem, slen);
							has_vty = true;
						} else if ik == front.aosoa.ExprKind.SrcEmbed
							|| ik == front.aosoa.ExprKind.Stringify {
							let _ = self.check_expr(vinit, null);
							vty = self.tx.array_of(elem, a.expr_str_val(vinit).len);
							has_vty = true;
						} else {
							has_inferred_arr_len = true;
							has_vty = false;
						}
					}
					if vinit.is_valid() {
						if has_vty {
							let vu *mut middle.types.StType = middle.types.underlying(vty);
							if vu.kind == middle.types.TypeKind.Float {
							let fl = unwrap_float_lit(a, vinit);
							if fl.is_valid()
								&& !a.expr_flag(fl, front.aosoa.expr_flag.FLT_LOSSY_OK)
								&& !is_ty.exact_float.lit(a.expr_str_val(fl)) {
								let mut tb [64]u8;
								let tstr []u8 = middle.types.format(vty, &tb[0], 64);
								let mut mb [200]u8;
								let mut mp usize = 0;
								put.buf.str(&mb[0], &mp, 200, "cannot initialize `");
								put.buf.str(&mb[0], &mp, 200, vname);
								put.buf.str(&mb[0], &mp, 200, "`: value not representable in `");
								put.buf.str(&mb[0], &mp, 200, tstr);
								put.buf.str(&mb[0], &mp, 200, "`");
								front.log.report(
						self.diag,
									front.log.Level.Error,
									a.expr_loc(vinit),
									mb[0..mp],
									front.log.DiagCode.TypeMismatch
								);
							}
						}
						}
						let mut expected_init ?*mut middle.types.StType = null;
						if has_vty {
							expected_init = vty;
						}
						let ity *mut middle.types.StType = self.check_expr(vinit, expected_init);
						if has_inferred_arr_len {
							let elem *mut middle.types.StType =
								self.resolve_type(a.typeref_base(vty_tr));
							let iu *mut middle.types.StType = middle.types.underlying(ity);
							if iu.kind == middle.types.TypeKind.Array {
								vty = self.tx.array_of(elem, iu.array_len);
							} else {
								vty = self.resolve_type(vty_tr);
							}
							has_vty = true;
						}
						self.reject_const_fn_value(vinit);
						if vty_tr.is_null() {
							vty = ity;
							has_vty = true;
						} else if middle.types.contains_inferred(vty) {
							vty = self.unify_inferred(vty, ity);
							if middle.types.contains_inferred(vty) {
								front.log.report(
						self.diag,
									front.log.Level.Error,
									vloc,
									"cannot infer type for `_`; add an explicit type",
									front.log.DiagCode.TypeMismatch
								);
								vty = self.tx.poison_t;
							} else {
								a.set_var_inferred_ty(vid, vty cast *opaque);
								if middle.types.contains_inferred(ity) {
									a.set_expr_sema_ty(vinit, vty cast *opaque);
								}
							}
						}
						if vty_tr.is_valid()
							&& a.typeref_flag(vty_tr, front.aosoa.typeref_flag.ARRAY_LEN_INFERRED) {
							a.set_expr_sema_ty(vinit, vty cast *opaque);
						}
						if !middle.types.is_ty.poison(vty)
							&& !middle.types.is_ty.poison(ity)
							&& !middle.types.is_ty.assignable(vty, ity) {
							report.mismatch.ty(
								self,
								a.expr_span(vinit),
								"initializer type does not match declared type",
								vty,
								ity,
								"variable type declared here",
								if vty_tr.is_valid() { a.typeref_loc(vty_tr) } else { vloc }
							);
						}
					}
					if vty_tr.is_valid() && !middle.types.is_ty.poison(vty)
						&& a.var_inferred_ty(vid) == null {
						a.set_var_inferred_ty(vid, vty cast *opaque);
					}
					let mut sym middle.symbol.Symbol = middle.symbol.Symbol.new(
						if is_c { middle.symbol.SymKind.Const } else { middle.symbol.SymKind.Var },
						vname,
						vloc
					);
					sym.ty = vty;
					sym.is_mutable = is_m;
					sym.is_static = is_st || is_tl;
					sym.local_var = vid;
					if !is_m && !sym.is_static && vinit.is_valid() && pure_local.ptr(self, vinit) {
						sym.is_local_ptr = true;
					}
					if !is_c && (is_st || is_tl) && vinit.is_valid()
						&& !middle.types.is_ty.poison(vty)
						&& !(self.in_generic_def && self.expr_depends_on_generic(vinit)) {
						let ek = a.expr_kind(vinit);
						let is_str_lit = ek == .StringLit || ek == .SrcEmbed || ek == .Stringify;
						if !is_str_lit && self.eval_const(vinit, vty).kind == .Invalid {
							let ct_v = ct.eval.expr(self, vinit, null, vty, 0);
							if ct_v.kind == .Invalid {
								front.log.report(
									self.diag,
									.Error,
									a.expr_loc(vinit),
									"static initializer is not a compile-time constant",
									.InvalidConstant
								);
							}
						}
					}
					if is_c && vinit.is_valid() {
						let cv = self.eval_const(vinit, vty);
						if cv.kind != middle.sema.const_eval.ConstKind.Invalid {
							sym.has_const_value = true;
							sym.const_value_is_float = cv.kind
								== middle.sema.const_eval.ConstKind.Float;
							sym.const_value_is_str = cv.kind
								== middle.sema.const_eval.ConstKind.Str;
							sym.const_int_val = cv.int_val;
							sym.const_flt_val = cv.flt_val;
							sym.const_bool_val = cv.bool_val;
							sym.comptime_str_val = cv.str_val;
						} else if !middle.types.is_ty.poison(vty)
							&& !(self.in_generic_def && self.expr_depends_on_generic(vinit)) {
							let ct_v = ct.eval.expr(self, vinit, null, vty, 0);
							if ct_v.kind == CtKind.Invalid {
								front.log.report(
									self.diag,
									front.log.Level.Error,
									a.expr_loc(vinit),
									"const initializer is not a compile-time constant",
									front.log.DiagCode.InvalidConstant
								);
							}
						}
					}
					if !std.str.eq(vname, "_") {
						let def_sym ?*mut middle.symbol.Symbol = self.scopes.define(sym);
						if def_sym == null {
							report.duplicate(self, &sym, "duplicate local declaration");
						} else if vty.kind == middle.types.TypeKind.IntLit
							|| vty.kind == middle.types.TypeKind.FloatLit {
							def_sym.inferred_var = vid;
							let _ = self.inferred_lit_syms.push(&self.aosoa.arena, def_sym);
							if vinit.is_valid() {
								self.record_inferred_lit_expr(def_sym, vinit);
							}
						}
					}
				}
			}
			.If => {
				if a.stmt_flag(s, front.aosoa.stmt_flag.EXPAND) {
					self.check_stmt(self.choose_expansion(s));
					return;
				}
				let cond = a.stmt_cond(s);
				let cty *mut middle.types.StType = self.check_expr(cond, self.tx.bool_t);
				if !middle.types.is_ty.poison(cty) && middle.types.underlying(cty).kind
					!= middle.types.TypeKind.Bool {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						sloc,
						"if condition must be bool",
						front.log.DiagCode.TypeMismatch
					);
				}
				let mut then_narrows front.aosoa.ValList<NullNarrowing> =
					front.aosoa.ValList<NullNarrowing>.empty();
				null_narrowings.collect(self, cond, true, &then_narrows);
				null_narrowings.apply(&self.tx, &then_narrows, 0);
				self.check_stmt(a.stmt_then_block(s));
				null_narrowings.restore(&then_narrows);
				let eb = a.stmt_else_block(s);
				if eb.is_valid() {
					let mut else_narrows front.aosoa.ValList<NullNarrowing> =
						front.aosoa.ValList<NullNarrowing>.empty();
					null_narrowings.collect(self, cond, false, &else_narrows);
					null_narrowings.apply(&self.tx, &else_narrows, 0);
					self.check_stmt(eb);
					null_narrowings.restore(&else_narrows);
				}
			}
			.For => {
				if a.stmt_flag(s, front.aosoa.stmt_flag.EXPAND) {
					self.check_expanded_for(s);
					return;
				}
				let _ = self.scopes.enter();
				let fis = a.stmt_for_inits(s);
				for let mut i usize = 0; i < (fis.len cast usize); i += 1 {
					let init front.aosoa.StmtId = .{ raw = a.span_get(fis, i) };
					self.check_stmt(init);
					let kind = a.stmt_kind(init);
					if kind == .VarDecl {
						let vars = a.stmt_vars(init);
						for let mut j usize = 0; j < (vars.len cast usize); j += 1 {
							let v front.aosoa.VarDeclId = .{ raw = a.span_get(vars, j) };
							let sym ?*mut middle.symbol.Symbol =
								self.scopes.lookup_current(a.var_name(v));
							if sym != null {
								sym.runtime_loop = s;
							}
						}
					}
				}
				let fc = a.stmt_for_cond(s);
				let mut for_narrows front.aosoa.ValList<NullNarrowing> =
					front.aosoa.ValList<NullNarrowing>.empty();
				if fc.is_valid() {
					let cty *mut middle.types.StType = self.check_expr(fc, self.tx.bool_t);
					if !middle.types.is_ty.poison(cty) && middle.types.underlying(cty).kind
						!= middle.types.TypeKind.Bool {
						front.log.report(
						self.diag,
							front.log.Level.Error,
							sloc,
							"for condition must be bool",
							front.log.DiagCode.TypeMismatch
						);
					}
					null_narrowings.collect(self, fc, true, &for_narrows);
					null_narrowings.apply(&self.tx, &for_narrows, 0);
				}
				let fss = a.stmt_for_steps(s);
				for let mut i usize = 0; i < (fss.len cast usize); i += 1 {
					let fs front.aosoa.ExprId = .{ raw = a.span_get(fss, i) };
					if fs.is_valid() {
						let _ = self.check_expr(fs, null);
						self.check_discarded_expr(fs);
					}
				}
				let lbody = a.stmt_loop_body(s);
				let previous = self.checking_loop;
				self.checking_loop = s;
				self.check_stmt(lbody);
				self.checking_loop = previous;
				null_narrowings.restore(&for_narrows);
				self.scopes.leave();
			}
			.Break | .Continue => {
				let target = self.checking_loop;
				if target.is_null() {
					expansion_error(self, sloc, "loop transfer outside of a loop");
				} else if a.stmt_flag(target, front.aosoa.stmt_flag.EXPAND) {
					expansion_error(self, sloc, "loop transfer targets a compile-time loop");
				}
			}
			.Match => {
				let prev_mv = self.in_match_value;
				let prev_me ?*mut middle.types.StType = self.match_expected;
				let prev_mr ?*mut middle.types.StType = self.match_result;
				self.in_match_value = false;
				self.match_expected = null;
				self.match_result = null;
				let scr_ty *mut middle.types.StType = self.check_expr(a.stmt_scrutinee(s), null);
				let scr_u *mut middle.types.StType = middle.types.underlying(scr_ty);
				let scr_is_ptr = scr_u.kind == middle.types.TypeKind.Pointer;
				let scr_is_mut = scr_is_ptr && scr_u.is_mutable;
				let enum_u *mut middle.types.StType = if scr_is_ptr {
					middle.types.underlying(scr_u.base_type())
				} else {
					scr_u
				};
				let mut seen_vals front.aosoa.ValList<SeenPattern> =
					front.aosoa.ValList<SeenPattern>.empty();
				let mut wildcard_loc = front.log.SourceLoc.empty();
				let arms = a.stmt_arms(s);
				let mut match_res ?*mut middle.types.StType = null;
				for let mut i usize = 0; i < (arms.len cast usize); i += 1 {
					let arm front.aosoa.MatchArmId = .{ raw = a.span_get(arms, i) };
					if wildcard_loc.line > 0 {
						front.log.report.note(
							self.diag,
							.Error,
							a.match_arm_loc(arm),
							"unreachable match arm",
							.InvalidControlFlow,
							"this wildcard already covers all remaining values",
							wildcard_loc
						);
					}
					let _ = self.scopes.enter();
					let pats = a.match_arm_patterns(arm);
					for let mut j usize = 0; j < (pats.len cast usize); j += 1 {
						let pat front.aosoa.MatchPatternId = .{ raw = a.span_get(pats, j) };
						let pk = a.match_pat_kind(pat);
						let pe = a.match_pat_expr(pat);
						let ploc = a.match_pat_loc(pat);
						let pbinds = a.match_pat_bindings(pat);
						if pats.len > 1 && pbinds.len > 0 {
							front.log.report(
						self.diag,
								front.log.Level.Error,
								ploc,
								"bindings are not allowed in OR-patterns",
								front.log.DiagCode.InvalidControlFlow
							);
						}
						if pk == front.aosoa.MatchPatternKind.Wildcard {
							if wildcard_loc.line == 0 {
								wildcard_loc = ploc;
							}
						} else if pk == front.aosoa.MatchPatternKind.Value && pe.is_valid() {
							let _ = self.check_expr(pe, scr_ty);
							let pek = a.expr_kind(pe);
							if enum_u.kind == middle.types.TypeKind.Enum
								&& (pek == front.aosoa.ExprKind.EnumMember
								|| pek == front.aosoa.ExprKind.Member) {
								let vidx isize = middle.types.field_index(
									enum_u,
									a.expr_member(pe)
								);
								if vidx >= 0 {
									let key = vidx cast u64;
									pattern.record_match(self, &seen_vals, key, ploc);
								}
							} else {
								let cv = self.eval_const(pe);
								if cv.kind == middle.sema.const_eval.ConstKind.Int {
									pattern.record_match(self, &seen_vals, cv.int_val, ploc);
								}
							}
						} else if pk == front.aosoa.MatchPatternKind.Variant {
							let mut vinfo_ptr ?*middle.types.EnumVariantInfo = null;
							let pat_is_struct = a.match_pat_is_struct(pat);
							if enum_u.kind != middle.types.TypeKind.Enum {
								if !middle.types.is_ty.poison(enum_u) {
									front.log.report(
										self.diag,
										front.log.Level.Error,
										ploc,
										"variant pattern requires an enum scrutinee",
										front.log.DiagCode.TypeMismatch
									);
								}
							} else if pe.is_valid() {
								let vname []u8 = a.expr_member(pe);
								let vidx = middle.types.field_index(enum_u, vname);
								if vidx >= 0 && (vidx cast usize) < enum_u.enum_variants.len {
									let vi *middle.types.EnumVariantInfo =
										&enum_u.enum_variants.data[vidx cast usize];
									vinfo_ptr = vi;
									let key = vidx cast u64;
									pattern.record_match(self, &seen_vals, key, ploc);
									match vi.payload_kind {
										.Unit => {
											front.log.report(
												self.diag,
												front.log.Level.Error,
												ploc,
												"unit enum variant does not take a payload",
												front.log.DiagCode.TypeMismatch
											);
										}
										.Tuple => {
											if pat_is_struct {
												front.log.report(
													self.diag,
													.Error,
													ploc,
													"tuple variant cannot use struct pattern",
													.TypeMismatch
												);
											} else if (pbinds.len cast usize)
												!= vi.field_types.len {
												let mut mb [128]u8;
												let mut mp usize = 0;
												put.buf.str(
													&mb[0],
													&mp,
													128,
													"tuple variant pattern expects "
												);
												put.buf.u64(
													&mb[0],
													&mp,
													128,
													vi.field_types.len cast u64
												);
												put.buf.str(
													&mb[0],
													&mp,
													128,
													" binding(s), got "
												);
												put.buf.u64(
													&mb[0],
													&mp,
													128,
													pbinds.len cast u64
												);
												front.log.report(
													self.diag,
													front.log.Level.Error,
													ploc,
													mb[0..mp],
													front.log.DiagCode.TypeMismatch
												);
											}
										}
										.Struct => {
											if !pat_is_struct {
												front.log.report(
													self.diag,
													front.log.Level.Error,
													ploc,
													"struct variant pattern must use struct syntax",
													front.log.DiagCode.TypeMismatch
												);
											}
										}
									}
								} else {
									front.log.report(
										self.diag,
										front.log.Level.Error,
										ploc,
										"unknown enum variant",
										front.log.DiagCode.UnknownMember
									);
								}
							}
							let mut matched_struct_fields usize = 0;
							for let mut k usize = 0; k < (pbinds.len cast usize); k += 1 {
								let b front.aosoa.MatchBindingId = .{ raw = a.span_get(pbinds, k) };
								let bname []u8 = a.match_bind_name(b);
								let bloc = a.match_bind_loc(b);
								let bfield []u8 = a.match_bind_field(b);
								let mut fidx usize = k;
								let mut field_ok = true;
								if vinfo_ptr != null && pat_is_struct
									&& vinfo_ptr.payload_kind == .Struct {
									field_ok = false;
									for let mut fi usize = 0; fi < vinfo_ptr.field_names.len;
										fi += 1 {
										if std.str.eq(vinfo_ptr.field_names.data[fi], bfield) {
											fidx = fi;
											field_ok = true;
											break;
										}
									}
									if !field_ok {
										front.log.report(
											self.diag,
											front.log.Level.Error,
											bloc,
											"unknown field in struct variant pattern",
											front.log.DiagCode.UnknownMember
										);
									} else {
										let mut is_dup = false;
										for let mut prev usize = 0; prev < k; prev += 1 {
											let pb front.aosoa.MatchBindingId = .{
												raw = a.span_get(pbinds, prev)
											};
											if std.str.eq(a.match_bind_field(pb), bfield) {
												is_dup = true;
												break;
											}
										}
										if is_dup {
											front.log.report(
												self.diag,
												front.log.Level.Error,
												bloc,
												"duplicate field in struct variant pattern",
												front.log.DiagCode.InvalidControlFlow
											);
										} else {
											matched_struct_fields += 1;
										}
									}
								}
								if !std.str.eq(bname, "_") {
									let mut bsym middle.symbol.Symbol = middle.symbol.Symbol.new(
										middle.symbol.SymKind.Var,
										bname,
										bloc
									);
									if vinfo_ptr != null && field_ok
										&& ((pat_is_struct && vinfo_ptr.payload_kind == .Struct)
										|| (!pat_is_struct && vinfo_ptr.payload_kind == .Tuple))
										&& fidx < vinfo_ptr.field_types.len {
										let fty *mut middle.types.StType =
											vinfo_ptr.field_types.data[fidx];
										bsym.ty = if scr_is_ptr {
											self.tx.pointer(fty, scr_is_mut, false)
										} else {
											fty
										};
									} else {
										bsym.ty = self.tx.poison_t;
									}
									bsym.is_mutable = a.match_bind_is_mut(b);
									let _ = self.scopes.define(bsym);
								}
							}
							if vinfo_ptr != null && pat_is_struct
								&& vinfo_ptr.payload_kind == front.aosoa.EnumPayloadKind.Struct
								&& matched_struct_fields < vinfo_ptr.field_names.len {
								front.log.report(
									self.diag,
									front.log.Level.Error,
									ploc,
									"missing field in struct variant pattern",
									front.log.DiagCode.InvalidControlFlow
								);
							}
						}
					}
					let arm_body = a.match_arm_body(arm);
					let prev_sup = self.suppress_tail_discard_stmt;
					if prev_mv {
						let mut arm_exp ?*mut middle.types.StType = prev_me;
						if arm_exp == null && match_res != null && middle.types.underlying(match_res).kind
							!= middle.types.TypeKind.Never {
							arm_exp = match_res;
						}
						self.suppress_tail_discard_stmt = arm_body.raw;
						let aty = self.check_stmt_value(arm_body, arm_exp);
						match_res = if match_res == null {
							aty
						} else {
							self.unify_branch_types(match_res, aty, a.match_arm_loc(arm))
						};
					} else {
						self.check_stmt(arm_body);
					}
					self.suppress_tail_discard_stmt = prev_sup;
					self.scopes.leave();
				}
				if wildcard_loc.line == 0 {
					if enum_u.kind == middle.types.TypeKind.Enum && seen_vals.len
						< enum_u.field_names.len {
						report_missing_enum_patterns(self, sloc, enum_u, &seen_vals);
					} else if scr_u.kind == middle.types.TypeKind.SInt || scr_u.kind
						== middle.types.TypeKind.UInt {
						let mut diag front.log.Diagnostic = front.log.Diagnostic.make(
							.Error,
							.InvalidControlFlow,
							"non-exhaustive match on integer type",
							front.log.SourceSpan.from_loc(sloc)
						);
						diag.help = "add a wildcard arm to handle remaining integer values";
						front.log.emit(self.diag, diag);
					}
				}
				seen_vals.free_array();
				self.match_result = if prev_mv { match_res } else { prev_mr };
				self.match_expected = prev_me;
				self.in_match_value = prev_mv;
			}
			.Return => {
				if !self.in_fn_scope {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						sloc,
						"return outside of a function",
						front.log.DiagCode.InvalidControlFlow
					);
				}
				let rv = a.stmt_ret_val(s);
				if middle.types.is_ty.unit(self.current_ret_ty) {
					if rv.is_valid() {
						let rty *mut middle.types.StType = self.check_expr(
							rv,
							self.current_ret_ty
						);
						if !middle.types.is_ty.poison(rty)
							&& !middle.types.is_ty.assignable(self.current_ret_ty, rty)
							&& !middle.types.is_ty.unit(rty) {
							report.mismatch.ty(
								self,
								a.expr_span(rv),
								"return type mismatch",
								self.current_ret_ty,
								rty,
								"return type declared here",
								self.current_ret_loc
							);
						}
					}
				} else {
					if rv.is_null() {
						front.log.report(
						self.diag,
							front.log.Level.Error,
							sloc,
							"non-() function must return a value",
							front.log.DiagCode.TypeMismatch
						);
					} else {
						let rty *mut middle.types.StType = self.check_expr(
							rv,
							self.current_ret_ty
						);
						if !middle.types.is_ty.poison(rty)
							&& !middle.types.is_ty.assignable(self.current_ret_ty, rty) {
							report.mismatch.ty(
								self,
								a.expr_span(rv),
								"return type mismatch",
								self.current_ret_ty,
								rty,
								"return type declared here",
								self.current_ret_loc
							);
						}
					}
				}
				if self.current_fn_must_tail {
					let mut tail_ok = false;
					if rv.is_valid() && a.expr_kind(rv) == front.aosoa.ExprKind.Call {
						let rlhs = a.expr_lhs(rv);
						if rlhs.is_valid() {
							let rsym ?*opaque = a.expr_sema_sym(rlhs);
							if rsym != null {
								let csym *middle.symbol.Symbol = rsym
									cast *middle.symbol.Symbol;
								let cty ?*mut middle.types.StType = csym.ty;
								if cty != null {
									let cu *mut middle.types.StType =
										middle.types.underlying(cty);
									tail_ok = cu.kind == middle.types.TypeKind.Function
										&& cu.fn_abi == self.current_fn_abi;
								}
							}
						}
					}
					if !tail_ok {
						let mut mb [128]u8;
						let mut mp usize = 0;
						put.buf.str(
							&mb[0],
							&mp,
							128,
							"$fn.tail requires every reachable return to be a direct call "
						);
						put.buf.str(&mb[0], &mp, 128, "with an LLVM-compatible signature");
						front.log.report(
						self.diag,
							front.log.Level.Error,
							sloc,
							mb[0..mp],
							front.log.DiagCode.InvalidAttribute
						);
					}
				}
			}
			.Yield => {
				if !self.in_yield_scope {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						sloc,
						"yield outside of a macro or value-producing block",
						front.log.DiagCode.InvalidControlFlow
					);
				} else {
					let yv = a.stmt_ret_val(s);
					let cur_y ?*mut middle.types.StType = self.current_yield_ty;
					if cur_y != null {
						if middle.types.is_ty.unit(cur_y) {
							if yv.is_valid() {
								let _ = self.check_expr(yv, cur_y);
							}
							if self.yield_inferred_ty == null {
								self.yield_inferred_ty = self.tx.unit_t;
							}
						} else {
							if yv.is_null() {
								front.log.report(
									self.diag,
									front.log.Level.Error,
									sloc,
									"non-() block or macro must yield a value",
									front.log.DiagCode.TypeMismatch
								);
							} else {
								let yty *mut middle.types.StType = self.check_expr(yv, cur_y);
								if !middle.types.is_ty.poison(yty)
									&& !middle.types.is_ty.assignable(cur_y, yty) {
									report.mismatch.ty(
										self,
										a.expr_span(yv),
										"yield type mismatch",
										cur_y,
										yty,
										"expected type here",
										sloc
									);
								}
							}
							if self.yield_inferred_ty == null {
								self.yield_inferred_ty = cur_y;
							}
						}
					} else {
						let yty *mut middle.types.StType = if yv.is_valid() {
							self.check_expr(yv, null)
						} else {
							self.tx.unit_t
						};
						self.yield_inferred_ty = yty;
						self.current_yield_ty = yty;
					}
				}
			}
			.Defer => self.check_stmt(a.stmt_defer_body(s)),
			.Asm => {
				if self.in_pure_fn {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						sloc,
						"inline asm is not allowed in $fn.pure functions",
						front.log.DiagCode.InvalidAttribute
					);
				}
				let outs = a.stmt_asm_outputs(s);
				for let mut i usize = 0; i < (outs.len cast usize); i += 1 {
					let _ = self.check_expr(a.asm_op_expr(.{ raw = a.span_get(outs, i) }), null);
				}
				let ins = a.stmt_asm_inputs(s);
				for let mut i usize = 0; i < (ins.len cast usize); i += 1 {
					let _ = self.check_expr(a.asm_op_expr(.{ raw = a.span_get(ins, i) }), null);
				}
			}
			_ => {}
		}
	}

	/// Unifies two branch/arm result types, treating `Never` as bottom type.
	pub fn unify_branch_types(
		self *mut SemaContext,
		a *mut middle.types.StType,
		b *mut middle.types.StType,
		loc front.log.SourceLoc
	) *mut middle.types.StType {
		if middle.types.is_ty.poison(a) {
			return b;
		}
		if middle.types.is_ty.poison(b) {
			return a;
		}
		let ua *mut middle.types.StType = middle.types.underlying(a);
		let ub *mut middle.types.StType = middle.types.underlying(b);
		if ua.kind == middle.types.TypeKind.Never {
			return b;
		}
		if ub.kind == middle.types.TypeKind.Never {
			return a;
		}
		if middle.types.is_ty.assignable(a, b) {
			return a;
		}
		if middle.types.is_ty.assignable(b, a) {
			return b;
		}
		front.log.report(
						self.diag,
			front.log.Level.Error,
			loc,
			"branch types do not match",
			front.log.DiagCode.TypeMismatch
		);
		self.tx.poison_t
	}

	/// Checks a statement in expression position and returns its value type.
	pub fn check_stmt_value(
		self *mut SemaContext,
		s front.aosoa.StmtId,
		expected ?*mut middle.types.StType
	) *mut middle.types.StType {
		if s.is_null() {
			return self.tx.unit_t;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let kind = a.stmt_kind(s);
		if a.stmt_flag(s, front.aosoa.stmt_flag.EXPAND) && (kind == .If || kind == .Block) {
			if expected != null && middle.types.is_ty.unit(expected) {
				self.check_stmt(s);
				return self.tx.unit_t;
			}
			let selected front.aosoa.StmtId = if kind == .If {
				self.choose_expansion(s)
			} else {
				s
			};
			if kind == .If && selected.is_null() && self.in_generic_def {
				return if expected != null && !middle.types.is_ty.poison(expected) {
					expected
				} else {
					self.tx.inferred_t
				};
			}
			let result *mut middle.types.StType = self.check_block_value(selected, expected);
			if middle.types.is_ty.unit(result) {
				expansion_error(
					self,
					a.stmt_loc(s),
					"selected compile-time path must yield a value"
				);
				return self.tx.poison_t;
			}
			return result;
		}
		match kind {
			.Block => return self.check_block_value(s, expected),
			.If => return self.check_if_value(s, expected),
			.Match => return self.check_match_value(s, expected),
			.Return | .Yield | .Unreachable | .Break | .Continue => {
				self.check_stmt(s);
				return self.tx.never_t;
			}
			_ => {
				self.check_stmt(s);
				return self.tx.unit_t;
			}
		}
	}

	/// Checks a `{ ... }` block in expression position and returns its value type.
	pub fn check_block_value(
		self *mut SemaContext,
		s front.aosoa.StmtId,
		expected ?*mut middle.types.StType
	) *mut middle.types.StType {
		if s.is_null() {
			return self.tx.unit_t;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		if a.stmt_kind(s) != front.aosoa.StmtKind.Block {
			return self.check_stmt_value(s, expected);
		}
		let _ = self.scopes.enter();
		let mut exit_narrows front.aosoa.ValList<NullNarrowing> =
			front.aosoa.ValList<NullNarrowing>.empty();
		let mut res ?*mut middle.types.StType = null;
		let body = a.stmt_body(s);
		let tail = a.stmt_tail_expr(s);
		for let mut i usize = 0; i < (body.len cast usize); i += 1 {
			let st front.aosoa.StmtId = .{ raw = a.span_get(body, i) };
			if tail.is_null() && i + 1 == (body.len cast usize) && st.is_valid() {
				let stk = a.stmt_kind(st);
				if stk == front.aosoa.StmtKind.If || stk == front.aosoa.StmtKind.Match
					|| stk == front.aosoa.StmtKind.Block || stk == front.aosoa.StmtKind.Return
					|| stk == front.aosoa.StmtKind.Yield
					|| stk == front.aosoa.StmtKind.Unreachable || stk == front.aosoa.StmtKind.Break
					|| stk == front.aosoa.StmtKind.Continue {
					res = self.check_stmt_value(st, expected);
				} else {
					self.check_stmt(st);
				}
			} else {
				self.check_stmt(st);
			}
			if st.is_valid() && a.stmt_kind(st) == front.aosoa.StmtKind.If
						&& !a.stmt_flag(st, front.aosoa.stmt_flag.EXPAND)
				&& a.stmt_else_block(st).is_null()
				&& middle.sema.control_flow.stmt.exits_block(a, a.stmt_then_block(st)) {
				let prev_len = exit_narrows.len;
				null_narrowings.collect(self, a.stmt_cond(st), false, &exit_narrows);
				null_narrowings.apply(&self.tx, &exit_narrows, prev_len);
			}
		}
		if tail.is_valid() {
			let eff_expected ?*mut middle.types.StType = if expected != null {
				expected
			} else {
				self.yield_inferred_ty
			};
			res = self.check_expr(tail, eff_expected);
			if expected != null {
				if middle.types.is_ty.unit(expected) {
					self.check_discarded_expr(tail);
				}
			}
		} else if res == null {
			let yinf ?*mut middle.types.StType = self.yield_inferred_ty;
			if self.in_yield_scope && yinf != null
				&& !middle.types.is_ty.unit(yinf) {
				if middle.sema.control_flow.stmt.returns(a, s) {
					res = yinf;
				} else {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						a.stmt_loc(s),
						"block does not yield a value on all paths",
						front.log.DiagCode.InvalidControlFlow
					);
					res = self.tx.poison_t;
				}
			} else {
				res = if middle.sema.control_flow.stmt.returns(a, s) {
					self.tx.never_t
				} else {
					self.tx.unit_t
				};
			}
		}
		null_narrowings.restore(&exit_narrows);
		self.scopes.leave();
		if res != null { res } else { self.tx.unit_t }
	}

	/// Checks an `if` expression and returns its unified branch type.
	pub fn check_if_value(
		self *mut SemaContext,
		s front.aosoa.StmtId,
		expected ?*mut middle.types.StType
	) *mut middle.types.StType {
		if s.is_null() {
			return self.tx.unit_t;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let sloc = a.stmt_loc(s);
		let cond = a.stmt_cond(s);
		let cty *mut middle.types.StType = self.check_expr(cond, self.tx.bool_t);
		if !middle.types.is_ty.poison(cty) && middle.types.underlying(cty).kind
			!= middle.types.TypeKind.Bool {
			front.log.report(
						self.diag,
				front.log.Level.Error,
				sloc,
				"if condition must be bool",
				front.log.DiagCode.TypeMismatch
			);
		}
		let mut then_narrows front.aosoa.ValList<NullNarrowing> =
			front.aosoa.ValList<NullNarrowing>.empty();
		null_narrowings.collect(self, cond, true, &then_narrows);
		null_narrowings.apply(&self.tx, &then_narrows, 0);
		let t1 *mut middle.types.StType = self.check_block_value(a.stmt_then_block(s), expected);
		null_narrowings.restore(&then_narrows);
		let eb = a.stmt_else_block(s);
		if eb.is_null() {
			let u1 *mut middle.types.StType = middle.types.underlying(t1);
			if !middle.types.is_ty.unit(u1)
				&& u1.kind != middle.types.TypeKind.Never
				&& u1.kind != middle.types.TypeKind.Poison {
				front.log.report(
						self.diag,
					front.log.Level.Error,
					sloc,
					"if expression without else must evaluate to ()",
					front.log.DiagCode.InvalidControlFlow
				);
			}
			return self.tx.unit_t;
		}
		let u1 *mut middle.types.StType = middle.types.underlying(t1);
		let mut exp2 ?*mut middle.types.StType = expected;
		if u1.kind != middle.types.TypeKind.Never {
			exp2 = t1;
		}
		let mut else_narrows front.aosoa.ValList<NullNarrowing> =
			front.aosoa.ValList<NullNarrowing>.empty();
		null_narrowings.collect(self, cond, false, &else_narrows);
		null_narrowings.apply(&self.tx, &else_narrows, 0);
		let t2 *mut middle.types.StType = self.check_stmt_value(eb, exp2);
		null_narrowings.restore(&else_narrows);
		self.unify_branch_types(t1, t2, sloc)
	}

	/// Checks a `match` expression and returns its unified arm type.
	pub fn check_match_value(
		self *mut SemaContext,
		s front.aosoa.StmtId,
		expected ?*mut middle.types.StType
	) *mut middle.types.StType {
		if s.is_null() {
			return self.tx.unit_t;
		}
		let prev_mv = self.in_match_value;
		let prev_me ?*mut middle.types.StType = self.match_expected;
		let prev_mr ?*mut middle.types.StType = self.match_result;
		let mut is_val_match = true;
		if expected != null {
			if middle.types.is_ty.unit(expected) {
				is_val_match = false;
			}
		}
		self.in_match_value = is_val_match;
		self.match_expected = expected;
		self.match_result = null;
		self.check_stmt(s);
		let res ?*mut middle.types.StType = self.match_result;
		self.match_result = prev_mr;
		self.match_expected = prev_me;
		self.in_match_value = prev_mv;
		if res != null { res } else { self.tx.unit_t }
	}
}
