mod front.aosoa;
import "front/log.sl";
import "front/token.sl";

/// Enumerates all expression node kinds.
pub enum ExprKind u8 {
	IntLit,
	FloatLit,
	StringLit,
	CharLit,
	BoolLit,
	NullLit,
	Ident,
	EnumMember,
	VariantInit,
	FlagRef,
	Unary,
	Binary,
	Assign,
	If,
	Match,
	Call,
	Member,
	TupleIndex,
	Index,
	Slice,
	TypeValue,
	StructLit,
	TupleLit,
	ArrayLit,
	Cast,
	Mutcast,
	AddrOf,
	Deref,
	Sizeof,
	Alignof,
	Bitsof,
	Offsetof,
	VaStart,
	VaCopy,
	VaEnd,
	VaArg,
	VariadicSplice,
	Block,
	SrcFile,
	SrcLine,
	SrcFn,
	SrcColumn,
	SrcEmbed,
	Stringify,
	DiagWarn,
	DiagErr,
	NameOfType,
	NameOfTag,
	LenOf,
	ModEntry,
	ModDecl,
	FnParams,
	FnRet,
	RtTrap,
	AtomicLoad,
	AtomicStore,
	AtomicSwap,
	AtomicCas,
	AtomicCasWeak,
	AtomicFetchAdd,
	AtomicFetchSub,
	AtomicFetchAnd,
	AtomicFetchOr,
	AtomicFetchXor,
	AtomicFence
}

/// Memory ordering for `@atomic.*` built-in operations.
pub enum AtomicOrdering u8 {
	Unspecified = 0,
	Relaxed = 1,
	Acquire = 2,
	Release = 3,
	AcqRel = 4,
	SeqCst = 5,
	Invalid = 6
}

/// Bitflags for expression node properties.
pub mod expr_flag {
	/// `PARENTHESIZED` constant.
	pub const let PARENTHESIZED u32 = 1 << 0;
	/// `FLT_LOSSY_OK` constant.
	pub const let FLT_LOSSY_OK u32 = 1 << 1;
	/// `PROVEN_SAFE` constant.
	pub const let PROVEN_SAFE u32 = 1 << 8;

	/// Static bounds-analysis proof flags.
	pub mod is_proven {
		/// Marks an expression proven non-negative by static bounds analysis.
		pub const let NONNEG u32 = 1 << 12;
		/// Marks a division or right-shift proven exact (no remainder / shifted-out 1 bits).
		pub const let EXACT u32 = 1 << 13;
		/// Marks a comparison proven statically `true` by bounds/octagon analysis.
		pub const let TRUE u32 = 1 << 14;
		/// Marks a comparison proven statically `false` by bounds/octagon analysis.
		pub const let FALSE u32 = 1 << 15;
		/// Marks a bitwise expression proven statically `0` by KnownBits analysis.
		pub const let ZERO u32 = 1 << 16;
		/// Marks a bitwise `&` or `|` expression proven equal to its LHS by KnownBits.
		pub const let LHS_IDENTITY u32 = 1 << 17;
	}
	/// Indicates that a source define is enabled.
	pub const let DEFINED u32 = 1 << 10;
	/// Marks a resolved length available to constant evaluation.
	pub const let CONSTANT_LENGTH u32 = 1 << 11;

	/// Expression kind flags.
	pub mod is_kind {
		/// `CSTRING` constant.
		pub const let CSTRING u32 = 1 << 2;
		/// `BIT_RANGE` constant.
		pub const let BIT_RANGE u32 = 1 << 3;
		/// `BITCAST` constant.
		pub const let BITCAST u32 = 1 << 4;
		/// `COMPOUND_ASSIGN` constant.
		pub const let COMPOUND_ASSIGN u32 = 1 << 5;
		/// `STRUCT_VARIANT` constant.
		pub const let STRUCT_VARIANT u32 = 1 << 6;
	}

	/// Call-kind flags.
	pub mod is_call {
		/// `METHOD` constant.
		pub const let METHOD u32 = 1 << 7;
		/// `MACRO` constant.
		pub const let MACRO u32 = 1 << 9;
	}
}

/// 64-lane AoSoA chunk for expression nodes.
pub struct ExprChunk {
	/// Expression kind tag.
	pub kind [64]ExprKind,
	/// Packed boolean flags (`EXPR_FLAG_*`).
	pub flags [64]u32,
	/// Binary/assign operator (`front.token.Op`).
	pub op [64]front.token.Op,
	/// Operator variant (`Normal`, `Wrap`, `Sat`).
	pub op_variant [64]front.token.OpVariant,
	/// Source location of the expression.
	pub loc [64]front.log.SourceLoc,
	/// Start and exclusive end coordinates of the full parsed expression.
	pub range [64][4]i32,
	/// Primary normalized payload (`ExprId`, `StmtId`, `TypeRefId`, `StrId`, or span start).
	pub lhs [64]u32,
	/// Secondary normalized payload (`ExprId`, `TypeRefId`, `StrId`, or span len).
	pub rhs [64]u32,
	/// Index into `U32Pool` or `U64Pool` for overflow/extra variant data.
	pub extra [64]u32,
	/// Semantic type pointer (`*mut middle.types.StType` erased as `*void`).
	pub sema_ty [64]?*opaque,
	/// Semantic symbol pointer (`*mut middle.symbol.Symbol` erased as `*void`).
	pub sema_sym [64]?*opaque,
	/// Checked body of a macro call at this call site.
	pub macro_body [64]StmtId,
	/// Resolved zero-based index within a macro variadic pack.
	pub variadic_index [64]usize,
	/// Start index in `u32_pool` for materialized default arguments on a `.Call`.
	pub default_args_start [64]u32,
	/// Length in `u32_pool` for materialized default arguments on a `.Call`.
	pub default_args_len [64]u32
}
