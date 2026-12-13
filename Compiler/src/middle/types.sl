mod middle.types;
import "front/aosoa.sl";
import "std/proc.sl";
import "std/str.sl";

/// Enumerates `AbiKind` variants.
pub enum AbiKind u8 {
	Stella,
	C
}

/// Enumerates `ReprKind` variants.
pub enum ReprKind u8 {
	Stella,
	C
}

/// Enumerates `TypeKind` variants.
pub enum TypeKind u8 {
	Bool,
	UInt,
	SInt,
	Float,
	Pointer,
	Array,
	Slice,
	Struct,
	Tuple,
	Union,
	Function,
	Type,
	Module,
	TypeBinding,
	Opaque,
	Enum,
	VaList,
	Poison,
	SelfType,
	TypeParam,
	Never,
	IntLit,
	FloatLit,
	Inferred
}

/// Represents the `EnumVariantInfo` data structure.
pub struct EnumVariantInfo {
	/// Stores the `payload_kind` field (payload kind).
	pub payload_kind front.aosoa.EnumPayloadKind,
	/// Stores the `field_types` field (field types).
	pub field_types front.aosoa.PtrList<StType>,
	/// Stores the `field_names` field (field names).
	pub field_names front.aosoa.ValList<[]u8>
}

/// Represents the `StType` data structure.
pub struct StType {
	/// Stores the `kind` field (kind).
	pub kind TypeKind,
	/// Stores the `width` field (width).
	pub width i32,
	/// Stores the `name` field (name).
	pub name []u8,
	/// Stores the `mangled_name` field (mangled name).
	pub mangled_name []u8,
	/// Stores the `base` field (base).
	base ?*mut Self,
	/// Stores the `array_len` field (array len).
	pub array_len usize,
	/// Stores the `fields` field (fields).
	pub fields front.aosoa.PtrList<Self>,
	/// Stores the `field_names` field (field names).
	pub field_names front.aosoa.ValList<[]u8>,
	/// Stores the `field_is_pub` field (field is pub).
	pub field_is_pub front.aosoa.ValList<bool>,
	/// Stores the `is_mutable` field (is mutable).
	pub is_mutable bool,
	/// Stores the `is_many` field (is many).
	pub is_many bool,
	/// Stores the `is_nullable` field (is nullable).
	pub is_nullable bool,
	/// Stores the `is_volatile` field (is volatile).
	pub is_volatile bool,
	/// Stores the `is_pub` field (is pub).
	pub is_pub bool,
	/// Stores the `is_foreign` field (is foreign).
	pub is_foreign bool,
	/// Stores the `is_opaque` field (is opaque).
	pub is_opaque bool,
	/// Stores the `repr` field (repr).
	pub repr ReprKind,
	/// Indicates that struct fields use byte alignment.
	pub is_packed bool,
	/// Stores the `explicit_align` field (explicit align).
	pub explicit_align u64,
	/// Stores the `enum_values` field (enum values).
	pub enum_values front.aosoa.ValList<u64>,
	/// Stores the `is_tagged_enum` field (is tagged enum).
	pub is_tagged_enum bool,
	/// Stores the `enum_variants` field (enum variants).
	pub enum_variants front.aosoa.ValList<EnumVariantInfo>,
	/// Stores the `fn_params` field (fn params).
	pub fn_params front.aosoa.PtrList<Self>,
	/// Stores the `fn_ret` field (fn ret).
	fn_ret ?*mut Self,
	/// Stores the `fn_variadic` field (fn variadic).
	pub fn_variadic bool,
	/// Stores the `fn_abi` field (fn abi).
	pub fn_abi AbiKind,
	/// Whether this function or function type is `$fn.pure`.
	pub is_pure bool,
	/// Physical-to-logical element index mapping for `TypeKind.Tuple`.
	pub tuple_phys_to_log front.aosoa.ValList<u32>,
	/// Logical-to-physical element index mapping for `TypeKind.Tuple`.
	pub tuple_log_to_phys front.aosoa.ValList<u32>,
	/// Whether calls through this function type may omit the result.
	pub allows_discard bool,
	/// Stores the `no_discard` field (no discard).
	pub no_discard bool,
	/// Stores the `no_discard_msg` field (no discard msg).
	pub no_discard_msg []u8,
	/// Stores the `generic_origin_name` field (generic origin name).
	pub generic_origin_name []u8,
	/// Symbol of the generic type declaration that instantiated this type, or `null`.
	pub generic_origin_sym ?*opaque,
	/// Stores the `generic_args` field (generic args).
	pub generic_args front.aosoa.PtrList<Self>,
	/// Declaration ID (`GenericParamId.raw`) for `TypeKind.TypeParam`, or `0`.
	pub generic_param_id u32,
	/// Const generic parameter ID (`GenericParamId.raw`) for `TypeKind.Array`, or `0`.
	pub array_len_param u32,
	/// Stores the `ll_ty` field (ll ty).
	pub ll_ty ?*opaque,
	/// True when the lowered LLVM struct inserted pre-field padding elements.
	pub has_pad_fields bool
}

impl StType {
	/// Returns the base of an array, pointer, slice, enum, or type binding.
	pub fn base_type(self *Self) *mut StType {
		let base ?*mut StType = self.base;
		if base != null {
			return base;
		}
		std.proc.abort();
		unreachable;
	}

	/// Returns the result type of a function.
	pub fn return_type(self *Self) *mut StType {
		let ret ?*mut StType = self.fn_ret;
		if ret != null {
			return ret;
		}
		std.proc.abort();
		unreachable;
	}
}

/// Executes `underlying_type` (underlying type).
pub fn underlying(mut t *mut StType) *mut StType {
	let mut guard i32 = 0;
	for t.kind == TypeKind.TypeBinding && guard < 64 {
		t = t.base_type();
		guard += 1;
	}
	t
}

/// Type predicate helpers.
pub mod is_ty {
	/// Returns true if `t` is the unit type `()`.
	pub fn unit(t ?*mut StType) bool {
		if t == null {
			return false;
		}
		let u *mut StType = underlying(t);
		u.kind == TypeKind.Tuple && u.fields.len == 0
	}

	/// Executes `poison` (is poison).
	pub fn poison(t ?*mut StType) bool {
		if t == null {
			return false;
		}
		let u *mut StType = underlying(t);
		u.kind == TypeKind.Poison
	}

	/// Executes `assignable` (is assignable type).
	pub fn assignable(expected ?*mut StType, actual ?*mut StType) bool {
		if eq(expected, actual) {
			return true;
		}
		if expected == null || actual == null {
			return false;
		}
		let ue *mut StType = underlying(expected);
		let ua *mut StType = underlying(actual);
		if ua.kind == TypeKind.Never || ue.kind == TypeKind.Inferred {
			return true;
		}
		if ue.kind == TypeKind.Tuple && ua.kind == TypeKind.Tuple {
			if ue.fields.len != ua.fields.len {
				return false;
			}
			for let mut i usize = 0; i < ue.fields.len; i += 1 {
				if !assignable(ue.fields.data[i], ua.fields.data[i]) {
					return false;
				}
			}
			return true;
		}
		if ue.kind == TypeKind.Function && ua.kind == TypeKind.Function {
			if ue.is_pure && !ua.is_pure {
				return false;
			}
			if ue.fn_variadic != ua.fn_variadic || ue.fn_abi != ua.fn_abi
				|| ue.fn_params.len != ua.fn_params.len || !eq(ue.return_type(), ua.return_type()) {
				return false;
			}
			for let mut i usize = 0; i < ue.fn_params.len; i += 1 {
				if !eq(ue.fn_params.data[i], ua.fn_params.data[i]) {
					return false;
				}
			}
			return true;
		}
		if (ue.kind == TypeKind.Struct || ue.kind == TypeKind.Union || ue.kind == TypeKind.Enum)
			&& ue.kind == ua.kind && ue.generic_args.len > 0
			&& ue.generic_args.len == ua.generic_args.len && std.str.eq(ue.name, ua.name) {
			let mut all_ok = true;
			for let mut i usize = 0; i < ue.generic_args.len; i += 1 {
				if !assignable(ue.generic_args.data[i], ua.generic_args.data[i]) {
					all_ok = false;
					break;
				}
			}
			if all_ok {
				return true;
			}
		}
		if ua.kind == TypeKind.IntLit
			&& (ue.kind == TypeKind.UInt || ue.kind == TypeKind.SInt || ue.kind == TypeKind.Float
			|| ue.kind == TypeKind.IntLit) {
			return true;
		}
		if ua.kind == TypeKind.FloatLit
			&& (ue.kind == TypeKind.Float || ue.kind == TypeKind.FloatLit) {
			return true;
		}
		if ue.kind == TypeKind.Function && ua.kind == TypeKind.Pointer && !ua.is_nullable {
			let ab *mut StType = underlying(ua.base_type());
			if ab.kind == TypeKind.Opaque {
				return true;
			}
		}
		if ue.kind == TypeKind.Pointer && ua.kind == TypeKind.Pointer {
			if ue.is_many != ua.is_many {
				return false;
			}
			if !ue.is_nullable && ua.is_nullable {
				return false;
			}
			if ue.is_mutable && !ua.is_mutable {
				return false;
			}
			if !ue.is_volatile && ua.is_volatile {
				return false;
			}
			let eb *mut StType = underlying(ue.base_type());
			if eb.kind == TypeKind.Opaque {
				return true;
			}
			return eq(ue.base_type(), ua.base_type());
		}
		if ue.kind == TypeKind.Slice && ua.kind == TypeKind.Slice {
			if ue.is_mutable && !ua.is_mutable {
				return false;
			}
			if !ue.is_volatile && ua.is_volatile {
				return false;
			}
			return eq(ue.base_type(), ua.base_type());
		}
		if ue.kind == TypeKind.Slice && ua.kind == TypeKind.Pointer {
			if ua.is_nullable || (ue.is_mutable && !ua.is_mutable) {
				return false;
			}
			if !ue.is_volatile && ua.is_volatile {
				return false;
			}
			let ab *mut StType = underlying(ua.base_type());
			if ab.kind == TypeKind.Array {
				return eq(ue.base_type(), ab.base_type());
			}
		}
		false
	}

	/// Reports whether `t` is the inferred placeholder `_`.
	pub fn inferred(t ?*StType) bool {
		t != null && t.kind == TypeKind.Inferred
	}
}

/// Executes `field_index` (field index).
pub fn field_index(st *StType, name []u8) isize {
	for let mut i usize = 0; i < st.field_names.len; i += 1 {
		if std.str.eq(st.field_names.data[i], name) {
			return i cast isize;
		}
	}
	-1
}

/// Executes `eq` (eq type).
pub fn eq(a ?*mut StType, b ?*mut StType) bool {
	if a == null {
		return b == null;
	}
	if b == null {
		return false;
	}
	let ua *mut StType = underlying(a);
	let ub *mut StType = underlying(b);
	if ua == ub {
		return true;
	}
	if ua.kind == TypeKind.Poison || ub.kind == TypeKind.Poison {
		return true;
	}
	if ua.kind != ub.kind {
		return false;
	}
	match ua.kind {
		.Bool | .Type | .Module | .VaList | .SelfType | .Opaque => return true,
		.UInt | .SInt | .Float => return ua.width == ub.width,
		.Tuple => {
			if ua.fields.len != ub.fields.len {
				return false;
			}
			for let mut i usize = 0; i < ua.fields.len; i += 1 {
				if !eq(ua.fields.data[i], ub.fields.data[i]) {
					return false;
				}
			}
			return true;
		}
		.Pointer => {
			return ua.is_mutable == ub.is_mutable
				&& ua.is_many == ub.is_many
				&& ua.is_nullable == ub.is_nullable
				&& ua.is_volatile == ub.is_volatile
				&& eq(ua.base_type(), ub.base_type());
		}
		.Slice => {
			return ua.is_mutable == ub.is_mutable
				&& ua.is_volatile == ub.is_volatile
				&& eq(ua.base_type(), ub.base_type());
		}
		.TypeParam => return ua.generic_param_id == ub.generic_param_id,
		.Array => {
			return ua.array_len_param == ub.array_len_param
				&& (ua.array_len_param != 0 || ua.array_len == ub.array_len)
				&& eq(ua.base_type(), ub.base_type());
		}
		.Function => {
			if ua.fn_variadic != ub.fn_variadic || ua.fn_abi != ub.fn_abi
				|| ua.is_pure != ub.is_pure
				|| ua.fn_params.len != ub.fn_params.len || !eq(ua.return_type(), ub.return_type()) {
				return false;
			}
			for let mut i usize = 0; i < ua.fn_params.len; i += 1 {
				if !eq(ua.fn_params.data[i], ub.fn_params.data[i]) {
					return false;
				}
			}
			return true;
		}
		_ => return ua == ub
	}
}

/// Represents the `TypeContext` data structure.
pub struct TypeContext {
	/// Stores the `arena` field (arena).
	pub arena *mut front.aosoa.NodeArena,
	/// Stores the `pool` field (pool).
	pub pool front.aosoa.PtrList<StType>,
	/// Stores the `unit_t` field (`()` 0-tuple type).
	pub unit_t *mut StType,
	/// Stores the `opaque_t` field (`opaque` incomplete pointee type).
	pub opaque_t *mut StType,
	/// Stores the `bool_t` field (bool t).
	pub bool_t *mut StType,
	/// Stores the `usize_t` field (usize t).
	pub usize_t *mut StType,
	/// Stores the `isize_t` field (isize t).
	pub isize_t *mut StType,
	/// Stores the `va_list_t` field (va list t).
	pub va_list_t *mut StType,
	/// Stores the `type_t` field (type t).
	pub type_t *mut StType,
	/// Stores the `mod_t` field (mod t).
	pub mod_t *mut StType,
	/// Stores the `poison_t` field (poison t).
	pub poison_t *mut StType,
	/// Stores the `self_t` field (self t).
	pub self_t *mut StType,
	/// Stores the `never_t` field (never t).
	pub never_t *mut StType,
	/// Stores the `int_lit_t` field (int lit t).
	pub int_lit_t *mut StType,
	/// Stores the `float_lit_t` field (float lit t).
	pub float_lit_t *mut StType,
	/// Stores the `inferred_t` field (inferred t).
	pub inferred_t *mut StType,
	/// Stores the `pointer_width` field (pointer width).
	pub pointer_width i32
}

fn alloc(
	arena *mut front.aosoa.NodeArena,
	pool *mut front.aosoa.PtrList<StType>,
	kind TypeKind,
	width i32,
	name []u8
) *mut StType {
	let raw *mut u8 = front.aosoa.arena_mem.alloc(arena, @of.size(StType));
	let t *mut StType = raw cast *mut StType;
	*t = .{
		kind = kind,
		width = width,
		name = name,
		mangled_name = "",
		base = null,
		array_len = 0,
		fields = front.aosoa.PtrList<StType>.empty(),
		field_names = front.aosoa.ValList<[]u8>.empty(),
		field_is_pub = front.aosoa.ValList<bool>.empty(),
		is_mutable = false,
		is_many = false,
		is_nullable = false,
		is_volatile = false,
		is_pub = false,
		is_foreign = false,
		is_opaque = false,
		repr = ReprKind.Stella,
		is_packed = false,
		explicit_align = 0,
		enum_values = front.aosoa.ValList<u64>.empty(),
		is_tagged_enum = false,
		enum_variants = front.aosoa.ValList<EnumVariantInfo>.empty(),
		fn_params = front.aosoa.PtrList<StType>.empty(),
		fn_ret = null,
		fn_variadic = false,
		fn_abi = AbiKind.Stella,
		is_pure = false,
		tuple_phys_to_log = front.aosoa.ValList<u32>.empty(),
		tuple_log_to_phys = front.aosoa.ValList<u32>.empty(),
		allows_discard = false,
		no_discard = false,
		no_discard_msg = "",
		generic_origin_name = "",
		generic_origin_sym = null,
		generic_args = front.aosoa.PtrList<StType>.empty(),
		generic_param_id = 0,
		array_len_param = 0,
		ll_ty = null,
		has_pad_fields = false
	};
	let _ = pool.push(arena, t);
	t
}

impl TypeContext {
	/// Initializes a `TypeContext` with built-in primitive types for `pointer_width`.
	pub fn init(pointer_width i32, arena *mut front.aosoa.NodeArena) TypeContext {
		let mut pool = front.aosoa.PtrList<StType>.empty();
		let unit_t *mut StType = alloc(arena, &pool, .Tuple, 0, "()");
		let opaque_t *mut StType = alloc(arena, &pool, .Opaque, 0, "opaque");
		let bool_t *mut StType = alloc(arena, &pool, .Bool, 1, "bool");
		let usize_t *mut StType = alloc(arena, &pool, .UInt, pointer_width, "usize");
		let isize_t *mut StType = alloc(arena, &pool, .SInt, pointer_width, "isize");
		let va_list_t *mut StType = alloc(arena, &pool, .VaList, 0, "va_list");
		let type_t *mut StType = alloc(arena, &pool, .Type, 0, "type");
		let mod_t *mut StType = alloc(arena, &pool, .Module, 0, "module");
		let poison_t *mut StType = alloc(arena, &pool, .Poison, 0, "<poison>");
		let self_t *mut StType = alloc(arena, &pool, .SelfType, 0, "Self");
		let never_t *mut StType = alloc(arena, &pool, .Never, 0, "!");
		let int_lit_t *mut StType = alloc(arena, &pool, .IntLit, 0, "{int}");
		let float_lit_t *mut StType = alloc(arena, &pool, .FloatLit, 0, "{float}");
		let inferred_t *mut StType = alloc(arena, &pool, .Inferred, 0, "_");
		.{
			arena = arena,
			pool = pool,
			unit_t = unit_t,
			opaque_t = opaque_t,
			bool_t = bool_t,
			usize_t = usize_t,
			isize_t = isize_t,
			va_list_t = va_list_t,
			type_t = type_t,
			mod_t = mod_t,
			poison_t = poison_t,
			self_t = self_t,
			never_t = never_t,
			int_lit_t = int_lit_t,
			float_lit_t = float_lit_t,
			inferred_t = inferred_t,
			pointer_width = pointer_width
		}
	}

	/// Returns or interns an unsigned integer type of `width` bits.
	pub fn uint(self *mut TypeContext, width i32) *mut StType {
		for let mut i usize = 0; i < self.pool.len; i += 1 {
			let t *mut StType = self.pool.data[i];
			if t.kind == TypeKind.UInt && t.width == width && t != self.usize_t {
				return t;
			}
		}
		alloc(self.arena, &self.pool, TypeKind.UInt, width, "uint")
	}

	/// Executes `sint` (sint).
	pub fn sint(self *mut TypeContext, width i32) *mut StType {
		for let mut i usize = 0; i < self.pool.len; i += 1 {
			let t *mut StType = self.pool.data[i];
			if t.kind == TypeKind.SInt && t.width == width && t != self.isize_t {
				return t;
			}
		}
		alloc(self.arena, &self.pool, TypeKind.SInt, width, "sint")
	}

	/// Executes `float_ty` (float ty).
	pub fn float_ty(self *mut TypeContext, width i32) *mut StType {
		for let mut i usize = 0; i < self.pool.len; i += 1 {
			let t *mut StType = self.pool.data[i];
			if t.kind == TypeKind.Float && t.width == width {
				return t;
			}
		}
		alloc(self.arena, &self.pool, TypeKind.Float, width, "float")
	}

	/// Executes `pointer_with` (pointer with explicit flags).
	pub fn pointer_with(
		self *mut TypeContext,
		base *mut StType,
		is_mutable bool,
		is_volatile bool,
		is_many bool,
		is_nullable bool
	) *mut StType {
		for let mut i usize = 0; i < self.pool.len; i += 1 {
			let t *mut StType = self.pool.data[i];
			if t.kind == TypeKind.Pointer && t.base_type() == base
				&& t.is_mutable == is_mutable && t.is_volatile == is_volatile
				&& t.is_many == is_many && t.is_nullable == is_nullable {
				return t;
			}
		}
		let t *mut StType = alloc(
			self.arena,
			&self.pool,
			TypeKind.Pointer,
			self.pointer_width,
			"*"
		);
		t.base = base;
		t.is_mutable = is_mutable;
		t.is_volatile = is_volatile;
		t.is_many = is_many;
		t.is_nullable = is_nullable;
		t
	}

	/// Executes `pointer` (pointer).
	pub fn pointer_impl(
		self *mut TypeContext,
		base *mut StType,
		is_mutable bool,
		is_volatile bool,
		is_many bool
	) *mut StType {
		self.pointer_with(base, is_mutable, is_volatile, is_many, false)
	}

	/// Executes `nullable_pointer` (nullable pointer).
	pub fn nullable_pointer(
		self *mut TypeContext,
		base *mut StType,
		is_mutable bool,
		is_volatile bool
	) *mut StType {
		self.pointer_with(base, is_mutable, is_volatile, false, true)
	}

	/// Executes `nullable_many_pointer` (nullable many pointer).
	pub fn nullable_many_pointer(
		self *mut TypeContext,
		base *mut StType,
		is_mutable bool,
		is_volatile bool
	) *mut StType {
		self.pointer_with(base, is_mutable, is_volatile, true, true)
	}

	/// Executes `pointer` (pointer).
	pub fn pointer(
		self *mut TypeContext,
		base *mut StType,
		is_mutable bool,
		is_volatile bool
	) *mut StType {
		self.pointer_impl(base, is_mutable, is_volatile, false)
	}

	/// Executes `many_pointer` (many pointer).
	pub fn many_pointer(
		self *mut TypeContext,
		base *mut StType,
		is_mutable bool,
		is_volatile bool
	) *mut StType {
		self.pointer_impl(base, is_mutable, is_volatile, true)
	}

	/// Returns a rigid generic type parameter interned by its declaration ID.
	pub fn type_param(self *mut TypeContext, name []u8, gp_id u32) *mut StType {
		for let mut i usize = 0; i < self.pool.len; i += 1 {
			let t *mut StType = self.pool.data[i];
			if t.kind == TypeKind.TypeParam && t.generic_param_id == gp_id {
				return t;
			}
		}
		let t *mut StType = alloc(self.arena, &self.pool, TypeKind.TypeParam, 0, name);
		t.generic_param_id = gp_id;
		t
	}

	/// Executes `array_of` (array of).
	pub fn array_of(self *mut TypeContext, elem *mut StType, len usize) *mut StType {
		for let mut i usize = 0; i < self.pool.len; i += 1 {
			let t *mut StType = self.pool.data[i];
			if t.kind == TypeKind.Array && t.array_len_param == 0 && t.base_type() == elem
				&& t.array_len == len {
				return t;
			}
		}
		let t *mut StType = alloc(self.arena, &self.pool, TypeKind.Array, 0, "[]");
		t.base = elem;
		t.array_len = len;
		t
	}

	/// Returns an array type whose length is a rigid `const` generic parameter.
	pub fn const_param_array(
		self *mut TypeContext,
		elem *mut StType,
		len_param u32,
		param_name []u8
	) *mut StType {
		for let mut i usize = 0; i < self.pool.len; i += 1 {
			let t *mut StType = self.pool.data[i];
			if t.kind == TypeKind.Array && t.array_len_param == len_param
				&& t.base_type() == elem {
				return t;
			}
		}
		let t *mut StType = alloc(
			self.arena,
			&self.pool,
			TypeKind.Array,
			0,
			if param_name.len > 0 { param_name } else { "[]" }
		);
		t.base = elem;
		t.array_len_param = len_param;
		t
	}

	/// Executes `slice` (slice).
	pub fn slice(
		self *mut TypeContext,
		elem *mut StType,
		is_mutable bool,
		is_volatile bool
	) *mut StType {
		for let mut i usize = 0; i < self.pool.len; i += 1 {
			let t *mut StType = self.pool.data[i];
			if t.kind == TypeKind.Slice && t.base_type() == elem
				&& t.is_mutable == is_mutable && t.is_volatile == is_volatile {
				return t;
			}
		}
		let t *mut StType = alloc(
			self.arena,
			&self.pool,
			TypeKind.Slice,
			self.pointer_width * 2,
			"[]"
		);
		t.base = elem;
		t.is_mutable = is_mutable;
		t.is_volatile = is_volatile;
		t
	}

	/// Executes `function_of` (function of).
	pub fn function_of(
		self *mut TypeContext,
		params front.aosoa.PtrList<StType>,
		ret *mut StType,
		variadic bool,
		abi AbiKind
	) *mut StType {
		let t *mut StType = alloc(
			self.arena,
			&self.pool,
			TypeKind.Function,
			self.pointer_width,
			"fn"
		);
		for let mut i usize = 0; i < params.len; i += 1 {
			let _ = t.fn_params.push(self.arena, params.data[i]);
		}
		t.fn_ret = ret;
		t.fn_variadic = variadic;
		t.fn_abi = abi;
		t
	}

	/// Constructs (or interns) a tuple type with alignment-optimized physical layout.
	pub fn tuple_of(
		self *mut TypeContext,
		elems front.aosoa.PtrList<StType>
	) *mut StType {
		if elems.len == 0 {
			return self.unit_t;
		}
		for let mut i usize = 0; i < self.pool.len; i += 1 {
			let cand *mut StType = self.pool.data[i];
			if cand.kind == TypeKind.Tuple && cand.fields.len == elems.len {
				let mut same = true;
				for let mut j usize = 0; j < elems.len; j += 1 {
					if !eq(cand.fields.data[j], elems.data[j]) {
						same = false;
						break;
					}
				}
				if same {
					return cand;
				}
			}
		}
		let t *mut StType = alloc(self.arena, &self.pool, TypeKind.Tuple, 0, "()");
		let ptr_bytes = ((self.pointer_width + 7) / 8) cast usize;
		let n = elems.len;
		for let mut i usize = 0; i < n; i += 1 {
			let _ = t.fields.push(self.arena, elems.data[i]);
			let _ = t.tuple_phys_to_log.push(self.arena, i cast u32);
			let _ = t.tuple_log_to_phys.push(self.arena, i cast u32);
		}
		// Insertion sort (stable) by descending alignment, preserving logical order on ties.
		for let mut i usize = 1; i < n; i += 1 {
			let key_log = t.tuple_phys_to_log.data[i];
			let key_al = layout.align(elems.data[key_log cast usize], ptr_bytes);
			let mut j = i;
			for j > 0 {
				let prev_log = t.tuple_phys_to_log.data[j - 1];
				let prev_al = layout.align(elems.data[prev_log cast usize], ptr_bytes);
				if prev_al >= key_al {
					break;
				}
				t.tuple_phys_to_log.data[j] = prev_log;
				j -= 1;
			}
			t.tuple_phys_to_log.data[j] = key_log;
		}
		for let mut p usize = 0; p < n; p += 1 {
			let li = t.tuple_phys_to_log.data[p] cast usize;
			t.tuple_log_to_phys.data[li] = p cast u32;
		}
		t
	}

	/// Executes `struct_of` (struct of).
	pub fn struct_of(self *mut TypeContext, name []u8, is_pub bool) *mut StType {
		let t *mut StType = alloc(self.arena, &self.pool, TypeKind.Struct, 0, name);
		t.is_pub = is_pub;
		t
	}

	/// Executes `union_of` (union of).
	pub fn union_of(self *mut TypeContext, name []u8, is_pub bool) *mut StType {
		let t *mut StType = alloc(self.arena, &self.pool, TypeKind.Union, 0, name);
		t.is_pub = is_pub;
		t
	}

	/// Executes `enum_of` (enum of).
	pub fn enum_of(
		self *mut TypeContext,
		name []u8,
		backing *mut StType,
		is_pub bool
	) *mut StType {
		let bw = backing.width;
		let t *mut StType = alloc(self.arena, &self.pool, TypeKind.Enum, bw, name);
		t.base = backing;
		t.is_pub = is_pub;
		t
	}

	/// Executes `type_binding_of` (type binding of).
	pub fn type_binding_of(
		self *mut TypeContext,
		name []u8,
		target *mut StType,
		is_pub bool
	) *mut StType {
		let t *mut StType = alloc(self.arena, &self.pool, TypeKind.TypeBinding, 0, name);
		t.base = target;
		t.is_pub = is_pub;
		t
	}

	/// Executes `is_int_like` (is int like).
	pub fn is_int_like(_self *TypeContext, t *mut StType) bool {
		let u *mut StType = underlying(t);
		return u.kind == TypeKind.UInt || u.kind == TypeKind.SInt || u.kind == TypeKind.Enum
			|| u.kind == TypeKind.IntLit;
	}

	/// Executes `is_arith` (is arith).
	pub fn is_arith(_self *TypeContext, t *mut StType) bool {
		let u *mut StType = underlying(t);
		return u.kind == TypeKind.UInt || u.kind == TypeKind.SInt || u.kind == TypeKind.Float
			|| u.kind == TypeKind.IntLit || u.kind == TypeKind.FloatLit;
	}

	/// Executes `is_pointer` (is pointer).
	pub fn is_pointer(_self *TypeContext, t *mut StType) bool {
		let u *mut StType = underlying(t);
		u.kind == TypeKind.Pointer
	}
}

/// Executes `prim_from_name` (prim from name).
pub fn prim_from_name(tx *mut TypeContext, n []u8) ?*mut StType {
	if std.str.eq(n, "never") {
		return tx.never_t;
	}
	if std.str.eq(n, "bool") {
		return tx.bool_t;
	}
	if std.str.eq(n, "usize") {
		return tx.usize_t;
	}
	if std.str.eq(n, "isize") {
		return tx.isize_t;
	}
	if std.str.eq(n, "type") {
		return tx.type_t;
	}
	if std.str.eq(n, "@va.list") {
		return tx.va_list_t;
	}
	if std.str.eq(n, "f16") {
		return tx.float_ty(16);
	}
	if std.str.eq(n, "f32") {
		return tx.float_ty(32);
	}
	if std.str.eq(n, "f64") {
		return tx.float_ty(64);
	}
	if std.str.eq(n, "f128") {
		return tx.float_ty(128);
	}
	if n.len >= 2 && (n[0] == 'u' || n[0] == 'i') {
		let mut w i32 = 0;
		for let mut i usize = 1; i < n.len; i += 1 {
			if n[i] < '0' || n[i] > '9' {
				return null;
			}
			w = w * 10 + ((n[i] - '0') cast i32);
			if w > 65535 {
				return null;
			}
		}
		if w <= 0 {
			return null;
		}
		if n[0] == 'u' {
			return tx.uint(w);
		}
		return tx.sint(w);
	}
	null
}

/// Returns the effective alignment of an aggregate field.
fn struct_field_align(ty *mut StType, index usize, ptr_bytes usize) usize {
	if ty.is_packed {
		return 1;
	}
	layout.align(ty.fields.data[index], ptr_bytes)
}

/// Describes a niche (contiguous range of invalid bit patterns) within a type.
pub struct NicheInfo {
	/// True when the type has unused bit patterns.
	pub has_niche bool,
	/// Byte offset of the niche field from the start of the value.
	pub byte_offset usize,
	/// Width in bytes of the niche field.
	pub width_bytes usize,
	/// First invalid bit pattern value (e.g., `0` for non-null pointers, `2` for `bool`).
	pub invalid_val u64,
	/// Number of contiguous invalid bit patterns starting at `invalid_val`.
	pub niche_count u64
}

/// Describes niche-packing layout for a tagged enum.
pub struct EnumNicheInfo {
	/// True when the enum packs its discriminant into a payload niche.
	pub is_niche_packed bool,
	/// Index of the single payload-carrying variant.
	pub payload_variant usize,
	/// Number of unit (tag-only) variants encoded in the niche.
	pub unit_count usize,
	/// Index of the field within `payload_variant` that holds the niche.
	pub payload_field_idx usize,
	/// Niche metadata for that field.
	pub niche NicheInfo
}

/// Enum layout and niche helpers.
pub mod enum_layout {
	/// Computes the size in bytes of a tagged enum's payload variant.
	pub mod variant {
		pub fn size(u *mut StType, vidx usize, ptr_bytes usize) usize {
			if vidx >= u.enum_variants.len {
				return 0;
			}
			let vi = u.enum_variants.data[vidx];
			let mut total usize = 0;
			let mut max_al usize = 1;
			for let mut i usize = 0; i < vi.field_types.len; i += 1 {
				let fsz = layout.size(vi.field_types.data[i], ptr_bytes);
				let falign = layout.align(vi.field_types.data[i], ptr_bytes);
				if falign > max_al {
					max_al = falign;
				}
				let rem = total % falign;
				if rem != 0 {
					total += falign - rem;
				}
				total += fsz;
			}
			let tail = total % max_al;
			if tail != 0 {
				total += max_al - tail;
			}
			total
		}

		/// Computes the alignment in bytes of a tagged enum's payload variant.
		pub fn align(u *mut StType, vidx usize, ptr_bytes usize) usize {
			if vidx >= u.enum_variants.len {
				return 1;
			}
			let vi = u.enum_variants.data[vidx];
			let mut max_al usize = 1;
			for let mut i usize = 0; i < vi.field_types.len; i += 1 {
				let falign = layout.align(vi.field_types.data[i], ptr_bytes);
				if falign > max_al {
					max_al = falign;
				}
			}
			max_al
		}
	}

	/// Computes whether tagged enum `u` can pack its discriminant into a payload niche.
	pub fn niche_info(u *mut StType, ptr_bytes usize) EnumNicheInfo {
		let none EnumNicheInfo = .{
			is_niche_packed = false,
			payload_variant = 0,
			unit_count = 0,
			payload_field_idx = 0,
			niche = .{
				has_niche = false,
				byte_offset = 0,
				width_bytes = 0,
				invalid_val = 0,
				niche_count = 0
			}
		};
		if u.kind != TypeKind.Enum || !u.is_tagged_enum
			|| u.repr == ReprKind.C || u.enum_variants.len < 2 {
			return none;
		}
		let mut payload_count usize = 0;
		let mut unit_count usize = 0;
		let mut pv usize = 0;
		for let mut i usize = 0; i < u.enum_variants.len; i += 1 {
			if u.enum_variants.data[i].field_types.len > 0 {
				payload_count += 1;
				pv = i;
			} else {
				unit_count += 1;
			}
		}
		if payload_count != 1 || unit_count == 0 {
			return none;
		}
		let pvi = u.enum_variants.data[pv];
		for let mut fi usize = 0; fi < pvi.field_types.len; fi += 1 {
			let ni = type_niche(pvi.field_types.data[fi], ptr_bytes);
			if ni.has_niche && (unit_count cast u64) <= ni.niche_count {
				return .{
					is_niche_packed = true,
					payload_variant = pv,
					unit_count = unit_count,
					payload_field_idx = fi,
					niche = ni
				};
			}
		}
		none
	}

	/// Returns the encoded niche value for unit variant `vidx` in a niche-packed enum.
	pub fn unit_niche_value(u *mut StType, ni EnumNicheInfo, vidx usize) u64 {
		let mut ord u64 = 0;
		for let mut i usize = 0; i < vidx && i < u.enum_variants.len; i += 1 {
			if u.enum_variants.data[i].field_types.len == 0 {
				ord += 1;
			}
		}
		ni.niche.invalid_val + ord
	}
}

/// Reports whether `t` has unused bit patterns (niches) suitable for enum packing.
pub fn type_niche(t ?*mut StType, ptr_bytes usize) NicheInfo {
	let empty NicheInfo = .{
		has_niche = false,
		byte_offset = 0,
		width_bytes = 0,
		invalid_val = 0,
		niche_count = 0
	};
	if t == null {
		return empty;
	}
	let u *mut StType = underlying(t);
	match u.kind {
		.Bool => {
			return .{
				has_niche = true,
				byte_offset = 0,
				width_bytes = 1,
				invalid_val = 2,
				niche_count = 254
			};
		}
		.Enum => {
			if !u.is_tagged_enum && u.enum_values.len > 0 {
				let bsz = layout.size(u.base_type(), ptr_bytes);
				if bsz == 1 || bsz == 2 || bsz == 4 {
					let mut max_v u64 = 0;
					for let mut i usize = 0; i < u.enum_values.len; i += 1 {
						if u.enum_values.data[i] > max_v {
							max_v = u.enum_values.data[i];
						}
					}
					let max_repr u64 = if bsz == 1 {
						255
					} else if bsz == 2 {
						65535
					} else {
						0xFFFFFFFF
					};
					if max_v < max_repr {
						return .{
							has_niche = true,
							byte_offset = 0,
							width_bytes = bsz,
							invalid_val = max_v + 1,
							niche_count = max_repr - max_v
						};
					}
				}
			}
			return empty;
		}
		.Pointer => {
			if !u.is_nullable {
				return .{
					has_niche = true,
					byte_offset = 0,
					width_bytes = ptr_bytes,
					invalid_val = 0,
					niche_count = 1
				};
			}
			return empty;
		}
		.Function | .Slice => {
			return .{
				has_niche = true,
				byte_offset = 0,
				width_bytes = ptr_bytes,
				invalid_val = 0,
				niche_count = 1
			};
		}
		.Array => {
			if u.array_len > 0 {
				return type_niche(u.base_type(), ptr_bytes);
			}
			return empty;
		}
		.Tuple => {
			if u.fields.len == 0 {
				return empty;
			}
			let mut offset usize = 0;
			for let mut p usize = 0; p < u.tuple_phys_to_log.len; p += 1 {
				let li = u.tuple_phys_to_log.data[p] cast usize;
				let fty = u.fields.data[li];
				let falign = layout.align(fty, ptr_bytes);
				let rem = offset % falign;
				if rem != 0 {
					offset += falign - rem;
				}
				let fniche = type_niche(fty, ptr_bytes);
				if fniche.has_niche {
					return .{
						has_niche = true,
						byte_offset = offset + fniche.byte_offset,
						width_bytes = fniche.width_bytes,
						invalid_val = fniche.invalid_val,
						niche_count = fniche.niche_count
					};
				}
				offset += layout.size(fty, ptr_bytes);
			}
			return empty;
		}
		.Struct => {
			if u.is_opaque || u.is_packed {
				return empty;
			}
			let mut offset usize = 0;
			for let mut i usize = 0; i < u.fields.len; i += 1 {
				let falign = struct_field_align(u, i, ptr_bytes);
				let rem = offset % falign;
				if rem != 0 {
					offset += falign - rem;
				}
				let fniche = type_niche(u.fields.data[i], ptr_bytes);
				if fniche.has_niche {
					return .{
						has_niche = true,
						byte_offset = offset + fniche.byte_offset,
						width_bytes = fniche.width_bytes,
						invalid_val = fniche.invalid_val,
						niche_count = fniche.niche_count
					};
				}
				offset += layout.size(u.fields.data[i], ptr_bytes);
			}
			return empty;
		}
		_ => return empty
	}
}

/// Type size and alignment helpers.
pub mod layout {
	/// Executes `align_bytes` (type align bytes).
	pub fn align(t ?*mut StType, ptr_bytes usize) usize {
		if t == null {
			return 1;
		}
		let u *mut StType = underlying(t);
		let mut al usize = 1;
		match u.kind {
			.Bool => { al = 1; }
			.UInt | .SInt | .Float => {
				let sz = ((u.width + 7) / 8) cast usize;
				al = if sz > 0 { (if sz < ptr_bytes { sz } else { ptr_bytes }) } else { 1 };
			}
			.Pointer | .Function | .Slice => { al = ptr_bytes; }
			.Array => { al = align(u.base_type(), ptr_bytes); }
			.Tuple => {
				for let mut i usize = 0; i < u.fields.len; i += 1 {
					let fa = align(u.fields.data[i], ptr_bytes);
					if fa > al {
						al = fa;
					}
				}
			}
			.Struct | .Union => {
				for let mut i usize = 0; i < u.fields.len; i += 1 {
					let fa = struct_field_align(u, i, ptr_bytes);
					if fa > al {
						al = fa;
					}
				}
			}
			.Enum => {
				let ni = enum_layout.niche_info(u, ptr_bytes);
				if ni.is_niche_packed {
					al = enum_layout.variant.align(u, ni.payload_variant, ptr_bytes);
				} else {
					al = align(u.base_type(), ptr_bytes);
				}
			}
			_ => { al = ptr_bytes; }
		}
		if (u.explicit_align cast usize) > al {
			al = u.explicit_align cast usize;
		}
		al
	}

	/// Computes the semantic bit width of `t` (`width` for numeric scalars, `size * 8` otherwise).
	pub fn bits(t ?*mut StType, ptr_bytes usize) usize {
		if t == null {
			return 0;
		}
		let u *mut StType = underlying(t);
		if u.kind == TypeKind.UInt || u.kind == TypeKind.SInt || u.kind == TypeKind.Float {
			return u.width cast usize;
		}
		size(u, ptr_bytes) * 8
	}

	/// Executes `size_bytes` (type size bytes).
	pub fn size(t ?*mut StType, ptr_bytes usize) usize {
		if t == null {
			return 0;
		}
		let u *mut StType = underlying(t);
		match u.kind {
			.Type | .Poison | .SelfType | .TypeParam => return 0,
			.Bool => return 1,
			.UInt | .SInt | .Float => {
				let bits = u.width cast usize;
				return (bits + 7) / 8;
			}
			.Enum => {
				let ni = enum_layout.niche_info(u, ptr_bytes);
				if ni.is_niche_packed {
					return enum_layout.variant.size(u, ni.payload_variant, ptr_bytes);
				}
				return size(u.base_type(), ptr_bytes);
			}
			.Pointer | .Function => return ptr_bytes,
			.Slice => return ptr_bytes * 2,
			.Array => return u.array_len * size(u.base_type(), ptr_bytes),
			.Tuple => {
				if u.fields.len == 0 {
					return 0;
				}
				let mut total usize = 0;
				let mut max_al usize = 1;
				for let mut p usize = 0; p < u.tuple_phys_to_log.len; p += 1 {
					let li = u.tuple_phys_to_log.data[p] cast usize;
					let fty = u.fields.data[li];
					let fsz = size(fty, ptr_bytes);
					let falign = align(fty, ptr_bytes);
					if falign > max_al {
						max_al = falign;
					}
					let rem = total % falign;
					if rem != 0 {
						total += falign - rem;
					}
					total += fsz;
				}
				let tail = total % max_al;
				if tail != 0 {
					total += max_al - tail;
				}
				return total;
			}
			.Struct => {
				let mut total usize = 0;
				let mut max_al usize = if (u.explicit_align > 1) {
					(u.explicit_align cast usize)
				} else {
					1
				};
				for let mut i usize = 0; i < u.fields.len; i += 1 {
					let fsz = size(u.fields.data[i], ptr_bytes);
					let falign = struct_field_align(u, i, ptr_bytes);
					if falign > max_al {
						max_al = falign;
					}
					let rem = total % falign;
					if rem != 0 {
						total += falign - rem;
					}
					total += fsz;
				}
				let tail = total % max_al;
				if tail != 0 {
					total += max_al - tail;
				}
				return total;
			}
			.Union => {
				let mut max_sz usize = 0;
				for let mut i usize = 0; i < u.fields.len; i += 1 {
					let fsz = size(u.fields.data[i], ptr_bytes);
					if fsz > max_sz {
						max_sz = fsz;
					}
				}
				let ualign = align(u, ptr_bytes);
				let tail = max_sz % ualign;
				if tail != 0 {
					max_sz += ualign - tail;
				}
				return max_sz;
			}
			_ => return ptr_bytes
		}
	}
}

mod str_buf {
	pub mod write {
		pub fn str(buf *mut u8, pos *mut usize, cap usize, s []u8) {
			let b [*]mut u8 = buf cast [*]mut u8;
			for let mut i usize = 0; i < s.len && *pos + i < cap; i += 1 {
				b[*pos + i] = s[i];
			}
			*pos += s.len;
		}

		pub fn uint(buf *mut u8, pos *mut usize, cap usize, mut v usize) {
			let mut tmp [24]u8;
			let mut n usize = 0;
			for n == 0 || v > 0 {
				n += 1;
				tmp[24 - n] = ('0' cast u8) + ((v % 10) cast u8);
				v /= 10;
			}
			str(buf, pos, cap, tmp[(24 - n)..24]);
		}
	}
}

/// Type formatting helpers.
pub mod format {
	/// Helper `type_into`.
	pub fn type_into(t ?*mut StType, buf *mut u8, pos *mut usize, cap usize) {
		if t == null {
			str_buf.write.str(buf, pos, cap, "<null>");
			return;
		}
		let u *mut StType = underlying(t);
		match u.kind {
			.Inferred => str_buf.write.str(buf, pos, cap, "_"),
			.Bool => str_buf.write.str(buf, pos, cap, "bool"),
			.UInt => {
				str_buf.write.str(buf, pos, cap, "u");
				str_buf.write.uint(buf, pos, cap, u.width cast usize);
			}
			.SInt => {
				str_buf.write.str(buf, pos, cap, "i");
				str_buf.write.uint(buf, pos, cap, u.width cast usize);
			}
			.Float => {
				str_buf.write.str(buf, pos, cap, "f");
				str_buf.write.uint(buf, pos, cap, u.width cast usize);
			}
			.Pointer => {
				if u.is_nullable {
					str_buf.write.str(buf, pos, cap, "?");
				}
				str_buf.write.str(buf, pos, cap, if u.is_many { "[*]" } else { "*" });
				if u.is_mutable {
					str_buf.write.str(buf, pos, cap, "mut ");
				}
				if u.is_volatile {
					str_buf.write.str(buf, pos, cap, "volatile ");
				}
				type_into(u.base_type(), buf, pos, cap);
			}
			.Array => {
				str_buf.write.str(buf, pos, cap, "[");
				if u.array_len_param != 0 {
					str_buf.write.str(buf, pos, cap, if u.name.len > 0 { u.name } else { "_" });
				} else {
					str_buf.write.uint(buf, pos, cap, u.array_len);
				}
				str_buf.write.str(buf, pos, cap, "]");
				type_into(u.base_type(), buf, pos, cap);
			}
			.Slice => {
				str_buf.write.str(buf, pos, cap, "[]");
				if u.is_mutable {
					str_buf.write.str(buf, pos, cap, "mut ");
				}
				if u.is_volatile {
					str_buf.write.str(buf, pos, cap, "volatile ");
				}
				type_into(u.base_type(), buf, pos, cap);
			}
			.Tuple => {
				str_buf.write.str(buf, pos, cap, "(");
				for let mut i usize = 0; i < u.fields.len; i += 1 {
					if i > 0 {
						str_buf.write.str(buf, pos, cap, ", ");
					}
					type_into(u.fields.data[i], buf, pos, cap);
				}
				if u.fields.len == 1 {
					str_buf.write.str(buf, pos, cap, ",");
				}
				str_buf.write.str(buf, pos, cap, ")");
			}
			.Struct | .Union | .Enum => {
				if u.generic_origin_name.len > 0 && u.generic_args.len > 0 {
					str_buf.write.str(buf, pos, cap, u.generic_origin_name);
					str_buf.write.str(buf, pos, cap, "<");
					for let mut gi usize = 0; gi < u.generic_args.len; gi += 1 {
						if gi > 0 {
							str_buf.write.str(buf, pos, cap, ", ");
						}
						type_into(u.generic_args.data[gi], buf, pos, cap);
					}
					str_buf.write.str(buf, pos, cap, ">");
				} else {
					str_buf.write.str(
						buf,
						pos,
						cap,
						if u.name.len > 0 { u.name } else { "<anon>" }
					);
				}
			}
			.Function => {
				if u.is_pure {
					str_buf.write.str(buf, pos, cap, "$fn.pure ");
				}
				if u.fn_abi == .C {
					str_buf.write.str(buf, pos, cap, "$fn.abi(c) ");
				}
				str_buf.write.str(buf, pos, cap, "fn(");
				for let mut i usize = 0; i < u.fn_params.len; i += 1 {
					if i > 0 {
						str_buf.write.str(buf, pos, cap, ", ");
					}
					type_into(u.fn_params.data[i], buf, pos, cap);
				}
				if u.fn_variadic {
					str_buf.write.str(
						buf,
						pos,
						cap,
						if u.fn_params.len > 0 { ", ..." } else { "..." }
					);
				}
				str_buf.write.str(buf, pos, cap, ") ");
				type_into(u.return_type(), buf, pos, cap);
			}
			.Type => str_buf.write.str(buf, pos, cap, "type"),
			.Module => str_buf.write.str(buf, pos, cap, "module"),
			.VaList => str_buf.write.str(buf, pos, cap, "va_list"),
			.SelfType => str_buf.write.str(buf, pos, cap, "Self"),
			.TypeParam => str_buf.write.str(
				buf,
				pos,
				cap,
				if u.name.len > 0 { u.name } else { "T" }
			),
			.Never => str_buf.write.str(buf, pos, cap, "never"),
			.IntLit => str_buf.write.str(buf, pos, cap, "integer literal"),
			.FloatLit => str_buf.write.str(buf, pos, cap, "floating-point literal"),
			.Opaque => str_buf.write.str(
				buf,
				pos,
				cap,
				if u.name.len > 0 { u.name } else { "opaque" }
			),
			_ => str_buf.write.str(buf, pos, cap, "<type>")
		}
	}

	/// Formats a type without truncation in the supplied arena.
	pub fn in_arena(t ?*mut StType, arena *mut front.aosoa.NodeArena) []u8 {
		let mut scratch u8 = 0;
		let mut size usize = 0;
		type_into(t, &scratch, &size, 0);
		format(t, front.aosoa.arena_mem.alloc(arena, size), size)
	}
}

/// Executes `format` (format type).
pub fn format(t ?*mut StType, buf *mut u8, cap usize) []u8 {
	let mut pos usize = 0;
	format.type_into(t, buf, &pos, cap);
	(buf cast [*]u8)[0..(if pos < cap { pos } else { cap })]
}

/// Reports whether `t` contains any inferred `_` placeholder.
pub fn contains_inferred(t ?*StType) bool {
	if t == null {
		return false;
	}
	match t.kind {
		.Inferred => return true,
		.Pointer | .Slice | .Array => return contains_inferred(t.base_type()),
		.Function => {
			if contains_inferred(t.return_type()) {
				return true;
			}
			for let mut i usize = 0; i < t.fn_params.len; i += 1 {
				if contains_inferred(t.fn_params.data[i]) {
					return true;
				}
			}
			return false;
		}
		.Tuple => {
			for let mut i usize = 0; i < t.fields.len; i += 1 {
				if contains_inferred(t.fields.data[i]) {
					return true;
				}
			}
			return false;
		}
		.Struct | .Union | .Enum => {
			for let mut i usize = 0; i < t.generic_args.len; i += 1 {
				if contains_inferred(t.generic_args.data[i]) {
					return true;
				}
			}
			return false;
		}
		_ => return false
	}
}

/// Reports whether `t` contains any abstract generic or inferred type.
pub fn has_abstract(t ?*StType) bool {
	if t == null {
		return false;
	}
	match t.kind {
		.TypeParam | .SelfType | .Inferred => return true,
		.UInt | .SInt | .Float => return t.width == 0,
		.Array => return t.array_len_param != 0 || has_abstract(t.base_type()),
		.Pointer | .Slice | .TypeBinding => return has_abstract(t.base_type()),
		.Function => {
			if has_abstract(t.return_type()) {
				return true;
			}
			for let mut i usize = 0; i < t.fn_params.len; i += 1 {
				if has_abstract(t.fn_params.data[i]) {
					return true;
				}
			}
			return false;
		}
		.Tuple => {
			for let mut i usize = 0; i < t.fields.len; i += 1 {
				if has_abstract(t.fields.data[i]) {
					return true;
				}
			}
			return false;
		}
		.Struct | .Union | .Enum => {
			for let mut i usize = 0; i < t.generic_args.len; i += 1 {
				if has_abstract(t.generic_args.data[i]) {
					return true;
				}
			}
			return false;
		}
		_ => return false
	}
}
