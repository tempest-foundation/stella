mod front.aosoa;
import "front/log.sl";

/// Enumerates `TopKind` variants.
pub enum TopKind u8 {
	Error,
	Mod,
	Fn,
	Struct,
	Union,
	TypeBinding,
	Var,
	Const,
	Import,
	Enum,
	Conditional,
	Trait,
	Impl
}

/// Enumerates `EnumPayloadKind` variants.
pub enum EnumPayloadKind u8 {
	Unit,
	Tuple,
	Struct
}

/// 64-lane AoSoA chunk for top-level declarations.
pub struct TopDeclChunk {
	/// Top-level declaration kind.
	pub kind [64]TopKind,
	/// Typed sub-declaration ID (`ModDeclId`, `FnDeclId`, etc.).
	pub payload [64]u32
}

/// 64-lane AoSoA chunk for `ModDecl` nodes.
pub struct ModDeclChunk {
	pub name [64]StrId,
	pub body_start [64]u32,
	pub body_len [64]u32,
	pub is_pub [64]bool,
	pub loc [64]front.log.SourceLoc,
	pub attrs_start [64]u32,
	pub attrs_len [64]u32,
	pub attrs_loc [64]front.log.SourceLoc
}

/// Declaration bitflags.
pub mod decl_flag {
	/// Bitflags for function declaration modifiers.
	pub mod fn_decl {
		/// `MACRO` constant.
		pub const let MACRO u8 = 1 << 0;
		/// `PUB` constant.
		pub const let PUB u8 = 1 << 1;
		/// `VARIADIC` constant.
		pub const let VARIADIC u8 = 1 << 2;
		/// `EXTERN` constant.
		pub const let EXTERN u8 = 1 << 3;
		/// `EXPORT` constant.
		pub const let EXPORT u8 = 1 << 4;
		/// `CONST` constant.
		pub const let CONST u8 = 1 << 5;
	}

	/// Bitflags for struct and union declaration modifiers.
	pub mod agg {
		/// `PUB` constant.
		pub const let PUB u8 = 1 << 0;
		/// `OPAQUE` constant.
		pub const let OPAQUE u8 = 1 << 1;
	}

	/// Bitflags for global variable and constant modifiers.
	pub mod global {
		/// `CONST` constant.
		pub const let CONST u8 = 1 << 0;
		/// `MUTABLE` constant.
		pub const let MUTABLE u8 = 1 << 1;
		/// `STATIC` constant.
		pub const let STATIC u8 = 1 << 2;
		/// `THREAD_LOCAL` constant.
		pub const let THREAD_LOCAL u8 = 1 << 3;
		/// `PUB` constant.
		pub const let PUB u8 = 1 << 4;
		/// `EXTERN` constant.
		pub const let EXTERN u8 = 1 << 5;
		/// `EXPORT` constant.
		pub const let EXPORT u8 = 1 << 6;
	}
}

/// 64-lane AoSoA chunk for `FnDecl` nodes.
pub struct FnDeclChunk {
	pub name [64]StrId,
	pub flags [64]u8,
	pub ret [64]TypeRefId,
	pub body [64]StmtId,
	pub loc [64]front.log.SourceLoc,
	pub params_start [64]u32,
	pub params_len [64]u32,
	pub generic_params_start [64]u32,
	pub generic_params_len [64]u32,
	pub attrs_start [64]u32,
	pub attrs_len [64]u32,
	pub attrs_loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `StructDecl` and `UnionDecl` nodes.
pub struct AggregateDeclChunk {
	pub name [64]StrId,
	pub flags [64]u8,
	pub loc [64]front.log.SourceLoc,
	pub field_names_start [64]u32,
	pub field_types_start [64]u32,
	pub field_is_pub_start [64]u32,
	pub field_len [64]u32,
	pub generic_params_start [64]u32,
	pub generic_params_len [64]u32,
	pub attrs_start [64]u32,
	pub attrs_len [64]u32,
	pub attrs_loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `TypeBindingDecl` nodes.
pub struct TypeBindingDeclChunk {
	pub name [64]StrId,
	pub target [64]TypeRefId,
	pub is_pub [64]bool,
	pub loc [64]front.log.SourceLoc,
	pub generic_params_start [64]u32,
	pub generic_params_len [64]u32,
	pub attrs_start [64]u32,
	pub attrs_len [64]u32,
	pub attrs_loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `GlobalDecl` nodes.
pub struct GlobalDeclChunk {
	pub name [64]StrId,
	pub flags [64]u8,
	pub ty [64]TypeRefId,
	pub init [64]ExprId,
	pub loc [64]front.log.SourceLoc,
	pub attrs_start [64]u32,
	pub attrs_len [64]u32,
	pub attrs_loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `ImportDecl` nodes.
pub struct ImportDeclChunk {
	pub written_path [64]StrId,
	pub path_start [64]u32,
	pub path_len [64]u32,
	pub is_pub [64]bool,
	pub loc [64]front.log.SourceLoc,
	pub attrs_start [64]u32,
	pub attrs_len [64]u32,
	pub attrs_loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `EnumDecl` nodes.
pub struct EnumDeclChunk {
	pub name [64]StrId,
	pub is_pub [64]bool,
	pub backing [64]TypeRefId,
	pub loc [64]front.log.SourceLoc,
	pub members_start [64]u32,
	pub members_len [64]u32,
	pub generic_params_start [64]u32,
	pub generic_params_len [64]u32,
	pub attrs_start [64]u32,
	pub attrs_len [64]u32,
	pub attrs_loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `ConditionalDecl` nodes.
pub struct ConditionalDeclChunk {
	/// Whether this node is an unconditional compile-time module block.
	pub is_block [64]bool,
	pub arms_start [64]u32,
	pub arms_len [64]u32,
	pub loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `TraitDecl` nodes.
pub struct TraitDeclChunk {
	pub name [64]StrId,
	pub is_pub [64]bool,
	pub loc [64]front.log.SourceLoc,
	pub generic_params_start [64]u32,
	pub generic_params_len [64]u32,
	pub methods_start [64]u32,
	pub methods_len [64]u32,
	pub attrs_start [64]u32,
	pub attrs_len [64]u32,
	pub attrs_loc [64]front.log.SourceLoc
}

/// 64-lane AoSoA chunk for `ImplDecl` nodes.
pub struct ImplDeclChunk {
	pub is_inherent [64]bool,
	pub trait_name [64]StrId,
	pub trait_path_start [64]u32,
	pub trait_path_len [64]u32,
	pub trait_type [64]TypeRefId,
	pub target_type [64]TypeRefId,
	pub loc [64]front.log.SourceLoc,
	pub generic_params_start [64]u32,
	pub generic_params_len [64]u32,
	pub methods_start [64]u32,
	pub methods_len [64]u32,
	pub consts_start [64]u32,
	pub consts_len [64]u32,
	pub attrs_start [64]u32,
	pub attrs_len [64]u32,
	pub attrs_loc [64]front.log.SourceLoc
}

/// Represents a parsed module using AoSoA `SpanU32` ranges.
pub struct Module {
	/// Source file path.
	pub fpath []u8,
	/// Module path segments (`SpanU32` of `StrId` in `U32Pool`).
	pub mod_path SpanU32,
	/// File-level attributes (`SpanU32` of `AttrId` in `U32Pool`).
	pub file_attrs SpanU32,
	/// Source location of file attributes.
	pub file_attrs_loc front.log.SourceLoc,
	/// Source location of `mod` header.
	pub mod_loc front.log.SourceLoc,
	/// Top-level declarations (`SpanU32` of `TopDeclId` in `U32Pool`).
	pub decls SpanU32
}

impl Module {
	/// Initializes an empty `Module` for `fpath`.
	pub fn init(fpath []u8) Module {
		.{
			fpath = fpath,
			mod_path = EMPTY_SPAN,
			file_attrs = EMPTY_SPAN,
			file_attrs_loc = front.log.SourceLoc.empty(),
			mod_loc = front.log.SourceLoc.empty(),
			decls = EMPTY_SPAN
		}
	}
}
