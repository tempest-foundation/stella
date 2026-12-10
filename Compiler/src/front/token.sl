mod front.token;
import "front/log.sl";
import "std/mem.sl";

/// Binary operators supported by the lexer and AST.
pub enum Op u8 {
	// Arithmetic
	Add,
	Sub,
	Mul,
	Div,
	Mod,
	// Bitwise
	BitAnd,
	BitOr,
	BitXor,
	Shl,
	Shr,
	// Comparison
	Eq,
	Ne,
	Lt,
	Le,
	Gt,
	Ge,
	// Logical
	LogicalAnd,
	LogicalOr
}

/// Overflow semantics modifier for arithmetic operators.
pub enum OpVariant u8 {
	Normal,
	Wrap,
	Sat
}

/// Helper functions for `Op` values.
pub mod op {
	/// Returns the source text representation of `o` with `variant`.
	$fn.pure
	pub fn text(o Op, variant OpVariant) []u8 {
		match o {
			.Add => {
				match variant {
					.Wrap => "+%",
					.Sat => "+|",
					.Normal => "+"
				}
			}
			.Sub => {
				match variant {
					.Wrap => "-%",
					.Sat => "-|",
					.Normal => "-"
				}
			}
			.Mul => {
				match variant {
					.Wrap => "*%",
					.Sat => "*|",
					.Normal => "*"
				}
			}
			.Div => "/",
			.Mod => "%",
			.BitAnd => "&",
			.BitOr => "|",
			.BitXor => "^",
			.Shl => "<<",
			.Shr => ">>",
			.Eq => "==",
			.Ne => "!=",
			.Lt => "<",
			.Le => "<=",
			.Gt => ">",
			.Ge => ">=",
			.LogicalAnd => "&&",
			.LogicalOr => "||"
		}
	}
}

/// Lexical token kind.
pub enum TokenKind u8 {
	// Special
	Eof,
	Unknown,

	// Literals
	IntLit,
	FloatLit,
	StringLit,
	CharLit,

	// Identifiers / compile-time flags
	Ident,
	FlagRef,
	BuiltinModuleRef,

	// Constants
	KwTrue,
	KwFalse,
	KwNull,

	// Declaration keywords
	KwMod,
	KwImport,
	KwPub,
	KwExport,
	KwExtern,
	KwFn,
	KwMacro,
	KwLet,
	KwMut,
	KwConst,
	KwThreadLocal,
	KwStatic,
	KwStruct,
	KwUnion,
	KwType,
	KwOpaque,
	KwEnum,
	KwTrait,
	KwImpl,
	KwSelf,

	// Control flow keywords
	KwIf,
	KwElse,
	KwFor,
	KwReturn,
	KwYield,
	KwUnreachable,
	KwBreak,
	KwContinue,
	KwDefer,
	KwMatch,

	// Inline asm
	KwAsm,
	KwVolatile,

	// Cast operators
	KwCast,
	KwBitcast,
	KwMutcast,

	// Punctuation
	LParen,
	RParen,
	LBrace,
	RBrace,
	LBracket,
	RBracket,
	Comma,
	Semicolon,
	Colon,
	Dot,
	Tilde,
	Bang,
	Operator,
	Assign,
	Arrow,
	FatArrow,
	DotDot,
	DotDotDot,
	Dollar,
	Question
}

/// Single lexical token produced by the lexer.
pub struct Token {
	/// Kind of this token.
	pub kind TokenKind,
	/// Binary operator when `kind == .Operator`.
	pub op Op,
	/// Arithmetic overflow variant for `op`.
	pub variant OpVariant,
	/// Whether this operator token is a compound assignment (e.g., `+=`).
	pub compound_assignment bool,
	/// Whether a string literal had the `c"..."` prefix.
	pub is_cstring bool,
	/// Whether `text` is heap-allocated and owned by this token.
	pub owns_text bool,
	/// Source location where this token begins.
	pub loc front.log.SourceLoc,
	/// Raw or unescaped lexeme bytes.
	pub text []u8,
	/// Parsed integer value for `IntLit` tokens.
	pub int_val u64,
	/// Parsed floating-point value for `FloatLit` tokens.
	pub flt_val f64,
	/// Parsed Unicode code point for `CharLit` tokens.
	pub char_val u32,
	/// Exclusive end line for a multiline token, or zero for a single-line token.
	pub end_line i32,
	/// Exclusive end column for a multiline token.
	pub end_column i32
}

impl Token {
	/// Creates a default-initialized token of `kind` at `loc`.
	pub fn new(kind TokenKind, loc front.log.SourceLoc) Token {
		.{
			kind = kind,
			op = .Add,
			variant = .Normal,
			compound_assignment = false,
			is_cstring = false,
			owns_text = false,
			loc = loc,
			text = "",
			int_val = 0,
			flt_val = 0.0,
			char_val = 0,
			end_line = 0,
			end_column = 0
		}
	}
	/// Returns the token's half-open source range.
	pub fn span(self *Token) front.log.SourceSpan {
		if self.kind == .Eof {
			return front.log.SourceSpan.at(self.loc);
		}
		let mut range = front.log.SourceSpan.from_loc(self.loc);
		if self.end_line > 0 {
			range.end.line = self.end_line;
			range.end.column = self.end_column;
		}
		range
	}
}

/// Helper functions for `TokenKind` values.
pub mod kind {
	/// Returns true if `k` represents a language keyword.
	$fn.pure
	pub fn is_keyword(k TokenKind) bool {
		let v = k cast u8;
		v >= (TokenKind.KwTrue cast u8) && v <= (TokenKind.KwMutcast cast u8)
	}

	/// Returns the human-readable name of `k`.
	$fn.pure
	pub fn name(k TokenKind) []u8 {
		match k {
			.Eof => "eof",
			.Unknown => "unknown",
			.IntLit => "int",
			.FloatLit => "float",
			.StringLit => "string",
			.CharLit => "char",
			.Ident => "ident",
			.FlagRef => "flag-ref",
			.BuiltinModuleRef => "builtin-module",
			.KwTrue => "true",
			.KwFalse => "false",
			.KwNull => "null",
			.KwMod => "mod",
			.KwImport => "import",
			.KwPub => "pub",
			.KwExport => "export",
			.KwExtern => "extern",
			.KwFn => "fn",
			.KwMacro => "macro",
			.KwLet => "let",
			.KwMut => "mut",
			.KwConst => "const",
			.KwThreadLocal => "thread_local",
			.KwStatic => "static",
			.KwStruct => "struct",
			.KwUnion => "union",
			.KwType => "type",
			.KwOpaque => "opaque",
			.KwEnum => "enum",
			.KwTrait => "trait",
			.KwImpl => "impl",
			.KwSelf => "Self",
			.KwIf => "if",
			.KwElse => "else",
			.KwFor => "for",
			.KwReturn => "return",
			.KwYield => "yield",
			.KwUnreachable => "unreachable",
			.KwBreak => "break",
			.KwContinue => "continue",
			.KwDefer => "defer",
			.KwMatch => "match",
			.KwAsm => "asm",
			.KwVolatile => "volatile",
			.KwCast => "cast",
			.KwBitcast => "bitcast",
			.KwMutcast => "mutcast",
			.LParen => "(",
			.RParen => ")",
			.LBrace => "{",
			.RBrace => "}",
			.LBracket => "[",
			.RBracket => "]",
			.Comma => ",",
			.Semicolon => ";",
			.Colon => ":",
			.Dot => ".",
			.Tilde => "~",
			.Bang => "!",
			.Operator => "operator",
			.Assign => "=",
			.Arrow => "->",
			.FatArrow => "=>",
			.DotDot => "..",
			.DotDotDot => "...",
			.Dollar => "$",
			.Question => "?"
		}
	}
}

let mut g_page_allocator std.mem.page.Allocator;

/// Returns the shared `PageAllocator` instance used by token vectors.
pub fn page_allocator() *mut std.mem.page.Allocator {
	&g_page_allocator
}
