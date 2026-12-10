mod front.aosoa;
import "front/log.sl";

/// Enumerates all statement node kinds.
pub enum StmtKind u8 {
	Block,
	ExprStmt,
	VarDecl,
	ConstDecl,
	If,
	For,
	Match,
	Return,
	Yield,
	Unreachable,
	Break,
	Continue,
	Defer,
	Asm,
	Import
}

/// Enumerates `TuplePatternKind` variants.
pub enum TuplePatternKind u8 {
	Binding,
	Wildcard,
	Tuple
}

/// Enumerates `MatchPatternKind` variants.
pub enum MatchPatternKind u8 {
	Wildcard,
	Value,
	Variant
}

/// Bitflags for statement node properties.
pub mod stmt_flag {
	/// `ASM_VOLATILE` constant.
	pub const let ASM_VOLATILE u8 = 1 << 0;
	/// Marks control flow selected or expanded during semantic checking.
	pub const let EXPAND u8 = 1 << 1;

	/// Dead-branch pruning flags.
	pub mod prune {
		/// Marks an `if` statement whose `then` branch is statically unreachable.
		pub const let THEN u8 = 1 << 2;
		/// Marks an `if` statement whose `else` branch is statically unreachable.
		pub const let ELSE u8 = 1 << 3;
		/// Marks a `match` arm body that is statically unreachable.
		pub const let SELF u8 = 1 << 4;
	}
}

/// 64-lane AoSoA chunk for statement nodes.
pub struct StmtChunk {
	/// Statement kind tag.
	pub kind [64]StmtKind,
	/// Packed boolean flags (`STMT_FLAG_*`).
	pub flags [64]u8,
	/// Source location of the statement.
	pub loc [64]front.log.SourceLoc,
	/// Primary normalized payload (`ExprId`, `StmtId`, `StrId`, or span start).
	pub a [64]u32,
	/// Secondary normalized payload (`StmtId`, `ExprId`, or span len).
	pub b [64]u32,
	/// Index into `U32Pool` or third payload (`StmtId` else_block, `ExprId` tail_expr, etc.).
	pub extra [64]u32,
	/// Selected branch or generated iteration blocks after checking.
	pub expansion [64]StmtId
}
