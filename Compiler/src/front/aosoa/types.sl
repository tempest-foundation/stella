mod front.aosoa;
import "front/log.sl";

/// Enumerates `GenericArgKind` variants.
pub enum GenericArgKind u8 {
	Type,
	Value
}

/// Enumerates `TypeSetMemberKind` variants.
pub enum TypeSetMemberKind u8 {
	Exact,
	Sint,
	Uint,
	Float
}

/// Enumerates `GenericParamKind` variants.
pub enum GenericParamKind u8 {
	Type,
	Const
}

/// Enumerates `TypeRefKind` variants.
pub enum TypeRefKind u8 {
	Named,
	Pointer,
	Array,
	Slice,
	Function,
	Tuple,
	Opaque,
	Never,
	TypeOf,
	SizedPrim,
	SelfType,
	Inferred
}

/// Bitflags for type-reference node modifiers.
pub mod typeref_flag {
	/// `ARRAY_LEN_INFERRED` constant.
	pub const let ARRAY_LEN_INFERRED u8 = 1 << 0;
	/// `MUTABLE` constant.
	pub const let MUTABLE u8 = 1 << 1;
	/// `MANY` constant.
	pub const let MANY u8 = 1 << 2;
	/// `VOLATILE` constant.
	pub const let VOLATILE u8 = 1 << 3;
	/// `FN_VARIADIC` constant.
	pub const let FN_VARIADIC u8 = 1 << 4;
	/// `NULLABLE` constant.
	pub const let NULLABLE u8 = 1 << 5;
}

/// 64-lane AoSoA chunk for type reference nodes.
pub struct TypeRefChunk {
	/// TypeRef kind tag.
	pub kind [64]TypeRefKind,
	/// Packed boolean flags (`TYPEREF_FLAG_*`).
	pub flags [64]u8,
	/// Source location of the type reference.
	pub loc [64]front.log.SourceLoc,
	/// Base `TypeRefId` (Pointer/Array/Slice) or return `TypeRefId` (Function).
	pub base [64]u32,
	/// `StrId` (Named `name`) or `ExprId` (`array_len_expr` / `typeof_expr`).
	pub aux [64]u32,
	/// Index into `U32Pool` or `U64Pool` for overflow data.
	pub extra [64]u32
}
