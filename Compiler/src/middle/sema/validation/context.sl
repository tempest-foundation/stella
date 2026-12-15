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
import "std/hash.sl";
import "std/mem.sl";
import "std/str.sl";

/// Executes `make_type_subst`.
pub fn make_type_subst(
	name []u8,
	ty *mut middle.types.StType
) middle.sema.generics.GenericSubstEntry {
	.{ name = name, is_const = false, ty = ty, const_val = 0, gp_id = 0 }
}

/// Represents the `QualifiedSym` data structure.
pub struct QualifiedSym {
	/// Stores the `mod_path` field (mod path).
	pub mod_path front.aosoa.ValList<[]u8>,
	/// Stores the `sym` field (sym).
	pub sym *mut middle.symbol.Symbol
}

/// Represents the `ImplMethodEntry` data structure.
pub struct ImplMethodEntry {
	/// Stores the `target_ty` field (target ty).
	pub target_ty *mut middle.types.StType,
	/// Stores the `fn_decl` field (fn decl).
	pub fn_decl front.aosoa.FnDeclId,
	/// Stores the `sym` field (sym).
	pub sym *mut middle.symbol.Symbol,
	/// Stores the `mod_path` field (mod path).
	pub mod_path front.aosoa.ValList<[]u8>,
	/// Stores the `generic_params` field (generic params).
	pub generic_params front.aosoa.SpanU32,
	/// True when the owning `impl` block belongs to the entry module.
	pub in_entry_mod bool,
	/// True for inherent `impl` methods; false for trait `impl` methods.
	pub is_inherent bool,
	/// Trait name when `is_inherent` is false; empty otherwise.
	pub trait_name []u8,
	/// Resolved trait generic arguments for generic trait impls.
	pub trait_args front.aosoa.PtrList<middle.types.StType>,
	/// Generic parameters declared on the trait (for default method/macro substitution).
	pub trait_gparams front.aosoa.SpanU32
}

/// Represents a generic method registered on a concrete `impl` block (inherent or trait).
pub struct GenericMethodEntry {
	/// Concrete target type owning the `impl` block.
	pub target_ty *mut middle.types.StType,
	/// Generic method declaration from the `impl` or a `trait` default body.
	pub fn_decl front.aosoa.FnDeclId,
	/// Module path of the owning `impl` block.
	pub mod_path front.aosoa.ValList<[]u8>,
	/// True when registered from an imported module.
	pub is_imported bool,
	/// True when accessible from outside the owning module.
	pub is_pub bool,
	/// True for inherent `impl` methods; false for trait `impl` methods.
	pub is_inherent bool,
	/// Trait name when `is_inherent` is false; empty otherwise.
	pub trait_name []u8,
	/// Resolved trait generic arguments for generic trait impls.
	pub trait_args front.aosoa.PtrList<middle.types.StType>
}

/// Result of looking up a method or macro on a type, including trait ambiguity info.
pub struct MethodLookupResult {
	/// Resolved method symbol, or null if not found or ambiguous.
	pub sym ?*mut middle.symbol.Symbol,
	/// True when two or more traits provide a matching method with no inherent override.
	pub is_ambiguous bool,
	/// First conflicting trait name when `is_ambiguous` is true.
	pub conflict_a []u8,
	/// Second conflicting trait name when `is_ambiguous` is true.
	pub conflict_b []u8
}

/// Represents the `GenericImplEntry` data structure.
pub struct GenericImplEntry {
	/// Stores the `imp` field (imp).
	pub imp front.aosoa.ImplDeclId,
	/// Stores the `mod_path` field (mod path).
	pub mod_path front.aosoa.ValList<[]u8>,
	/// Stores the `is_imported` field (is imported).
	pub is_imported bool
}

/// Represents the `GenericTypeInst` data structure.
pub struct GenericTypeInst {
	/// Stores the `origin_sym` field (origin sym).
	pub origin_sym *middle.symbol.Symbol,
	/// Stores the `args` field (args).
	pub args front.aosoa.PtrList<middle.types.StType>,
	/// Stores the `ty` field (ty).
	pub ty *mut middle.types.StType
}

/// Represents the `GenericFnInst` data structure.
pub struct GenericFnInst {
	/// Checked body belonging to this specialization.
	pub body front.aosoa.StmtId,
	/// Exact constant arguments, indexed by generic parameter position.
	pub const_args front.aosoa.ValList<u64>,
	/// Stores the `origin_fn` field (origin fn).
	pub origin_fn front.aosoa.FnDeclId,
	/// Stores the `args` field (args).
	pub args front.aosoa.PtrList<middle.types.StType>,
	/// Stores the `sym` field (sym).
	pub sym *mut middle.symbol.Symbol,
	/// Stores the `mod_path` field (mod path).
	pub mod_path front.aosoa.ValList<[]u8>,
	/// Stores the `self_ty` field (self ty).
	pub self_ty ?*mut middle.types.StType,
	/// Substitutions active while checking this specialization.
	pub substitutions front.aosoa.ValList<middle.sema.generics.GenericSubstEntry>
}

/// Associates an unresolved literal-typed local symbol with an expression.
pub struct InferredLitExpr {
	/// Local symbol whose type is `IntLit` or `FloatLit`.
	pub sym *mut middle.symbol.Symbol,
	/// Expression whose type depends on `sym`.
	pub expr front.aosoa.ExprId
}

/// Links two expressions constrained to share the same literal-inferred type.
pub struct InferredLitEdge {
	/// First linked expression.
	pub a front.aosoa.ExprId,
	/// Second linked expression.
	pub b front.aosoa.ExprId
}

/// Macro call deferred until unresolved literal-typed arguments are inferred.
pub struct DeferredMacroCall {
	/// Macro symbol.
	pub sym *middle.symbol.Symbol,
	/// Resolved function type of the macro.
	pub fn_type *mut middle.types.StType,
	/// Call expression ID.
	pub call front.aosoa.ExprId,
	/// Call arguments span.
	pub raw_args front.aosoa.SpanU32,
	/// Active `Self` type for impl/trait macros, or null for free macros.
	pub self_ty ?*mut middle.types.StType
}

/// Stores the module path where a trait declaration lives.
pub struct TraitModEntry {
	/// Module path segments of the trait declaration.
	pub mod_path front.aosoa.ValList<[]u8>
}

/// Represents the `TraitImplEntry` data structure.
pub struct TraitImplEntry {
	/// Stores the `trait_name` field (trait name).
	pub trait_name []u8,
	/// Stores the `target_ty` field (target ty).
	pub target_ty *mut middle.types.StType,
	/// Resolved generic arguments supplied to the trait in `impl Trait<Args> for Type`.
	pub trait_args front.aosoa.PtrList<middle.types.StType>
}

/// Represents the `ImplConstEntry` data structure.
pub struct ImplConstEntry {
	/// Stores the `target_ty` field (target ty).
	pub target_ty *mut middle.types.StType,
	/// Stores the `name` field (name).
	pub name []u8,
	/// Stores the `sym` field (sym).
	pub sym *mut middle.symbol.Symbol
}

/// Represents the `SemaContext` data structure.
pub struct SemaContext {
	/// AoSoA node store.
	pub aosoa *mut front.aosoa.AoSoAContext,
	/// Stores the `diag` field (diag).
	pub diag *mut front.log.DiagState,
	/// Stores the `tx` field (tx).
	pub tx middle.types.TypeContext,
	/// Stores the `scopes` field (scopes).
	pub scopes middle.symbol.ScopeStack,
	/// Stores the `current_ret_ty` field (current ret ty).
	pub current_ret_ty *mut middle.types.StType,
	/// Source location of the active function's declared return type.
	pub current_ret_loc front.log.SourceLoc,
	/// Stores the `current_yield_ty` field (current yield ty).
	pub current_yield_ty ?*mut middle.types.StType,
	/// True when checking inside a macro or value-producing block expression.
	pub in_yield_scope bool,
	/// Inferred or unified yield type within the active yield scope.
	pub yield_inferred_ty ?*mut middle.types.StType,
	/// True when checking inside a function body (or a macro called from one).
	pub in_fn_scope bool,
	/// Stores the `current_self_ty` field (current self ty).
	pub current_self_ty ?*mut middle.types.StType,
	/// Stores the `current_fn_must_tail` field (current fn must tail).
	pub current_fn_must_tail bool,
	/// Stores the `current_fn_abi` field (current fn abi).
	pub current_fn_abi middle.types.AbiKind,
	/// Name of the active function being type-checked (empty outside functions).
	pub current_fn_name []u8,
	/// True when checking inside a macro expansion; `macro_call_loc` holds the call site.
	pub has_macro_call_loc bool,
	/// Call-site source location of the outermost active macro expansion.
	pub macro_call_loc front.log.SourceLoc,
	/// Stores the `in_imported_mod` field (in imported mod).
	pub in_imported_mod bool,
	/// True while type-checking a generic function or impl body at definition time.
	pub in_generic_def bool,
	/// True when the active generic body skipped a generic-dependent `const if`.
	pub saw_deferred_expansion bool,
	/// Stores the `current_mod_path` field (current mod path).
	pub current_mod_path ?*front.aosoa.ValList<[]u8>,
	/// First scope index belonging to the active function/macro's local scopes.
	pub local_scope_min_depth usize,
	/// Stores the `generic_subst` field (generic subst).
	pub generic_subst front.aosoa.ValList<middle.sema.generics.GenericSubstEntry>,
	/// Stores the `imported_syms` field (imported syms).
	pub imported_syms front.aosoa.ValList<QualifiedSym>,
	/// Separate-chaining buckets for `imported_syms` by `sym.simple`.
	pub imp_name_buckets [*]mut isize,
	/// Capacity of `imp_name_buckets` (power of 2).
	pub imp_name_bucket_cap usize,
	/// Next index chain for `imp_name_buckets` (-1 = end).
	pub imp_name_next front.aosoa.ValList<isize>,
	/// Separate-chaining buckets for `imported_syms` by `sym.fn_decl` ID.
	pub imp_fn_buckets [*]mut isize,
	/// Capacity of `imp_fn_buckets` (power of 2).
	pub imp_fn_bucket_cap usize,
	/// Next index chain for `imp_fn_buckets` (-1 = end).
	pub imp_fn_next front.aosoa.ValList<isize>,
	/// Stores the `impl_methods` field (impl methods).
	pub impl_methods front.aosoa.ValList<ImplMethodEntry>,
	/// Generic methods registered on concrete `impl` blocks.
	pub generic_methods front.aosoa.ValList<GenericMethodEntry>,
	/// Stores the `impl_consts` field (impl consts).
	pub impl_consts front.aosoa.ValList<ImplConstEntry>,
	/// Stores the `generic_impls` field (generic impls).
	pub generic_impls front.aosoa.ValList<GenericImplEntry>,
	/// Stores the `trait_impls` field (trait impls).
	pub trait_impls front.aosoa.ValList<TraitImplEntry>,
	/// Stores the `traits` field (traits).
	pub traits front.aosoa.ValList<front.aosoa.TraitDeclId>,
	/// Module path where each registered trait in `traits` was declared.
	pub trait_mod_paths front.aosoa.ValList<TraitModEntry>,
	/// Stores the `foreign_traits` field (foreign traits).
	pub foreign_traits front.aosoa.ValList<[]u8>,
	/// Stores the `mod_names` field (mod names).
	pub mod_names front.aosoa.ValList<[]u8>,
	/// Stores the `generic_types` field (generic types).
	pub generic_types front.aosoa.ValList<GenericTypeInst>,
	/// Stores the `generic_fns` field (generic fns).
	pub generic_fns front.aosoa.ValList<GenericFnInst>,
	/// Stores the `embed_files` field (embed files).
	pub embed_files front.aosoa.ValList<[]u8>,
	/// Stores the `inferred_lit_syms` field (inferred lit syms).
	pub inferred_lit_syms front.aosoa.PtrList<middle.symbol.Symbol>,
	/// Expressions associated with unresolved literal-typed local symbols.
	pub inferred_lit_exprs front.aosoa.ValList<InferredLitExpr>,
	/// Bidirectional type-equality edges between unresolved literal expressions.
	pub inferred_lit_edges front.aosoa.ValList<InferredLitEdge>,
	/// Macro calls deferred until literal-typed arguments are resolved.
	pub deferred_macro_calls front.aosoa.ValList<DeferredMacroCall>,
	/// True while flushing deferred macro calls at the end of a function body.
	pub flushing_deferred_macros bool,
	/// Statement ID whose tail expression is consumed by a surrounding `match` expression.
	pub suppress_tail_discard_stmt u32,
	/// Whether the current `match` statement is being checked as a value expression.
	pub in_match_value bool,
	/// Expected result type for arms of a `match` expression.
	pub match_expected ?*mut middle.types.StType,
	/// Unified result type accumulated across arms of a `match` expression.
	pub match_result ?*mut middle.types.StType,
	/// Call-site argument span for the macro currently being validated.
	pub macro_varargs front.aosoa.SpanU32,
	/// Number of fixed parameters of the macro currently being validated.
	pub macro_fixed_argc usize,
	/// Active compile-time loop variable bindings.
	pub expansion_counters ?*front.aosoa.PtrList<middle.symbol.Symbol>,
	/// Closest loop to the statement being checked, including expanded loops.
	pub checking_loop front.aosoa.StmtId,
	/// Number of active compile-time loops.
	pub expansion_depth usize,
	/// Iteration count shared by nested compile-time loops.
	pub expansion_iterations usize,
	/// Whether the current function being checked is `$fn.pure`.
	pub in_pure_fn bool,
	/// Whether the current function being checked is `const fn`.
	pub in_const_fn bool,
	/// Entry module of the compilation unit (module 0).
	pub entry_mod ?*front.aosoa.Module,
	/// Trait name active while checking a trait impl or default method body.
	pub current_trait_name []u8,
	/// Trait generic arguments active while checking a trait impl or default method body.
	pub current_trait_args front.aosoa.PtrList<middle.types.StType>,
	/// Generic parameter span of the function body currently being checked/monomorphized.
	pub active_fn_gparams front.aosoa.SpanU32
}

impl SemaContext {
	/// Initializes a `SemaContext` for `pointer_width`, `aosoa`, and `diag`.
	pub fn init(
		pointer_width i32,
		aosoa *mut front.aosoa.AoSoAContext,
		diag *mut front.log.DiagState
	) SemaContext {
		let mut scopes = middle.symbol.ScopeStack.init(&aosoa.arena);
		let _ = scopes.enter();
		let tx middle.types.TypeContext = middle.types.TypeContext.init(
			pointer_width,
			&aosoa.arena
		);
		let empty_buckets = front.aosoa.ValList<isize>.empty();
		.{
			aosoa = aosoa,
			diag = diag,
			tx = tx,
			scopes = scopes,
			current_ret_ty = tx.unit_t,
			current_ret_loc = front.log.SourceLoc.empty(),
			current_yield_ty = null,
			in_yield_scope = false,
			yield_inferred_ty = null,
			in_fn_scope = false,
			in_pure_fn = false,
			in_const_fn = false,
			current_self_ty = null,
			current_fn_must_tail = false,
			current_fn_abi = middle.types.AbiKind.Stella,
			current_fn_name = "",
			has_macro_call_loc = false,
			macro_call_loc = front.log.SourceLoc.empty(),
			in_imported_mod = false,
			in_generic_def = false,
			saw_deferred_expansion = false,
			current_mod_path = null,
			local_scope_min_depth = 1,
			generic_subst = front.aosoa.ValList<middle.sema.generics.GenericSubstEntry>.empty(),
			imported_syms = front.aosoa.ValList<QualifiedSym>.empty(),
			imp_name_buckets = empty_buckets.data,
			imp_name_bucket_cap = 0,
			imp_name_next = front.aosoa.ValList<isize>.empty(),
			imp_fn_buckets = empty_buckets.data,
			imp_fn_bucket_cap = 0,
			imp_fn_next = front.aosoa.ValList<isize>.empty(),
			impl_methods = front.aosoa.ValList<ImplMethodEntry>.empty(),
			generic_methods = front.aosoa.ValList<GenericMethodEntry>.empty(),
			impl_consts = front.aosoa.ValList<ImplConstEntry>.empty(),
			generic_impls = front.aosoa.ValList<GenericImplEntry>.empty(),
			trait_impls = front.aosoa.ValList<TraitImplEntry>.empty(),
			traits = front.aosoa.ValList<front.aosoa.TraitDeclId>.empty(),
			trait_mod_paths = front.aosoa.ValList<TraitModEntry>.empty(),
			foreign_traits = front.aosoa.ValList<[]u8>.empty(),
			mod_names = front.aosoa.ValList<[]u8>.empty(),
			generic_types = front.aosoa.ValList<GenericTypeInst>.empty(),
			generic_fns = front.aosoa.ValList<GenericFnInst>.empty(),
			embed_files = front.aosoa.ValList<[]u8>.empty(),
			inferred_lit_syms = front.aosoa.PtrList<middle.symbol.Symbol>.empty(),
			inferred_lit_exprs = front.aosoa.ValList<InferredLitExpr>.empty(),
			inferred_lit_edges = front.aosoa.ValList<InferredLitEdge>.empty(),
			deferred_macro_calls = front.aosoa.ValList<DeferredMacroCall>.empty(),
			flushing_deferred_macros = false,
			suppress_tail_discard_stmt = 0,
			in_match_value = false,
			match_expected = null,
			match_result = null,
			macro_varargs = front.aosoa.EMPTY_SPAN,
			macro_fixed_argc = 0,
			expansion_counters = null,
			checking_loop = front.aosoa.null_id.STMT,
			expansion_depth = 0,
			expansion_iterations = 0,
			entry_mod = null,
			current_trait_name = "",
			current_trait_args = front.aosoa.PtrList<middle.types.StType>.empty(),
			active_fn_gparams = front.aosoa.EMPTY_SPAN
		}
	}
}

/// Semantic type and lvalue predicates.
pub mod is_ty {
	/// Returns true if `text` represents an exact floating-point literal within `sig_bits`
	/// precision.
	pub mod exact_float {
		pub fn bits(text []u8, sig_bits i32) bool {
		let mut exp_pos = text.len;
		let mut dot = text.len;
		for let mut i usize = 0; i < text.len; i += 1 {
			if text[i] == ('e' cast u8) || text[i] == ('E' cast u8) {
				exp_pos = i;
				break;
			}
			if text[i] == ('.' cast u8) {
				dot = i;
			}
		}
		let mut exp_val i64 = 0;
		if exp_pos < text.len {
			let mut ei = exp_pos + 1;
			let mut neg = false;
			if ei < text.len && text[ei] == ('-' cast u8) {
				neg = true;
				ei += 1;
			} else if ei < text.len && text[ei] == ('+' cast u8) {
				ei += 1;
			}
			for ei < text.len; ei += 1 {
				let c = text[ei];
				if c >= '0' && c <= '9' {
					exp_val = exp_val * 10 + ((c - '0') cast i64);
					if exp_val > 10000 {
						return false;
					}
				}
			}
			if neg {
				exp_val = -exp_val;
			}
		}
		let mut end = exp_pos;
		if dot < exp_pos {
			for end > dot + 1 && text[end - 1] == ('0' cast u8) {
				end -= 1;
			}
		}
		let frac_digits usize = if dot < end { end - (dot + 1) } else { 0 };
		let mut mantissa u64 = 0;
		let max_u64 = (0 cast u64) -% 1;
		for let mut i usize = 0; i < end; i += 1 {
			let c = text[i];
			if c < '0' || c > '9' {
				continue;
			}
			let d = (c - '0') cast u64;
			if mantissa > (max_u64 - d) / 10 {
				return false;
			}
			mantissa = mantissa * 10 + d;
		}
		if mantissa == 0 {
			return true;
		}
		let net_exp = exp_val - (frac_digits cast i64);
		if net_exp >= 0 {
			let mut val = mantissa;
			for let mut k i64 = 0; k < net_exp; k += 1 {
				for (val & 1) == 0 {
					val >>= 1;
				}
				if val > max_u64 / 5 {
					return false;
				}
				val *= 5;
			}
			for (val & 1) == 0 {
				val >>= 1;
			}
			let mut bits i32 = 0;
			for val > 0 {
				bits += 1;
				val >>= 1;
			}
			return bits <= sig_bits;
		}
		let neg_exp = (-net_exp) cast usize;
		if neg_exp > 15 {
			return false;
		}
		let mut val = mantissa;
		for let mut k usize = 0; k < neg_exp; k += 1 {
			if val % 5 != 0 {
				return false;
			}
			val /= 5;
		}
		for (val & 1) == 0 {
			val >>= 1;
		}
		let mut bits i32 = 0;
		for val > 0 {
			bits += 1;
			val >>= 1;
		}
		bits <= sig_bits
	}

	/// Executes `exact_float_lit`.
		pub fn lit(text []u8) bool {
			bits(text, 53)
		}
	}

	/// Executes `stella_repr_aggregate`.
	pub fn stella_repr_aggregate(t *mut middle.types.StType) bool {
		let u *mut middle.types.StType = middle.types.underlying(t);
		if u.kind == middle.types.TypeKind.Struct {
			return u.repr == middle.types.ReprKind.Stella && !u.is_opaque;
		}
		if u.kind == middle.types.TypeKind.Array {
			return stella_repr_aggregate(u.base_type());
		}
		false
	}

	/// Helper `concrete_integer`.
	pub fn concrete_integer(ty *mut middle.types.StType) bool {
		let kind = middle.types.underlying(ty).kind;
		kind == .UInt || kind == .SInt
	}

	/// Executes `numeric_compatible`.
	pub fn numeric_compatible(expected ?*mut middle.types.StType, is_float_lit bool) bool {
		if expected == null {
			return false;
		}
		let u *mut middle.types.StType = middle.types.underlying(expected);
		if is_float_lit {
			return u.kind == middle.types.TypeKind.Float;
		}
		return u.kind == middle.types.TypeKind.UInt || u.kind == middle.types.TypeKind.SInt
			|| u.kind == middle.types.TypeKind.Float;
	}

	/// Executes `assignable_lvalue`.
	pub fn assignable_lvalue(ctx *mut SemaContext, e front.aosoa.ExprId) bool {
		if e.is_null() {
			return false;
		}
		match ctx.aosoa.expr_kind(e) {
			.Ident => {
				let path = ctx.aosoa.expr_path(e);
				if path.len == 1 {
					let name []u8 = ctx.aosoa.str(.{ raw = ctx.aosoa.span_get(path, 0) });
					let sym ?*middle.symbol.Symbol = ctx.scopes.lookup(name);
					if sym != null {
						return sym.is_mutable;
					}
					let cmp ?*front.aosoa.ValList<[]u8> = ctx.current_mod_path;
					if cmp != null {
						let msym ?*middle.symbol.Symbol = ctx.lookup_in_mod_or_parents(cmp, name);
						if msym != null {
							return msym.is_mutable;
						}
					}
				} else if path.len > 1 {
					let qsym ?*middle.symbol.Symbol = ctx.lookup_qualified_span(path, path.len);
					if qsym != null {
						return qsym.is_mutable;
					}
				}
				let ssym ?*opaque = ctx.aosoa.expr_sema_sym(e);
				if ssym != null {
					let gsym = ssym cast *middle.symbol.Symbol;
					return gsym.is_mutable;
				}
				return false;
			}
			.Deref => {
				let lt *mut middle.types.StType = ctx.check_expr(ctx.aosoa.expr_lhs(e), null);
				let u *mut middle.types.StType = middle.types.underlying(lt);
				return u.kind == middle.types.TypeKind.Pointer && u.is_mutable;
			}
			.Index => {
				let lhs = ctx.aosoa.expr_lhs(e);
				let lt *mut middle.types.StType = ctx.check_expr(lhs, null);
				let u *mut middle.types.StType = middle.types.underlying(lt);
				if u.kind == middle.types.TypeKind.Pointer
					|| u.kind == middle.types.TypeKind.Slice {
					return u.is_mutable;
				}
				return assignable_lvalue(ctx, lhs);
			}
			.Member => {
				let mut chain = front.aosoa.ValList<[]u8>.empty();
				if extract_member_chain(ctx.aosoa, e, &chain) && chain.len >= 2
					&& ctx.scopes.lookup(chain.data[0]) == null {
					let qsym ?*mut middle.symbol.Symbol = ctx.lookup_qualified(&chain, chain.len);
					chain.free_array();
					if qsym != null {
						return qsym.is_mutable;
					}
				} else {
					chain.free_array();
				}
				let lhs = ctx.aosoa.expr_lhs(e);
				let lt *mut middle.types.StType = ctx.check_expr(lhs, null);
				let u *mut middle.types.StType = middle.types.underlying(lt);
				if u.kind == middle.types.TypeKind.Pointer {
					return u.is_mutable;
				}
				return assignable_lvalue(ctx, lhs);
			}
			.TupleIndex => {
				let lhs = ctx.aosoa.expr_lhs(e);
				let lt *mut middle.types.StType = ctx.check_expr(lhs, null);
				let u *mut middle.types.StType = middle.types.underlying(lt);
				if u.kind == middle.types.TypeKind.Pointer {
					return u.is_mutable;
				}
				return assignable_lvalue(ctx, lhs);
			}
			_ => return false
		}
	}
}

/// Executes `unwrap_float_lit`.
pub fn unwrap_float_lit(
	ctx *front.aosoa.AoSoAContext,
	e front.aosoa.ExprId
) front.aosoa.ExprId {
	if e.is_null() {
		return front.aosoa.null_id.EXPR;
	}
	if ctx.expr_kind(e) == front.aosoa.ExprKind.FloatLit {
		return e;
	}
	if ctx.expr_kind(e) == front.aosoa.ExprKind.Unary
		&& std.str.eq(ctx.expr_unary_op(e), "-") {
		let opnd = ctx.expr_rhs(e);
		if opnd.is_valid() && ctx.expr_kind(opnd) == front.aosoa.ExprKind.FloatLit {
			return opnd;
		}
	}
	front.aosoa.null_id.EXPR
}

/// Declaration attribute extraction and query helpers.
pub mod attr {
	/// Executes `align`.
	pub fn align(ctx *front.aosoa.AoSoAContext, attrs front.aosoa.SpanU32) u64 {
		if attrs.len == 0 {
			return 0;
		}
		for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
			let a front.aosoa.AttrId = .{ raw = ctx.span_get(attrs, i) };
			if !ctx.attr_negated(a) && std.str.eq(ctx.attr_name(a), "mem.align")
				&& ctx.attr_arg_count(a) > 0 && !ctx.attr_arg_is_str(a, 0) {
				let s []u8 = ctx.attr_arg(a, 0);
				let mut val u64 = 0;
				for let mut j usize = 0; j < s.len; j += 1 {
					let c = s[j];
					if c >= '0' && c <= '9' {
						val = val * 10 + ((c - '0') cast u64);
					}
				}
				return val;
			}
		}
		0
	}

	/// Enumerates `DiscardAttrKind` variants.
	pub enum DiscardAttrKind u8 {
		None,
		Allow,
		Require
	}

	/// Represents the `DiscardAttrInfo` data structure.
	pub struct DiscardAttrInfo {
		/// Resolved discard behavior.
		pub kind DiscardAttrKind,
		/// Optional diagnostic message from `$!diag.discard("message")`.
		pub msg []u8
	}

	/// Extracts and optionally validates `$diag.discard` / `$!diag.discard("message")` attributes.
	pub fn discard(
		diag ?*mut front.log.DiagState,
		ctx *front.aosoa.AoSoAContext,
		attrs front.aosoa.SpanU32,
		report_err bool
	) DiscardAttrInfo {
		let mut res DiscardAttrInfo = .{ kind = DiscardAttrKind.None, msg = "" };
		if attrs.len == 0 {
			return res;
		}
		for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
			let a front.aosoa.AttrId = .{ raw = ctx.span_get(attrs, i) };
			if !std.str.eq(ctx.attr_name(a), "diag.discard") {
				continue;
			}
			if !ctx.attr_negated(a) {
				if ctx.attr_arg_count(a) != 0 && report_err {
					if diag != null {
						front.log.report(
							diag,
							front.log.Level.Error,
							ctx.attr_loc(a),
							"$diag.discard does not accept arguments",
							front.log.DiagCode.InvalidAttribute
						);
					}
				}
				res.kind = DiscardAttrKind.Allow;
				res.msg = "";
			} else {
				let argc = ctx.attr_arg_count(a);
				if (argc > 1 || (argc == 1 && !ctx.attr_arg_is_str(a, 0)))
					&& report_err {
					if diag != null {
						front.log.report(
							diag,
							front.log.Level.Error,
							ctx.attr_loc(a),
							"$!diag.discard expects at most one string literal argument",
							front.log.DiagCode.InvalidAttribute
						);
					}
				}
				res.kind = DiscardAttrKind.Require;
				if argc == 1 && ctx.attr_arg_is_str(a, 0) {
					res.msg = ctx.attr_arg(a, 0);
				} else {
					res.msg = "";
				}
			}
		}
		res
	}

	/// Validates and extracts `$fn.pure` from `attrs`.
	pub fn pure(
		diag ?*mut front.log.DiagState,
		ctx *front.aosoa.AoSoAContext,
		attrs front.aosoa.SpanU32,
		loc front.log.SourceLoc,
		report_err bool
	) bool {
		if attrs.len == 0 {
			return false;
		}
		let mut is_pure = false;
		for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
			let a front.aosoa.AttrId = .{ raw = ctx.span_get(attrs, i) };
			if !std.str.eq(ctx.attr_name(a), "fn.pure") {
				continue;
			}
			if ctx.attr_negated(a) {
				if report_err && diag != null {
					front.log.report(
						diag,
						front.log.Level.Error,
						ctx.attr_loc(a),
						"`$!fn.pure` is not valid",
						front.log.DiagCode.InvalidAttribute
					);
				}
				continue;
			}
			if ctx.attr_arg_count(a) != 0 {
				if report_err && diag != null {
					front.log.report(
						diag,
						front.log.Level.Error,
						ctx.attr_loc(a),
						"`$fn.pure` does not take arguments",
						front.log.DiagCode.InvalidAttribute
					);
				}
				continue;
			}
			is_pure = true;
		}
		let _ = loc;
		is_pure
	}

	/// Executes `has_attr`.
	pub fn has(ctx *front.aosoa.AoSoAContext, attrs front.aosoa.SpanU32, name []u8) bool {
		if attrs.len == 0 {
			return false;
		}
		for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
			let a front.aosoa.AttrId = .{ raw = ctx.span_get(attrs, i) };
			if !ctx.attr_negated(a) && std.str.eq(ctx.attr_name(a), name) {
				return true;
			}
		}
		false
	}

	/// Returns true if `attrs` contains a negated `$!<name>` attribute.
	pub fn has_negated(ctx *front.aosoa.AoSoAContext, attrs front.aosoa.SpanU32, name []u8) bool {
		if attrs.len == 0 {
			return false;
		}
		for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
			let a front.aosoa.AttrId = .{ raw = ctx.span_get(attrs, i) };
			if ctx.attr_negated(a) && std.str.eq(ctx.attr_name(a), name) {
				return true;
			}
		}
		false
	}

	/// Executes `extract_abi_attr` (extract abi attr).
	pub fn abi(
		diag *mut front.log.DiagState,
		ctx *front.aosoa.AoSoAContext,
		attrs front.aosoa.SpanU32,
		loc front.log.SourceLoc,
		report_err bool
	) middle.types.AbiKind {
		if attrs.len == 0 {
			return middle.types.AbiKind.Stella;
		}
		for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
			let a front.aosoa.AttrId = .{ raw = ctx.span_get(attrs, i) };
			if !ctx.attr_negated(a) && std.str.eq(ctx.attr_name(a), "fn.abi") {
				if ctx.attr_arg_count(a) == 1 && !ctx.attr_arg_is_str(a, 0) {
					if std.str.eq(ctx.attr_arg(a, 0), "c") {
						return middle.types.AbiKind.C;
					}
					if std.str.eq(ctx.attr_arg(a, 0), "stella") {
						return middle.types.AbiKind.Stella;
					}
				}
				if report_err {
					front.log.report(
						diag,
						front.log.Level.Error,
						loc,
						"unsupported ABI in $fn.abi(...) attribute",
						front.log.DiagCode.InvalidAttribute
					);
				}
				return middle.types.AbiKind.Stella;
			}
		}
		middle.types.AbiKind.Stella
	}

	/// Applies the struct representation and packing attributes.
	pub fn apply_repr(
		diag *mut front.log.DiagState,
		ctx *front.aosoa.AoSoAContext,
		attrs front.aosoa.SpanU32,
		ty *mut middle.types.StType
	) {
		let mut seen = false;
		for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
			let a front.aosoa.AttrId = .{ raw = ctx.span_get(attrs, i) };
			if ctx.attr_negated(a) || !std.str.eq(ctx.attr_name(a), "mem.repr") {
				continue;
			}
			let count = ctx.attr_arg_count(a) cast usize;
			let mut repr = middle.types.ReprKind.Stella;
			let mut has_repr = false;
			let mut packed = false;
			let mut valid = !seen && count > 0;
			for let mut j usize = 0; valid && j < count; j += 1 {
				let arg = ctx.attr_arg(a, j);
				if ctx.attr_arg_is_str(a, j) {
					valid = false;
				} else if !packed && std.str.eq(arg, "packed") {
					packed = true;
				} else if !has_repr && std.str.eq(arg, "c") {
					repr = middle.types.ReprKind.C;
					has_repr = true;
				} else if !has_repr && std.str.eq(arg, "stella") {
					has_repr = true;
				} else {
					valid = false;
				}
			}
			if valid && packed && align(ctx, attrs) > 1 {
				front.log.report(
					diag,
					front.log.Level.Error,
					ctx.attr_loc(a),
					"$mem.repr packing requires byte alignment",
					front.log.DiagCode.InvalidAttribute
				);
			} else if valid {
				ty.repr = repr;
				ty.is_packed = packed;
			} else {
				front.log.report(
					diag,
					front.log.Level.Error,
					ctx.attr_loc(a),
					"expected one representation and optional packing in $mem.repr",
					front.log.DiagCode.InvalidAttribute
				);
			}
			seen = true;
		}
	}
}

/// Attribute and naked-function validation helpers.
pub mod validate {
	/// Declaration or AST node kind on which attributes appear.
	pub enum AttrTarget u8 {
		File,
		Module,
		Import,
		Function,
		ExternFunction,
		Macro,
		Method,
		FunctionType,
		Param,
		Struct,
		Union,
		Enum,
		TypeBinding,
		Global,
		Trait,
		Impl,
		LocalVar
	}

	mod target_kind {
		pub fn is_fn_like(t AttrTarget) bool {
			t == .Function || t == .ExternFunction || t == .Method || t == .FunctionType
		}

		pub fn is_callable_body(t AttrTarget) bool {
			t == .Function || t == .Method
		}

		pub fn is_type_decl(t AttrTarget) bool {
			t == .Struct || t == .Union || t == .Enum || t == .TypeBinding
		}

		pub fn is_aggregate(t AttrTarget) bool {
			t == .Struct || t == .Union || t == .Enum
		}
	}

	fn report_invalid(
		diag *mut front.log.DiagState,
		loc front.log.SourceLoc,
		msg []u8
	) {
		front.log.report(
			diag,
			front.log.Level.Error,
			loc,
			msg,
			front.log.DiagCode.InvalidAttribute
		);
	}

	fn matches_target(name []u8, t AttrTarget) bool {
		if std.str.eq(name, "diag.discard") {
			return target_kind.is_fn_like(t) || target_kind.is_type_decl(t);
		}
		if std.str.eq(name, "fn.abi") || std.str.eq(name, "fn.pure") {
			return target_kind.is_fn_like(t);
		}
		if std.str.eq(name, "fn.tail") || std.str.eq(name, "opt.inline")
			|| std.str.eq(name, "rt.sanitize") {
			return target_kind.is_callable_body(t);
		}
		if std.str.eq(name, "fn.naked") {
			return target_kind.is_callable_body(t) || t == .ExternFunction || t == .Macro;
		}
		if std.str.eq(name, "link.name") {
			return t == .Function || t == .ExternFunction || t == .Method || t == .Global;
		}
		if std.str.eq(name, "link.used") || std.str.eq(name, "link.section") {
			return t == .Function || t == .Method || t == .Global;
		}
		if std.str.eq(name, "mem.repr") || std.str.eq(name, "mem.layout") {
			return t == .Struct;
		}
		if std.str.eq(name, "mem.align") {
			return target_kind.is_aggregate(t);
		}
		false
	}

	fn is_known(name []u8) bool {
		std.str.eq(name, "diag.discard")
			|| std.str.eq(name, "fn.abi")
			|| std.str.eq(name, "fn.pure")
			|| std.str.eq(name, "fn.tail")
			|| std.str.eq(name, "fn.naked")
			|| std.str.eq(name, "opt.inline")
			|| std.str.eq(name, "rt.sanitize")
			|| std.str.eq(name, "link.name")
			|| std.str.eq(name, "link.used")
			|| std.str.eq(name, "link.section")
			|| std.str.eq(name, "mem.repr")
			|| std.str.eq(name, "mem.align")
			|| std.str.eq(name, "mem.layout")
	}

	/// Validates attribute names, placement, negation, and arguments on `target`.
	pub fn attrs(
		diag *mut front.log.DiagState,
		ctx *front.aosoa.AoSoAContext,
		attr_span front.aosoa.SpanU32,
		target AttrTarget
	) {
		if attr_span.len == 0 {
			return;
		}
		let mut seen_opt_inline = false;
		let mut seen_opt_noinline = false;
		for let mut i usize = 0; i < (attr_span.len cast usize); i += 1 {
			let a front.aosoa.AttrId = .{ raw = ctx.span_get(attr_span, i) };
			let name []u8 = ctx.attr_name(a);
			let loc = ctx.attr_loc(a);
			if !is_known(name) {
				report_invalid(diag, loc, "unknown attribute");
				continue;
			}
			if !matches_target(name, target) {
				report_invalid(diag, loc, "attribute is not valid on this declaration");
				continue;
			}
			let neg = ctx.attr_negated(a);
			let argc = ctx.attr_arg_count(a);
			if std.str.eq(name, "fn.abi") || std.str.eq(name, "mem.repr")
				|| std.str.eq(name, "mem.layout") {
				if neg {
					report_invalid(diag, loc, "attribute does not support negation");
				}
				continue;
			}
			if std.str.eq(name, "fn.tail") {
				if argc != 0 {
					report_invalid(diag, loc, "attribute does not take arguments");
				}
				continue;
			}
			if std.str.eq(name, "opt.inline") {
				if argc != 0 {
					report_invalid(diag, loc, "attribute does not take arguments");
				} else if neg {
					if seen_opt_inline {
						report_invalid(diag, loc, "cannot combine $opt.inline and $!opt.inline");
					}
					seen_opt_noinline = true;
				} else {
					if seen_opt_noinline {
						report_invalid(diag, loc, "cannot combine $opt.inline and $!opt.inline");
					}
					seen_opt_inline = true;
				}
				continue;
			}
			if std.str.eq(name, "link.name") {
				if neg {
					report_invalid(diag, loc, "$link.name does not support negation");
				} else if argc > 1 || (argc == 1 && !ctx.attr_arg_is_str(a, 0)) {
					report_invalid(
						diag,
						loc,
						"$link.name expects at most one string literal argument"
					);
				}
				continue;
			}
			if std.str.eq(name, "link.used") {
				if neg {
					report_invalid(diag, loc, "$link.used does not support negation");
				} else if argc != 0 {
					report_invalid(diag, loc, "$link.used does not take arguments");
				}
				continue;
			}
			if std.str.eq(name, "link.section") {
				if neg {
					report_invalid(diag, loc, "$link.section does not support negation");
				} else if argc != 1 || !ctx.attr_arg_is_str(a, 0)
					|| ctx.attr_arg(a, 0).len == 0 {
					report_invalid(
						diag,
						loc,
						"$link.section expects one non-empty string literal argument"
					);
				}
				continue;
			}
			if std.str.eq(name, "mem.align") {
				if neg {
					report_invalid(diag, loc, "$mem.align does not support negation");
				} else {
					let mut al u64 = 0;
					if argc != 1 || ctx.attr_arg_is_str(a, 0)
						|| !parse_u64_str(ctx.attr_arg(a, 0), &al)
						|| al == 0 || (al & (al - 1)) != 0 {
						report_invalid(
							diag,
							loc,
							"$mem.align expects a positive power-of-two integer argument"
						);
					}
				}
				continue;
			}
		}
	}

	/// Function attribute validators.
	pub mod fn_attr {
		/// Validates `$!rt.sanitize(...)` attributes on a function declaration.
		pub fn sanitize(
		diag *mut front.log.DiagState,
		ctx *front.aosoa.AoSoAContext,
		attrs front.aosoa.SpanU32
	) {
		if attrs.len == 0 {
			return;
		}
		let mut seen_addr = false;
		let mut seen_mem = false;
		let mut seen_thread = false;
		for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
			let a front.aosoa.AttrId = .{ raw = ctx.span_get(attrs, i) };
			if !std.str.eq(ctx.attr_name(a), "rt.sanitize") {
				continue;
			}
			if !ctx.attr_negated(a) {
				front.log.report(
					diag,
					front.log.Level.Error,
					ctx.attr_loc(a),
					"$rt.sanitize requires negation",
					front.log.DiagCode.InvalidAttribute
				);
				continue;
			}
			if ctx.attr_arg_count(a) != 1 || ctx.attr_arg_is_str(a, 0) {
				front.log.report(
					diag,
					front.log.Level.Error,
					ctx.attr_loc(a),
					"$!rt.sanitize expects one non-string selector: address, memory, or thread",
					front.log.DiagCode.InvalidAttribute
				);
				continue;
			}
			let sel []u8 = ctx.attr_arg(a, 0);
			if std.str.eq(sel, "address") {
				if seen_addr {
					front.log.report(
						diag,
						front.log.Level.Error,
						ctx.attr_loc(a),
						"$!rt.sanitize repeats sanitizer selector 'address'",
						front.log.DiagCode.InvalidAttribute
					);
				}
				seen_addr = true;
			} else if std.str.eq(sel, "memory") {
				if seen_mem {
					front.log.report(
						diag,
						front.log.Level.Error,
						ctx.attr_loc(a),
						"$!rt.sanitize repeats sanitizer selector 'memory'",
						front.log.DiagCode.InvalidAttribute
					);
				}
				seen_mem = true;
			} else if std.str.eq(sel, "thread") {
				if seen_thread {
					front.log.report(
						diag,
						front.log.Level.Error,
						ctx.attr_loc(a),
						"$!rt.sanitize repeats sanitizer selector 'thread'",
						front.log.DiagCode.InvalidAttribute
					);
				}
				seen_thread = true;
			} else {
				front.log.report(
					diag,
					front.log.Level.Error,
					ctx.attr_loc(a),
					"$!rt.sanitize selector must be 'address', 'memory', or 'thread'",
					front.log.DiagCode.InvalidAttribute
				);
			}
		}
	}

	/// Validates `$fn.naked` attribute usage on a function declaration.
		pub fn naked(
		diag *mut front.log.DiagState,
		ctx *front.aosoa.AoSoAContext,
		fn_d front.aosoa.FnDeclId,
		report_err bool
	) bool {
		if fn_d.is_null() {
			return false;
		}
		let attrs = ctx.fn_attrs(fn_d);
		if attrs.len == 0 {
			return false;
		}
		let mut has_naked = false;
		for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
			let a front.aosoa.AttrId = .{ raw = ctx.span_get(attrs, i) };
			if !std.str.eq(ctx.attr_name(a), "fn.naked") {
				continue;
			}
			if ctx.attr_negated(a) {
				if report_err {
					front.log.report(
						diag,
						front.log.Level.Error,
						ctx.attr_loc(a),
						"$fn.naked does not support negation",
						front.log.DiagCode.InvalidAttribute
					);
				}
				continue;
			}
			if ctx.attr_arg_count(a) > 0 {
				if report_err {
					front.log.report(
						diag,
						front.log.Level.Error,
						ctx.attr_loc(a),
						"$fn.naked does not take arguments",
						front.log.DiagCode.InvalidAttribute
					);
				}
				continue;
			}
			has_naked = true;
		}
		if has_naked && report_err {
			let floc = ctx.fn_loc(fn_d);
			if ctx.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.EXTERN) {
				front.log.report(
					diag,
					front.log.Level.Error,
					floc,
					"$fn.naked is not supported on extern functions",
					front.log.DiagCode.InvalidAttribute
				);
			}
			if ctx.fn_flag(fn_d, front.aosoa.decl_flag.fn_decl.MACRO) {
				front.log.report(
					diag,
					front.log.Level.Error,
					floc,
					"$fn.naked is not supported on macros",
					front.log.DiagCode.InvalidAttribute
				);
			}
			if attr.has(ctx, attrs, "opt.inline") {
				front.log.report(
					diag,
					front.log.Level.Error,
					floc,
					"naked functions cannot be inlined",
					front.log.DiagCode.InvalidAttribute
				);
			}
		}
		has_naked
		}
	}

	/// Validates that a `$fn.naked` function body only contains `asm` (no operands) and
	/// `unreachable`.
	pub fn naked_fn_body(
		diag *mut front.log.DiagState,
		ctx *front.aosoa.AoSoAContext,
		body front.aosoa.StmtId
	) {
		if body.is_null() {
			return;
		}
		match ctx.stmt_kind(body) {
			.Block => {
				let tail = ctx.stmt_tail_expr(body);
				if !tail.is_null() {
					front.log.report(
						diag,
						front.log.Level.Error,
						ctx.expr_loc(tail),
						"$fn.naked functions may only contain asm and unreachable statements",
						front.log.DiagCode.InvalidAttribute
					);
				}
				let stmts = ctx.stmt_body(body);
				for let mut i usize = 0; i < (stmts.len cast usize); i += 1 {
					naked_fn_body(diag, ctx, .{ raw = ctx.span_get(stmts, i) });
				}
			}
			.Asm => {
				if ctx.stmt_asm_inputs(body).len > 0 || ctx.stmt_asm_outputs(body).len > 0 {
					front.log.report(
						diag,
						front.log.Level.Error,
						ctx.stmt_loc(body),
						"$fn.naked functions do not support asm input or output operands",
						front.log.DiagCode.InvalidAttribute
					);
				}
			}
			.Unreachable => {}
			_ => {
				front.log.report(
					diag,
					front.log.Level.Error,
					ctx.stmt_loc(body),
					"$fn.naked functions may only contain asm and unreachable statements",
					front.log.DiagCode.InvalidAttribute
				);
			}
		}
	}
}

/// Struct layout sorting and finalization.
pub mod struct_layout {
	/// Sorts `$mem.repr(stella)` struct fields and validates `$mem.repr(c)` containment.
	/// Must run after all struct fields in all modules have been populated.
	pub fn sort(
		diag *mut front.log.DiagState,
		ctx *front.aosoa.AoSoAContext,
		st *mut middle.types.StType,
		ptr_bytes usize,
		loc front.log.SourceLoc
	) {
		if st.repr == middle.types.ReprKind.C {
			for let mut i usize = 0; i < st.fields.len; i += 1 {
				if is_ty.stella_repr_aggregate(st.fields.data[i]) {
					front.log.report(
						diag,
						front.log.Level.Error,
						loc,
						"$mem.repr(c) struct cannot contain $mem.repr(stella) field",
						front.log.DiagCode.InvalidAttribute
					);
				}
			}
		} else if st.repr == middle.types.ReprKind.Stella && !st.is_opaque && st.fields.len > 1 {
			// Stable insertion sort by descending field alignment
			for let mut i usize = 1; i < st.fields.len; i += 1 {
				let f_ty *mut middle.types.StType = st.fields.data[i];
				let f_name []u8 = st.field_names.data[i];
				let f_pub = st.field_is_pub.data[i];
				let f_al = middle.types.layout.align(f_ty, ptr_bytes);
				let mut j = i;
				for j > 0 {
					let prev_al usize = middle.types.layout.align(
						st.fields.data[j - 1],
						ptr_bytes
					);
					if prev_al >= f_al {
						break;
					}
					st.fields.data[j] = st.fields.data[j - 1];
					st.field_names.data[j] = st.field_names.data[j - 1];
					st.field_is_pub.data[j] = st.field_is_pub.data[j - 1];
					j -= 1;
				}
				st.fields.data[j] = f_ty;
				st.field_names.data[j] = f_name;
				st.field_is_pub.data[j] = f_pub;
			}
		}
	}

	/// Executes `finalize`.
	pub fn finalize(
		diag *mut front.log.DiagState,
		ctx *front.aosoa.AoSoAContext,
		st *mut middle.types.StType,
		attrs front.aosoa.SpanU32,
		ptr_bytes usize,
		loc front.log.SourceLoc
	) {
		attr.apply_repr(diag, ctx, attrs, st);
		sort(diag, ctx, st, ptr_bytes, loc);
		check_layout_attr(diag, ctx, attrs, st, ptr_bytes, loc);
	}
}

/// Executes `parse_u64_str`.
pub fn parse_u64_str(s []u8, out_v *mut u64) bool {
	if s.len == 0 {
		return false;
	}
	let mut val u64 = 0;
	for let mut j usize = 0; j < s.len; j += 1 {
		let c = s[j];
		if c < '0' || c > '9' {
			return false;
		}
		val = val * 10 + ((c - '0') cast u64);
	}
	*out_v = val;
	true
}

/// Semantic error reporting helpers.
pub mod report {
	/// Reports a name collision and locates the previous declaration in the same scope.
	pub fn duplicate(self *SemaContext, sym *middle.symbol.Symbol, message []u8) {
		let previous ?*mut middle.symbol.Symbol = self.scopes.lookup_current(sym.simple);
		let previous_loc front.log.SourceLoc = if previous != null && !previous.is_imported {
			previous.loc
		} else {
			front.log.SourceLoc.empty()
		};
		front.log.report.note(
			self.diag,
			.Error,
			sym.loc,
			message,
			.DuplicateDeclaration,
			if previous_loc.line > 0 { "previous declaration is here" } else { "" },
			previous_loc
		);
	}

	/// Reports the types involved in a failed assignment or conversion.
	pub mod mismatch {
		pub fn ty(
		self *SemaContext,
		span front.log.SourceSpan,
		context []u8,
		expected ?*mut middle.types.StType,
		actual ?*mut middle.types.StType,
		note []u8,
		note_loc front.log.SourceLoc
	) {
		front.log.report.error_span(
			self.diag,
			span,
			type_mismatch_message(self, context, expected, actual),
			.TypeMismatch,
			note,
			note_loc
		);
	}

	/// Reports a call argument mismatch and locates its parameter when available.
		pub fn argument(
		self *SemaContext,
		arg front.aosoa.ExprId,
		index usize,
		parameter_index usize,
		callee ?*middle.symbol.Symbol,
		expected ?*mut middle.types.StType,
		actual *mut middle.types.StType
	) {
		let a *front.aosoa.AoSoAContext = self.aosoa;
		let mut name []u8 = "";
		let mut param []u8 = "";
		let mut note []u8 = "";
		let mut loc = front.log.SourceLoc.empty();
		if callee != null {
			name = callee.simple;
			if callee.fn_decl.is_valid() {
				let params = a.fn_params(callee.fn_decl);
				if parameter_index < (params.len cast usize) {
					let pid front.aosoa.ParamId = .{ raw = a.span_get(params, parameter_index) };
					param = a.param_name(pid);
					note = "parameter declared here";
					loc = a.param_loc(pid);
				}
			}
		}
		let size = 64 + name.len + param.len;
		let buf *mut u8 = front.aosoa.arena_mem.alloc(&self.aosoa.arena, size);
		let mut pos usize = 0;
		put.buf.str(buf, &pos, size, "argument ");
		put.buf.u64(buf, &pos, size, (index + 1) cast u64);
		if name.len > 0 {
			put.buf.str(buf, &pos, size, " to `");
			put.buf.str(buf, &pos, size, name);
			put.buf.str(buf, &pos, size, "`");
		}
		if param.len > 0 {
			put.buf.str(buf, &pos, size, " for parameter `");
			put.buf.str(buf, &pos, size, param);
			put.buf.str(buf, &pos, size, "`");
		}
		let span = a.expr_span(arg);
		let message []u8 = type_mismatch_message(
			self,
			(buf cast [*]u8)[0..pos],
			expected,
			actual
		);
		let mut diag front.log.Diagnostic = front.log.Diagnostic.make(
			.Error,
			.TypeMismatch,
			message,
			span
		);
		let mut notes [2]front.log.RelatedNote;
		let mut note_count usize = 0;
		if note.len > 0 {
			notes[note_count] = front.log.RelatedNote.at(note, loc);
			note_count += 1;
		}
		let symbol_raw ?*opaque = a.expr_sema_sym(arg);
		if symbol_raw != null {
			let symbol = symbol_raw cast *middle.symbol.Symbol;
			if symbol.loc.line > 0 {
				notes[note_count] = front.log.RelatedNote.at(
					"argument value declared here",
					symbol.loc
				);
				note_count += 1;
			}
		}
		diag.related = notes[0..note_count];
		let mut edits [2]front.log.SourceEdit;
		let mut suggestions [1]front.log.Suggestion;
		if expected != null && is_ty.concrete_integer(expected) && is_ty.concrete_integer(actual) {
			let target []u8 = middle.types.format.in_arena(expected, &self.aosoa.arena);
			let suffix []u8 = ") cast ";
			let length = suffix.len + target.len;
			let text *mut u8 = front.aosoa.arena_mem.alloc(&self.aosoa.arena, length);
			let mut written usize = 0;
			put.buf.str(text, &written, length, suffix);
			put.buf.str(text, &written, length, target);
			edits[0] = .{ span = front.log.SourceSpan.at(span.start), replacement = "(" };
			edits[1] = .{
				span = front.log.SourceSpan.at(span.end),
				replacement = (text cast [*]u8)[0..written]
			};
			suggestions[0] = .{
				message = "convert explicitly if the value fits the parameter type",
				applicability = .MaybeIncorrect,
				edits = edits[0..2]
			};
			diag.suggestions = suggestions[0..1];
		}
		front.log.emit(self.diag, diag);
		}
	}

	/// Reports the argument count and locates each missing parameter declaration.
	pub fn call_arity(
		self *SemaContext,
		call front.aosoa.ExprId,
		callee ?*middle.symbol.Symbol,
		provided usize,
		required usize,
		parameter_offset usize,
		variadic bool
	) {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let name []u8 = if callee != null { callee.simple } else { "" };
		let capacity = 128 + name.len;
		let buf *mut u8 = front.aosoa.arena_mem.alloc(&a.arena, capacity);
		let mut size usize = 0;
		put.buf.str(buf, &size, capacity, "call");
		if name.len > 0 {
			put.buf.str(buf, &size, capacity, " to `");
			put.buf.str(buf, &size, capacity, name);
			put.buf.str(buf, &size, capacity, "`");
		}
		put.buf.str(buf, &size, capacity, " expects ");
		if variadic {
			put.buf.str(buf, &size, capacity, "at least ");
		}
		put.buf.u64(buf, &size, capacity, required cast u64);
		put.buf.str(buf, &size, capacity, if required == 1 { " argument" } else { " arguments" });
		put.buf.str(buf, &size, capacity, " but received ");
		put.buf.u64(buf, &size, capacity, provided cast u64);
		let mut diag front.log.Diagnostic = front.log.Diagnostic.make(
			.Error,
			.InvalidCall,
			(buf cast [*]u8)[0..size],
			a.expr_span(call)
		);
		let mut notes front.aosoa.ValList<front.log.RelatedNote> =
			front.aosoa.ValList<front.log.RelatedNote>.empty();
		if callee != null && callee.fn_decl.is_valid() {
			let params = a.fn_params(callee.fn_decl);
			let declared = params.len cast usize;
			for let mut i usize = provided; i < required
				&& i + parameter_offset < declared; i += 1 {
				let pid front.aosoa.ParamId = .{ raw = a.span_get(params, i + parameter_offset) };
				let _ = notes.push(
					&a.arena,
					front.log.RelatedNote.at(
						"missing argument for this parameter",
						a.param_loc(pid)
					)
				);
			}
			if notes.len == 0 {
				let _ = notes.push(
					&a.arena,
					front.log.RelatedNote.at("callee declared here", callee.loc)
				);
			}
		}
		if notes.len > 0 {
			diag.related = notes.data[0..notes.len];
		}
		front.log.emit(self.diag, diag);
	}
}

/// Formats a type mismatch with the expected and actual types.
pub fn type_mismatch_message(
	self *SemaContext,
	context []u8,
	expected ?*mut middle.types.StType,
	actual ?*mut middle.types.StType
) []u8 {
	let wanted []u8 = middle.types.format.in_arena(expected, &self.aosoa.arena);
	let found []u8 = middle.types.format.in_arena(actual, &self.aosoa.arena);
	let expected_prefix []u8 = ": expected `";
	let actual_prefix []u8 = "`, got `";
	let size usize = context.len + expected_prefix.len + wanted.len
		+ actual_prefix.len + found.len + 1;
	let message *mut u8 = front.aosoa.arena_mem.alloc(&self.aosoa.arena, size);
	let mut pos usize = 0;
	put.buf.str(message, &pos, size, context);
	put.buf.str(message, &pos, size, expected_prefix);
	put.buf.str(message, &pos, size, wanted);
	put.buf.str(message, &pos, size, actual_prefix);
	put.buf.str(message, &pos, size, found);
	put.buf.str(message, &pos, size, "`");
	(message cast [*]u8)[0..pos]
}

/// Buffer formatting helpers.
pub mod put {
	/// Executes `str_buf`.
	pub mod buf {
		pub fn str(buf *mut u8, pos *mut usize, cap usize, s []u8) {
		let b [*]mut u8 = buf cast [*]mut u8;
		for let mut i usize = 0; i < s.len && *pos < cap; i += 1 {
			b[*pos] = s.ptr[i];
			*pos += 1;
		}
	}

	/// Executes `u64_buf`.
		pub fn u64(buf *mut u8, pos *mut usize, cap usize, mut v u64) {
		let b [*]mut u8 = buf cast [*]mut u8;
		if v == 0 {
			if *pos < cap {
				b[*pos] = '0' cast u8;
				*pos += 1;
			}
			return;
		}
		let mut tmp [24]u8;
		let mut n usize = 0;
		for v > 0 {
			tmp[n] = ('0' cast u8) + ((v % 10) cast u8);
			n += 1;
			v /= 10;
		}
		for n > 0 && *pos < cap {
			n -= 1;
			b[*pos] = tmp[n];
			*pos += 1;
		}
	}
	}
}

/// Executes `check_layout_attr`.
pub fn check_layout_attr(
	diag *mut front.log.DiagState,
	ctx *front.aosoa.AoSoAContext,
	attrs front.aosoa.SpanU32,
	ty *mut middle.types.StType,
	ptr_bytes usize,
	loc front.log.SourceLoc
) {
	if attrs.len == 0 {
		return;
	}
	for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
		let a front.aosoa.AttrId = .{ raw = ctx.span_get(attrs, i) };
		if !ctx.attr_negated(a) && std.str.eq(ctx.attr_name(a), "mem.layout") {
			let mut exp_sz u64 = 0;
			let mut exp_al u64 = 0;
			if ctx.attr_arg_count(a) != 2 || ctx.attr_arg_is_str(a, 0) || ctx.attr_arg_is_str(a, 1)
				|| !parse_u64_str(ctx.attr_arg(a, 0), &exp_sz)
				|| !parse_u64_str(ctx.attr_arg(a, 1), &exp_al) {
				front.log.report(
					diag,
					front.log.Level.Error,
					ctx.attr_loc(a),
					"$mem.layout expects exactly two integer arguments: size and alignment",
					front.log.DiagCode.LayoutMismatch
				);
				continue;
			}
			let act_sz = middle.types.layout.size(ty, ptr_bytes) cast u64;
			let act_al = middle.types.layout.align(ty, ptr_bytes) cast u64;
			if act_sz != exp_sz || act_al != exp_al {
				let mut mb [256]u8;
				let mut mp usize = 0;
				put.buf.str(&mb[0], &mp, 256, "layout mismatch: ");
				if act_sz != exp_sz {
					put.buf.str(&mb[0], &mp, 256, "expected size ");
					put.buf.u64(&mb[0], &mp, 256, exp_sz);
					put.buf.str(&mb[0], &mp, 256, ", target ABI size is ");
					put.buf.u64(&mb[0], &mp, 256, act_sz);
					if act_al != exp_al {
						put.buf.str(&mb[0], &mp, 256, "; ");
					}
				}
				if act_al != exp_al {
					put.buf.str(&mb[0], &mp, 256, "expected alignment ");
					put.buf.u64(&mb[0], &mp, 256, exp_al);
					put.buf.str(&mb[0], &mp, 256, ", target ABI alignment is ");
					put.buf.u64(&mb[0], &mp, 256, act_al);
				}
				front.log.report(
					diag,
					front.log.Level.Error,
					loc,
					mb[0..mp],
					front.log.DiagCode.LayoutMismatch
				);
			}
		}
	}
}

/// Executes `extract_member_chain`.
pub fn extract_member_chain(
	ctx *mut front.aosoa.AoSoAContext,
	e front.aosoa.ExprId,
	out *mut front.aosoa.ValList<[]u8>
) bool {
	if e.is_null() {
		return false;
	}
	if ctx.expr_kind(e) == front.aosoa.ExprKind.Ident {
		let path = ctx.expr_path(e);
		if path.len > 0 {
			for let mut i usize = 0; i < (path.len cast usize); i += 1 {
				let _ = out.push(&ctx.arena, ctx.str(.{ raw = ctx.span_get(path, i) }));
			}
			return true;
		}
	}
	if ctx.expr_kind(e) == front.aosoa.ExprKind.Member {
		if extract_member_chain(ctx, ctx.expr_lhs(e), out) {
			let _ = out.push(&ctx.arena, ctx.expr_member(e));
			return true;
		}
	}
	false
}
