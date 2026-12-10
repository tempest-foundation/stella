mod front.aosoa;
import "front/log.sl";

/// Parameter and variable modifier flags.
pub mod attr_flag {
	/// Bitflags for function parameter attributes.
	pub mod param {
		/// `COMPTIME` constant.
		pub const let COMPTIME u8 = 1 << 0;
		/// `MUTABLE` constant.
		pub const let MUTABLE u8 = 1 << 1;
	}

	/// Bitflags for variable declaration modifiers.
	pub mod var {
		/// `CONST` constant.
		pub const let CONST u8 = 1 << 0;
		/// `MUTABLE` constant.
		pub const let MUTABLE u8 = 1 << 1;
		/// `STATIC` constant.
		pub const let STATIC u8 = 1 << 2;
		/// `THREAD_LOCAL` constant.
		pub const let THREAD_LOCAL u8 = 1 << 3;
	}
}

/// 64-lane AoSoA chunk for `Param` nodes.
pub struct ParamChunk {
	pub name [64]StrId,
	pub ty [64]TypeRefId,
	pub flags [64]u8,
	pub loc [64]front.log.SourceLoc,
	pub attrs_start [64]u32,
	pub attrs_len [64]u32,
	pub attrs_loc [64]front.log.SourceLoc,
	pub default_expr [64]ExprId
}

/// 64-lane AoSoA chunk for `VarDeclInfo` nodes.
pub struct VarDeclInfoChunk {
	pub name [64]StrId,
	pub ty [64]TypeRefId,
	pub init [64]ExprId,
	pub flags [64]u8,
	pub loc [64]front.log.SourceLoc,
	pub attrs_start [64]u32,
	pub attrs_len [64]u32,
	pub attrs_loc [64]front.log.SourceLoc,
	pub inferred_ty [64]?*opaque,
	pub pattern [64]TuplePatternId
}

/// 64-lane AoSoA chunk for `TuplePattern` nodes.
pub struct TuplePatternChunk {
	/// Pattern kind tag.
	pub kind [64]TuplePatternKind,
	/// Binding identifier when `kind == .Binding`.
	pub name [64]StrId,
	/// Whether the binding is mutable.
	pub is_mut [64]bool,
	/// Source location of the pattern node.
	pub loc [64]front.log.SourceLoc,
	/// Start index in `U32Pool` for child patterns.
	pub children_start [64]u32,
	/// Number of child patterns.
	pub children_len [64]u32,
	/// Resolved symbol pointer populated by semantic analysis.
	pub sema_sym [64]?*opaque
}

/// 64-lane AoSoA chunk for `MatchArm` nodes.
pub struct MatchArmChunk {
	pub patterns_start [64]u32,
	pub patterns_len [64]u32,
	pub body [64]StmtId,
	pub loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `MatchPattern` nodes.
pub struct MatchPatternChunk {
	pub kind [64]MatchPatternKind,
	pub is_struct_pattern [64]bool,
	pub expr [64]ExprId,
	pub bindings_start [64]u32,
	pub bindings_len [64]u32,
	pub loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `MatchBinding` nodes.
pub struct MatchBindingChunk {
	pub name [64]StrId,
	pub field_name [64]StrId,
	pub is_mut [64]bool,
	pub loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `EnumMember` nodes.
pub struct EnumMemberChunk {
	pub name [64]StrId,
	pub payload_kind [64]EnumPayloadKind,
	pub payload_fields_start [64]u32,
	pub payload_fields_len [64]u32,
	pub value [64]ExprId,
	pub loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `EnumVariantField` nodes.
pub struct EnumVariantFieldChunk {
	pub name [64]StrId,
	pub ty [64]TypeRefId,
	pub loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `Attribute` nodes.
pub struct AttributeChunk {
	pub name [64]StrId,
	pub negated [64]bool,
	pub args_start [64]u32,
	pub arg_is_string_start [64]u32,
	pub args_len [64]u32,
	pub loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `GenericArg` nodes.
pub struct GenericArgChunk {
	pub kind [64]GenericArgKind,
	pub ty [64]TypeRefId,
	pub value [64]ExprId,
	pub loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `GenericParam` nodes.
pub struct GenericParamChunk {
	pub kind [64]GenericParamKind,
	pub name [64]StrId,
	pub const_type [64]TypeRefId,
	pub type_set_start [64]u32,
	pub type_set_len [64]u32,
	pub trait_bounds_start [64]u32,
	pub trait_bounds_len [64]u32,
	pub loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `TypeSetMember` nodes.
pub struct TypeSetMemberChunk {
	pub kind [64]TypeSetMemberKind,
	pub name [64]StrId,
	pub loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `AsmOperand` nodes.
pub struct AsmOperandChunk {
	pub constraint [64]StrId,
	pub operand [64]ExprId,
	pub is_clobber [64]bool
}

/// 64-lane AoSoA chunk for `ConditionalArm` nodes.
pub struct ConditionalArmChunk {
	pub cond [64]ExprId,
	pub body_start [64]u32,
	pub body_len [64]u32,
	pub loc [64]front.log.SourceLoc
}
