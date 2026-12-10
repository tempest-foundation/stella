mod front.aosoa;

/// Represents a contiguous `[start .. start + len)` range in `U32Pool`.
pub struct SpanU32 {
	/// Starting index in `U32Pool`.
	pub start u32,
	/// Number of elements in the span.
	pub len u32
}

/// Empty `SpanU32` sentinel.
pub const let EMPTY_SPAN SpanU32 = .{ start = 0, len = 0 };

impl SpanU32 {
	/// Returns true if the span has zero length.
	$fn.pure
	pub fn is_empty(self Self) bool {
		self.len == 0
	}
}

/// Handle to a string slice interned in `StrPool` (`0` = empty/null).
pub struct StrId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl StrId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to an expression node in `ExprTable` (`0` = null).
pub struct ExprId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl ExprId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a statement node in `StmtTable` (`0` = null).
pub struct StmtId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl StmtId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a type reference node in `TypeRefTable` (`0` = null).
pub struct TypeRefId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl TypeRefId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a top-level declaration in `TopDeclTable` (`0` = null).
pub struct TopDeclId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl TopDeclId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a module declaration in `ModDeclTable` (`0` = null).
pub struct ModDeclId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl ModDeclId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a function declaration in `FnDeclTable` (`0` = null).
pub struct FnDeclId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl FnDeclId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a struct declaration in `StructDeclTable` (`0` = null).
pub struct StructDeclId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl StructDeclId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a union declaration in `UnionDeclTable` (`0` = null).
pub struct UnionDeclId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl UnionDeclId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a type-binding declaration in `TypeBindingDeclTable` (`0` = null).
pub struct TypeBindingDeclId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl TypeBindingDeclId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a global variable/constant declaration in `GlobalDeclTable` (`0` = null).
pub struct GlobalDeclId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl GlobalDeclId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to an import declaration in `ImportDeclTable` (`0` = null).
pub struct ImportDeclId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl ImportDeclId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to an enum declaration in `EnumDeclTable` (`0` = null).
pub struct EnumDeclId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl EnumDeclId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a conditional declaration in `ConditionalDeclTable` (`0` = null).
pub struct ConditionalDeclId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl ConditionalDeclId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a trait declaration in `TraitDeclTable` (`0` = null).
pub struct TraitDeclId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl TraitDeclId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to an impl declaration in `ImplDeclTable` (`0` = null).
pub struct ImplDeclId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl ImplDeclId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a function parameter in `ParamTable` (`0` = null).
pub struct ParamId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl ParamId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a local variable declaration info in `VarDeclInfoTable` (`0` = null).
pub struct VarDeclId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl VarDeclId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a tuple destructuring pattern node (`0` = null).
pub struct TuplePatternId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl TuplePatternId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a match arm in `MatchArmTable` (`0` = null).
pub struct MatchArmId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl MatchArmId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a match pattern in `MatchPatternTable` (`0` = null).
pub struct MatchPatternId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl MatchPatternId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a match binding in `MatchBindingTable` (`0` = null).
pub struct MatchBindingId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl MatchBindingId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to an enum member in `EnumMemberTable` (`0` = null).
pub struct EnumMemberId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl EnumMemberId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to an enum variant field in `EnumVariantFieldTable` (`0` = null).
pub struct EnumVariantFieldId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl EnumVariantFieldId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to an attribute in `AttributeTable` (`0` = null).
pub struct AttrId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl AttrId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a generic argument in `GenericArgTable` (`0` = null).
pub struct GenericArgId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl GenericArgId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a generic parameter in `GenericParamTable` (`0` = null).
pub struct GenericParamId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl GenericParamId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a type-set member in `TypeSetMemberTable` (`0` = null).
pub struct TypeSetMemberId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl TypeSetMemberId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to an inline-assembly operand in `AsmOperandTable` (`0` = null).
pub struct AsmOperandId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl AsmOperandId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Handle to a conditional compilation arm in `ConditionalArmTable` (`0` = null).
pub struct CondArmId {
	/// Raw 32-bit table index.
	pub raw u32
}

impl CondArmId {
	/// Returns true if this handle is the null sentinel.
	$fn.pure
	pub fn is_null(self Self) bool {
		self.raw == 0
	}

	/// Returns true if this handle refers to a valid node.
	$fn.pure
	pub fn is_valid(self Self) bool {
		self.raw != 0
	}

	/// Returns true if both handles refer to the same slot.
	$fn.pure
	pub fn eq(self Self, other Self) bool {
		self.raw == other.raw
	}
}

/// Null-sentinel handle constants for every AoSoA node table.
pub mod null_id {
	/// `STR` constant.
	pub const let STR StrId = .{ raw = 0 };
	/// `EXPR` constant.
	pub const let EXPR ExprId = .{ raw = 0 };
	/// `STMT` constant.
	pub const let STMT StmtId = .{ raw = 0 };
	/// `TYPEREF` constant.
	pub const let TYPEREF TypeRefId = .{ raw = 0 };
	/// `PARAM` constant.
	pub const let PARAM ParamId = .{ raw = 0 };
	/// `ENUM_VARIANT_FIELD` constant.
	pub const let ENUM_VARIANT_FIELD EnumVariantFieldId = .{ raw = 0 };
	/// `MATCH_BINDING` constant.
	pub const let MATCH_BINDING MatchBindingId = .{ raw = 0 };
	/// `ATTR` constant.
	pub const let ATTR AttrId = .{ raw = 0 };
	/// `ASM_OPERAND` constant.
	pub const let ASM_OPERAND AsmOperandId = .{ raw = 0 };

	/// Null declaration IDs.
	pub mod decl {
		/// `TOP` constant.
		pub const let TOP TopDeclId = .{ raw = 0 };
		/// `MOD` constant.
		pub const let MOD ModDeclId = .{ raw = 0 };
		/// `FN` constant.
		pub const let FN FnDeclId = .{ raw = 0 };
		/// `STRUCT` constant.
		pub const let STRUCT StructDeclId = .{ raw = 0 };
		/// `UNION` constant.
		pub const let UNION UnionDeclId = .{ raw = 0 };
		/// `TYPE_BINDING` constant.
		pub const let TYPE_BINDING TypeBindingDeclId = .{ raw = 0 };
		/// `GLOBAL` constant.
		pub const let GLOBAL GlobalDeclId = .{ raw = 0 };
		/// `IMPORT` constant.
		pub const let IMPORT ImportDeclId = .{ raw = 0 };
		/// `ENUM` constant.
		pub const let ENUM EnumDeclId = .{ raw = 0 };
		/// `CONDITIONAL` constant.
		pub const let CONDITIONAL ConditionalDeclId = .{ raw = 0 };
		/// `TRAIT` constant.
		pub const let TRAIT TraitDeclId = .{ raw = 0 };
		/// `IMPL` constant.
		pub const let IMPL ImplDeclId = .{ raw = 0 };
		/// `VAR` constant.
		pub const let VAR VarDeclId = .{ raw = 0 };
	}

	/// Null pattern IDs.
	pub mod pattern {
		/// `TUPLE` constant.
		pub const let TUPLE TuplePatternId = .{ raw = 0 };
		/// `MATCH` constant.
		pub const let MATCH MatchPatternId = .{ raw = 0 };
	}

	/// Null arm IDs.
	pub mod arm {
		/// `MATCH` constant.
		pub const let MATCH MatchArmId = .{ raw = 0 };
		/// `COND` constant.
		pub const let COND CondArmId = .{ raw = 0 };
	}

	/// Null member IDs.
	pub mod member {
		/// `ENUM` constant.
		pub const let ENUM EnumMemberId = .{ raw = 0 };
		/// `TYPE_SET` constant.
		pub const let TYPE_SET TypeSetMemberId = .{ raw = 0 };
	}

	/// Null generic IDs.
	pub mod generic {
		/// `ARG` constant.
		pub const let ARG GenericArgId = .{ raw = 0 };
		/// `PARAM` constant.
		pub const let PARAM GenericParamId = .{ raw = 0 };
	}
}
