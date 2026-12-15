mod front.parser;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "std/collections.sl";
import "std/mem.sl";
import "std/str.sl";

/// Recursive-descent parser state over a token vector.
pub struct Parser {
	/// AoSoA node store.
	pub aosoa *mut front.aosoa.AoSoAContext,
	/// Diagnostic state.
	pub diag *mut front.log.DiagState,
	/// Token stream produced by the lexer.
	pub toks *std.collections.Vector<front.token.Token, std.mem.page.Allocator>,
	/// Current cursor index in `toks`.
	pub idx usize,
	/// Source file path used for diagnostics and module metadata.
	pub fname []u8,
	/// Whether a non-import top-level declaration has been seen.
	pub seen_non_import bool,
	/// Whether the parser is currently inside a generic argument list.
	pub parsing_generic_arg bool,
	/// Nesting depth of generic argument lists.
	pub generic_arg_nesting u32,
	/// True when a `>>` token was split to close an inner generic list and one `>` remains.
	pub pending_gt bool,
	/// Whether struct literal syntax is currently allowed.
	pub allow_struct_init bool,
	/// Whether the parser is currently inside a `match` pattern.
	pub in_match_pattern bool,
	/// Whether body control flow inherits compile-time expansion.
	pub expand_body bool,
	/// Whether module conditionals inherit compile-time expansion.
	pub expand_module bool,
	/// Callback for parsing a block statement.
	pub parse_block_fn fn(*mut Self) front.aosoa.StmtId,
	/// Callback for parsing a general statement.
	pub parse_stmt_fn fn(*mut Self) front.aosoa.StmtId
}

fn dummy_parse_block(_p *mut Parser) front.aosoa.StmtId {
	front.aosoa.null_id.STMT
}

impl Parser {
	/// Initializes a `Parser` over `toks` for `fname`.
	pub fn init(
		toks *std.collections.Vector<front.token.Token, std.mem.page.Allocator>,
		fname []u8,
		aosoa *mut front.aosoa.AoSoAContext,
		diag *mut front.log.DiagState
	) Parser {
		.{
			aosoa = aosoa,
			diag = diag,
			toks = toks,
			idx = 0,
			fname = fname,
			seen_non_import = false,
			parsing_generic_arg = false,
			generic_arg_nesting = 0,
			pending_gt = false,
			allow_struct_init = true,
			in_match_pattern = false,
			expand_body = false,
			expand_module = false,
			parse_block_fn = dummy_parse_block,
			parse_stmt_fn = dummy_parse_block
		}
	}
}

/// Token classification helpers.
pub mod is_tok {
	/// Returns true if `k` can appear as an attribute identifier name.
	$fn.pure
	pub fn attr_name(k front.token.TokenKind) bool {
		match k {
			.Ident | .KwTrue | .KwFalse | .KwNull | .KwMod | .KwImport | .KwPub
				| .KwExport | .KwExtern | .KwFn | .KwLet | .KwMut | .KwConst | .KwStruct
				| .KwUnion | .KwType | .KwEnum | .KwIf | .KwElse | .KwFor | .KwReturn | .KwYield
				| .KwBreak | .KwContinue | .KwDefer | .KwMatch | .KwAsm | .KwVolatile
				| .KwCast | .KwBitcast | .KwMutcast => true,
			_ => false
		}
	}

	/// Returns true if `e` is a built-in module member access (e.g., `@of.size`).
	pub fn builtin_member(
		ctx *front.aosoa.AoSoAContext,
		e front.aosoa.ExprId,
		mod_out *mut []u8,
		mem_out *mut []u8
	) bool {
		if e.is_null() || ctx.expr_kind(e) != .Member {
			return false;
		}
		let lhs = ctx.expr_lhs(e);
		if lhs.is_null() {
			return false;
		}
		if ctx.expr_kind(lhs) == .Member {
			let sub []u8 = ctx.expr_member(lhs);
			let is_of_sub bool = std.str.eq(sub, "name") || std.str.eq(sub, "mod")
				|| std.str.eq(sub, "fn");
			if !is_of_sub {
				return false;
			}
			let base = ctx.expr_lhs(lhs);
			if base.is_null() || ctx.expr_kind(base) != .Ident {
				return false;
			}
			let bpath = ctx.expr_path(base);
			if bpath.len == 1 && std.str.eq(ctx.str(.{ raw = ctx.span_get(bpath, 0) }), "@of") {
				*mod_out = if std.str.eq(sub, "name") {
					"@of.name"
				} else if std.str.eq(sub, "mod") {
					"@of.mod"
				} else {
					"@of.fn"
				};
				*mem_out = ctx.expr_member(e);
				return true;
			}
			return false;
		}
		if ctx.expr_kind(lhs) != .Ident {
			return false;
		}
		let path = ctx.expr_path(lhs);
		if path.len != 1 {
			return false;
		}
		let m []u8 = ctx.str(.{ raw = ctx.span_get(path, 0) });
		if std.str.eq(m, "@of") || std.str.eq(m, "@va") || std.str.eq(m, "@src")
			|| std.str.eq(m, "@syn") || std.str.eq(m, "@diag") || std.str.eq(m, "@rt")
			|| std.str.eq(m, "@atomic") {
			*mod_out = m;
			*mem_out = ctx.expr_member(e);
			return true;
		}
		false
	}
}

/// Allocates a binary expression node combining `lhs` and `rhs` with `op_tok`.
pub fn make_binary(
	ctx *mut front.aosoa.AoSoAContext,
	op_tok front.token.Token,
	lhs front.aosoa.ExprId,
	rhs front.aosoa.ExprId
) front.aosoa.ExprId {
	let e = ctx.alloc_expr(.Binary, op_tok.loc);
	ctx.set_expr_op(e, op_tok.op);
	ctx.set_expr_op_variant(e, op_tok.variant);
	ctx.set_expr_lhs(e, lhs);
	ctx.set_expr_rhs(e, rhs);
	e
}
