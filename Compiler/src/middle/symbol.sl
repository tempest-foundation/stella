mod middle.symbol;
import "front/aosoa.sl";
import "front/log.sl";
import "middle/types.sl";
import "std/hash.sl";
import "std/mem.sl";
import "std/str.sl";

/// Enumerates `SymKind` variants.
pub enum SymKind u8 {
	Mod,
	Var,
	Const,
	Fn,
	Struct,
	Union,
	TypeBinding,
	Param,
	Enum,
	Trait
}

/// Represents the `Symbol` data structure.
pub struct Symbol {
	/// Stores the `kind` field (kind).
	pub kind SymKind,
	/// Stores the `simple` field (simple).
	pub simple []u8,
	/// Stores the `mangled` field (mangled).
	pub mangled []u8,
	/// Stores the `mod_path` field (mod path).
	pub mod_path front.aosoa.ValList<[]u8>,
	/// Stores the `ty` field (ty).
	pub ty ?*mut middle.types.StType,
	/// Stores the `mod_decl` field (mod decl).
	pub mod_decl front.aosoa.ModDeclId,
	/// Stores the `fn_decl` field (fn decl).
	pub fn_decl front.aosoa.FnDeclId,
	/// Stores the `st` field (st).
	pub st front.aosoa.StructDeclId,
	/// Stores the `un` field (un).
	pub un front.aosoa.UnionDeclId,
	/// Stores the `tb` field (tb).
	pub tb front.aosoa.TypeBindingDeclId,
	/// Stores the `en` field (en).
	pub en front.aosoa.EnumDeclId,
	/// Stores the `trait_decl` field (trait decl).
	pub trait_decl front.aosoa.TraitDeclId,
	/// Stores the `glob` field (glob).
	pub glob front.aosoa.GlobalDeclId,
	/// Stores the `is_pub` field (is pub).
	pub is_pub bool,
	/// Stores the `is_imported` field (is imported).
	pub is_imported bool,
	/// Stores the `is_mutable` field (is mutable).
	pub is_mutable bool,
	/// Stores whether this local symbol has `static` storage duration.
	pub is_static bool,
	/// Stores whether this immutable local pointer is strictly derived from local storage.
	pub is_local_ptr bool,
	/// Stores the `used` field (used).
	pub used bool,
	/// Stores the `loc` field (loc).
	pub loc front.log.SourceLoc,
	/// Stores the `has_const_value` field (has const value).
	pub has_const_value bool,
	/// Indicates an immutable runtime view of an expansion counter.
	pub is_expansion_binding bool,
	/// Runtime loop whose initializer declared this symbol.
	pub runtime_loop front.aosoa.StmtId,
	/// Stores the `const_value_is_float` field (const value is float).
	pub const_value_is_float bool,
	/// Indicates `comptime_str_val` holds a compile-time `[]u8` constant.
	pub const_value_is_str bool,
	/// Stores the `const_bool_val` field (const bool val).
	pub const_bool_val bool,
	/// Stores the `const_int_val` field (const int val).
	pub const_int_val u64,
	/// Stores the `const_flt_val` field (const flt val).
	pub const_flt_val f64,
	/// Stores the `comptime_str_val` field (comptime str val).
	pub comptime_str_val []u8,
	/// Stores the `comptime_type_value` field (comptime type value).
	pub comptime_type_value ?*mut middle.types.StType,
	/// Stores the `inferred_var` field (inferred var).
	pub inferred_var front.aosoa.VarDeclId,
	/// Stores the local variable declaration ID when applicable.
	pub local_var front.aosoa.VarDeclId,
	/// Stores the caller argument expression when bound as a macro parameter.
	pub macro_arg_expr front.aosoa.ExprId,
	/// Scope depth at the macro call site for hygienic `@syn.stringify` expansion.
	pub macro_arg_scope_depth usize
}

/// Symbol-mangling helpers.
pub mod mangle {
	/// Resolves an external (unmangled) symbol name, honoring `$link.name`.
	pub fn extern_name(
		ctx ?*mut front.aosoa.AoSoAContext,
		name []u8,
		attrs front.aosoa.SpanU32
	) []u8 {
		if ctx != null && attrs.len > 0 {
			for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
				let a front.aosoa.AttrId = .{ raw = ctx.span_get(attrs, i) };
				if !ctx.attr_negated(a) && std.str.eq(ctx.attr_name(a), "link.name") {
					if ctx.attr_arg_count(a) > 0 {
						return ctx.attr_arg(a, 0);
					}
					return name;
				}
			}
		}
		name
	}

	/// Mangles `name` under `mod_path`, honoring `$link.name` when present.
	pub fn symbol_name(
		ctx ?*mut front.aosoa.AoSoAContext,
		mod_path ?*front.aosoa.ValList<[]u8>,
		name []u8,
		attrs front.aosoa.SpanU32
	) []u8 {
		if ctx != null && attrs.len > 0 {
			for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
				let a front.aosoa.AttrId = .{ raw = ctx.span_get(attrs, i) };
				if !ctx.attr_negated(a) && std.str.eq(ctx.attr_name(a), "link.name") {
					if ctx.attr_arg_count(a) > 0 {
						return ctx.attr_arg(a, 0);
					}
					return name;
				}
			}
		}
		if ctx == null {
			return name;
		}
		let mut total = 3 + name.len;
		if mod_path != null {
			for let mut i usize = 0; i < mod_path.len; i += 1 {
				total += mod_path.data[i].len + 1;
			}
		}
		let buf ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(&ctx.arena, total) cast ?[*]mut u8;
		if buf == null {
			return name;
		}
		buf[0] = 's' cast u8;
		buf[1] = 't' cast u8;
		buf[2] = '$' cast u8;
		let mut pos usize = 3;
		if mod_path != null {
			for let mut i usize = 0; i < mod_path.len; i += 1 {
				let seg []u8 = mod_path.data[i];
				if seg.len > 0 {
					std.mem.copy((&buf[pos]) cast [*]mut u8, seg.ptr, seg.len);
					pos += seg.len;
				}
				buf[pos] = '.' cast u8;
				pos += 1;
			}
		}
		if name.len > 0 {
			std.mem.copy((&buf[pos]) cast [*]mut u8, name.ptr, name.len);
		}
		buf[0..total]
	}

	/// Mangles a file-private global symbol with a hash of its source file basename.
	pub fn private_global(
		arena *mut front.aosoa.NodeArena,
		base []u8,
		file_path []u8
	) []u8 {
		// Extract basename so symbol identity is invariant to directory relocation
		let mut start usize = 0;
		for let mut i usize = 0; i < file_path.len; i += 1 {
			if file_path[i] == ('/' cast u8) || file_path[i] == ('\\' cast u8) {
				start = i + 1;
			}
		}
		let h = std.hash.fnv.v1a.bits32.hash(file_path[start..file_path.len]);
		let total = base.len + 6 + 8;
		let buf ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(arena, total) cast ?[*]mut u8;
		if buf == null {
			return base;
		}
		if base.len > 0 {
			std.mem.copy(buf, base.ptr, base.len);
		}
		let mut pos = base.len;
		buf[pos] = '#' cast u8;
		pos += 1;
		buf[pos] = 'p' cast u8;
		pos += 1;
		buf[pos] = 'r' cast u8;
		pos += 1;
		buf[pos] = 'i' cast u8;
		pos += 1;
		buf[pos] = 'v' cast u8;
		pos += 1;
		buf[pos] = ':' cast u8;
		pos += 1;
		for let mut d u32 = 0; d < 8; d += 1 {
			let nib = ((h >> ((7 - d) * 4)) & 0xF) cast u8;
			buf[pos] = if nib < 10 {
				(('0' cast u8) + nib)
			} else {
				(('a' cast u8) + (nib - 10))
			};
			pos += 1;
		}
		buf[0..total]
	}
}

mod mbuf {
	pub fn push(
		arena *mut front.aosoa.NodeArena,
		b *mut [*]mut u8,
		l *mut usize,
		c *mut usize,
		s []u8
	) {
		if s.len == 0 {
			return;
		}
		for *l + s.len > *c {
			let nc usize = if *c == 0 { 64 } else { *c * 2 };
			let nb ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(arena, nc) cast ?[*]mut u8;
			if nb == null {
				return;
			}
			if *l > 0 {
				std.mem.copy(nb, *b, *l);
			}
			*b = nb;
			*c = nc;
		}
		std.mem.copy((&((*b)[*l])) cast [*]mut u8, s.ptr, s.len);
		*l += s.len;
	}

	pub fn push_u64(
		arena *mut front.aosoa.NodeArena,
		b *mut [*]mut u8,
		l *mut usize,
		c *mut usize,
		mut v u64
	) {
		let mut tmp [24]u8;
		let mut tp usize = 0;
		if v == 0 {
			tmp[0] = '0' cast u8;
			tp = 1;
		} else {
			for v > 0 {
				tmp[tp] = ('0' cast u64 + (v % 10)) cast u8;
				tp += 1;
				v /= 10;
			}
		}
		for tp > 0 {
			tp -= 1;
			push(arena, b, l, c, tmp[tp..(tp + 1)]);
		}
	}
}

fn mangle_type_into(
	arena *mut front.aosoa.NodeArena,
	b *mut [*]mut u8,
	l *mut usize,
	c *mut usize,
	ty ?*mut middle.types.StType
) {
	if ty == null {
		mbuf.push(arena, b, l, c, "unk");
		return;
	}
	let t *mut middle.types.StType = middle.types.underlying(ty);
	match t.kind {
		.Tuple => {
			if t.fields.len == 0 {
				mbuf.push(arena, b, l, c, "unit");
			} else {
				mbuf.push(arena, b, l, c, "tup");
				mbuf.push_u64(arena, b, l, c, t.fields.len cast u64);
				for let mut i usize = 0; i < t.fields.len; i += 1 {
					mbuf.push(arena, b, l, c, "_");
					mangle_type_into(arena, b, l, c, t.fields.data[i]);
				}
			}
		}
		.Never => mbuf.push(arena, b, l, c, "never"),
		.Bool => mbuf.push(arena, b, l, c, "bool"),
		.UInt => {
			if std.str.eq(t.name, "usize") {
				mbuf.push(arena, b, l, c, "usize");
			} else {
				mbuf.push(arena, b, l, c, "u");
				mbuf.push_u64(arena, b, l, c, t.width cast u64);
			}
		}
		.SInt => {
			if std.str.eq(t.name, "isize") {
				mbuf.push(arena, b, l, c, "isize");
			} else {
				mbuf.push(arena, b, l, c, "i");
				mbuf.push_u64(arena, b, l, c, t.width cast u64);
			}
		}
		.Float => {
			mbuf.push(arena, b, l, c, "f");
			mbuf.push_u64(arena, b, l, c, t.width cast u64);
		}
		.Pointer => {
			if t.is_nullable {
				mbuf.push(arena, b, l, c, "?");
			}
			mbuf.push(arena, b, l, c, "*");
			if t.is_mutable || t.is_volatile {
				if t.is_mutable {
					mbuf.push(arena, b, l, c, "m");
				}
				if t.is_volatile {
					mbuf.push(arena, b, l, c, "v");
				}
				mbuf.push(arena, b, l, c, ":");
			}
			mangle_type_into(arena, b, l, c, t.base_type());
		}
		.Array => {
			mbuf.push(arena, b, l, c, "[");
			mbuf.push_u64(arena, b, l, c, t.array_len cast u64);
			mbuf.push(arena, b, l, c, "]");
			mangle_type_into(arena, b, l, c, t.base_type());
		}
		.Slice => {
			mbuf.push(arena, b, l, c, "[]");
			if t.is_mutable || t.is_volatile {
				if t.is_mutable {
					mbuf.push(arena, b, l, c, "m");
				}
				if t.is_volatile {
					mbuf.push(arena, b, l, c, "v");
				}
				mbuf.push(arena, b, l, c, ":");
			}
			mangle_type_into(arena, b, l, c, t.base_type());
		}
		.Struct | .Union | .Enum | .Opaque => {
			let n []u8 = if t.mangled_name.len > 0 { t.mangled_name } else { t.name };
			if n.len >= 3 && n[0] == 's' && n[1] == 't' && n[2] == '$' {
				mbuf.push(arena, b, l, c, n[3..n.len]);
			} else {
				mbuf.push(arena, b, l, c, n);
			}
		}
		.Function => {
			mbuf.push(
				arena,
				b,
				l,
				c,
				if t.fn_abi == middle.types.AbiKind.C { "abi(C)fn(" } else { "fn(" }
			);
			for let mut i usize = 0; i < t.fn_params.len; i += 1 {
				if i > 0 {
					mbuf.push(arena, b, l, c, ",");
				}
				mangle_type_into(arena, b, l, c, t.fn_params.data[i]);
			}
			if t.fn_variadic {
				if t.fn_params.len > 0 {
					mbuf.push(arena, b, l, c, ",");
				}
				mbuf.push(arena, b, l, c, "...");
			}
			mbuf.push(arena, b, l, c, ")->");
			mangle_type_into(arena, b, l, c, t.return_type());
		}
		.VaList => mbuf.push(arena, b, l, c, "@va.list"),
		.Poison => mbuf.push(arena, b, l, c, "poison"),
		.Type => mbuf.push(arena, b, l, c, "type"),
		.SelfType => mbuf.push(arena, b, l, c, "Self"),
		.TypeParam => mbuf.push(arena, b, l, c, if t.name.len > 0 { t.name } else { "T" }),
		_ => mbuf.push(arena, b, l, c, "unk")
	}
}

/// Mangels a function symbol with its parameter signature (`st$mod.fn(t1,t2)`).
pub mod mangle {
	/// Mangels a function symbol with its parameter signature (`st$mod.fn(t1,t2)`).
	pub fn fn_with_sig(
		ctx ?*mut front.aosoa.AoSoAContext,
		mod_path ?*front.aosoa.ValList<[]u8>,
		name []u8,
		fn_ty ?*mut middle.types.StType,
		attrs front.aosoa.SpanU32
	) []u8 {
		if ctx != null && attrs.len > 0 {
			for let mut i usize = 0; i < (attrs.len cast usize); i += 1 {
				let a front.aosoa.AttrId = .{ raw = ctx.span_get(attrs, i) };
				if !ctx.attr_negated(a) && std.str.eq(ctx.attr_name(a), "link.name") {
					return middle.symbol.mangle.symbol_name(ctx, mod_path, name, attrs);
				}
			}
		}
		let base []u8 = middle.symbol.mangle.symbol_name(ctx, mod_path, name, attrs);
		if ctx == null {
			return base;
		}
		let empty = front.aosoa.ValList<u8>.empty();
		let mut buf [*]mut u8 = empty.data;
		let mut len usize = 0;
		let mut cap usize = 0;
		mbuf.push(&ctx.arena, &buf, &len, &cap, base);
		mbuf.push(&ctx.arena, &buf, &len, &cap, "(");
		if fn_ty != null {
			let fu *mut middle.types.StType = middle.types.underlying(fn_ty);
			if fu.kind == middle.types.TypeKind.Function {
				for let mut i usize = 0; i < fu.fn_params.len; i += 1 {
					if i > 0 {
						mbuf.push(&ctx.arena, &buf, &len, &cap, ",");
					}
					mangle_type_into(&ctx.arena, &buf, &len, &cap, fu.fn_params.data[i]);
				}
				if fu.fn_variadic {
					if fu.fn_params.len > 0 {
						mbuf.push(&ctx.arena, &buf, &len, &cap, ",");
					}
					mbuf.push(&ctx.arena, &buf, &len, &cap, "...");
				}
			}
		}
		mbuf.push(&ctx.arena, &buf, &len, &cap, ")");
		if len > 0 {
			return buf[0..len];
		}
		base
	}
}

impl Symbol {
	/// Creates a default-initialized `Symbol` of `kind` with `name` at `loc`.
	pub fn new(kind SymKind, name []u8, loc front.log.SourceLoc) Symbol {
		.{
			kind = kind,
			simple = name,
			mangled = name,
			mod_path = front.aosoa.ValList<[]u8>.empty(),
			ty = null,
			mod_decl = front.aosoa.null_id.decl.MOD,
			fn_decl = front.aosoa.null_id.decl.FN,
			st = front.aosoa.null_id.decl.STRUCT,
			un = front.aosoa.null_id.decl.UNION,
			tb = front.aosoa.null_id.decl.TYPE_BINDING,
			en = front.aosoa.null_id.decl.ENUM,
			trait_decl = front.aosoa.null_id.decl.TRAIT,
			glob = front.aosoa.null_id.decl.GLOBAL,
			is_pub = false,
			is_imported = false,
			is_mutable = true,
			is_static = false,
			is_local_ptr = false,
			used = false,
			loc = loc,
			has_const_value = false,
			is_expansion_binding = false,
			runtime_loop = front.aosoa.null_id.STMT,
			const_value_is_float = false,
			const_value_is_str = false,
			const_bool_val = false,
			const_int_val = 0,
			const_flt_val = 0.0,
			comptime_str_val = "",
			comptime_type_value = null,
			inferred_var = front.aosoa.null_id.decl.VAR,
			local_var = front.aosoa.null_id.decl.VAR,
			macro_arg_expr = front.aosoa.null_id.EXPR,
			macro_arg_scope_depth = 0
		}
	}
}

/// Represents the `Scope` data structure.
pub struct Scope {
	/// Stores the `entries` field (entries).
	pub entries front.aosoa.PtrList<Symbol>,
	/// Open-addressing hash index for `entries` (stores index + 1; 0 = empty).
	pub buckets [*]mut usize,
	/// Capacity of `buckets` (power of 2).
	pub bucket_cap usize
}

mod scope {
	pub fn rehash(arena *mut front.aosoa.NodeArena, s *mut Scope, new_cap usize) {
		let raw ?[*]mut u8 =
			front.aosoa.arena_mem.try_alloc(arena, new_cap * @of.size(usize)) cast ?[*]mut u8;
		if raw == null {
			s.bucket_cap = 0;
			return;
		}
		std.mem.set(raw, 0, new_cap * @of.size(usize));
		let buckets [*]mut usize = raw cast [*]mut usize;
		let mask = new_cap - 1;
		for let mut i usize = 0; i < s.entries.len; i += 1 {
			let sym *mut Symbol = s.entries.data[i];
			let mut idx usize = (std.hash.fnv.v1a.bits32.hash(sym.simple) cast usize) & mask;
			let mut found = false;
			for buckets[idx] != 0 {
				let existing *mut Symbol = s.entries.data[buckets[idx] - 1];
				if std.str.eq(existing.simple, sym.simple) {
					found = true;
					break;
				}
				idx = (idx + 1) & mask;
			}
			if !found {
				buckets[idx] = i + 1;
			}
		}
		s.buckets = buckets;
		s.bucket_cap = new_cap;
	}

	pub fn index_push(
		arena *mut front.aosoa.NodeArena,
		s *mut Scope,
		sym *mut Symbol,
		slot_idx usize
	) {
		if s.bucket_cap == 0 {
			if s.entries.len < 16 {
				return;
			}
			let mut new_cap usize = 64;
			for new_cap / 2 < s.entries.len {
				new_cap *= 2;
			}
			rehash(arena, s, new_cap);
			return;
		}
		if (s.entries.len * 2) > s.bucket_cap {
			rehash(arena, s, s.bucket_cap * 2);
			return;
		}
		let mask = s.bucket_cap - 1;
		let mut idx usize = (std.hash.fnv.v1a.bits32.hash(sym.simple) cast usize) & mask;
		for s.buckets[idx] != 0 {
			let existing *mut Symbol = s.entries.data[s.buckets[idx] - 1];
			if std.str.eq(existing.simple, sym.simple) {
				return;
			}
			idx = (idx + 1) & mask;
		}
		s.buckets[idx] = slot_idx + 1;
	}

	pub fn lookup_in(s *Scope, name []u8) ?*mut Symbol {
		if s.bucket_cap > 0 {
			let mask = s.bucket_cap - 1;
			let mut idx usize = (std.hash.fnv.v1a.bits32.hash(name) cast usize) & mask;
			for s.buckets[idx] != 0 {
				let sym *mut Symbol = s.entries.data[s.buckets[idx] - 1];
				if std.str.eq(sym.simple, name) {
					return sym;
				}
				idx = (idx + 1) & mask;
			}
			return null;
		}
		for let mut i usize = 0; i < s.entries.len; i += 1 {
			let sym *mut Symbol = s.entries.data[i];
			if std.str.eq(sym.simple, name) {
				return sym;
			}
		}
		null
	}
}

/// Represents the `ScopeStack` data structure.
pub struct ScopeStack {
	/// Stores the `arena` field (arena).
	pub arena *mut front.aosoa.NodeArena,
	/// Stores the `scopes` field (scopes).
	pub scopes front.aosoa.PtrList<Scope>
}

impl ScopeStack {
	/// Initializes an empty `ScopeStack` backed by `arena`.
	pub fn init(arena *mut front.aosoa.NodeArena) ScopeStack {
		.{
			arena = arena,
			scopes = front.aosoa.PtrList<Scope>.empty()
		}
	}

	/// Pushes a new lexical scope onto the stack.
	pub fn enter(self *mut ScopeStack) bool {
		let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(self.arena, @of.size(Scope));
		if raw == null {
			return false;
		}
		let s *mut Scope = raw cast *mut Scope;
		let empty_buckets = front.aosoa.ValList<usize>.empty();
		*s = .{
			entries = front.aosoa.PtrList<Symbol>.empty(),
			buckets = empty_buckets.data,
			bucket_cap = 0
		};
		self.scopes.push(self.arena, s)
	}

	/// Executes `leave` (leave).
	pub fn leave(self *mut ScopeStack) {
		if self.scopes.len == 0 {
			return;
		}
		self.scopes.len -= 1;
		let s *mut Scope = self.scopes.data[self.scopes.len];
		// AST nodes retain pointers to arena-owned symbols for code generation.
		s.entries.free_array();
		s.bucket_cap = 0;
	}

	/// Executes `lookup_current` (lookup current).
	pub fn lookup_current(self *ScopeStack, name []u8) ?*mut Symbol {
		if self.scopes.len == 0 {
			return null;
		}
		scope.lookup_in(self.scopes.data[self.scopes.len - 1], name)
	}

	/// Executes `lookup_local` (lookup local).
	pub fn lookup_local(self *ScopeStack, name []u8, min_depth usize) ?*mut Symbol {
		let mut i = self.scopes.len;
		for i > min_depth {
			i -= 1;
			let sym ?*mut Symbol = scope.lookup_in(self.scopes.data[i], name);
			if sym != null {
				return sym;
			}
		}
		null
	}

	/// Looks up `name` in scopes strictly below `max_depth`.
	pub fn lookup_below(self *ScopeStack, name []u8, max_depth usize) ?*mut Symbol {
		let mut i = if max_depth < self.scopes.len { max_depth } else { self.scopes.len };
		for i > 0 {
			i -= 1;
			let sym ?*mut Symbol = scope.lookup_in(self.scopes.data[i], name);
			if sym != null {
				return sym;
			}
		}
		null
	}

	/// Executes `lookup` (lookup).
	pub fn lookup(self *ScopeStack, name []u8) ?*mut Symbol {
		let mut i = self.scopes.len;
		for i > 0 {
			i -= 1;
			let sym ?*mut Symbol = scope.lookup_in(self.scopes.data[i], name);
			if sym != null {
				return sym;
			}
		}
		null
	}

	/// Defines `sym` in the current scope, replacing an imported symbol of the same name.
	pub fn define_or_replace_imported(self *mut ScopeStack, sym Symbol) ?*mut Symbol {
		if self.scopes.len == 0 {
			return null;
		}
		let s *mut Scope = self.scopes.data[self.scopes.len - 1];
		for let mut i usize = 0; i < s.entries.len; i += 1 {
			let existing *mut Symbol = s.entries.data[i];
			if std.str.eq(existing.simple, sym.simple) {
				if !existing.is_imported {
					return null;
				}
				let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(self.arena, @of.size(Symbol));
				if raw == null {
					return null;
				}
				let ptr *mut Symbol = raw cast *mut Symbol;
				*ptr = sym;
				s.entries.data[i] = ptr;
				return ptr;
			}
		}
		self.define(sym)
	}

	/// Executes `define_overload` (define overload).
	pub fn define_overload(self *mut ScopeStack, sym Symbol) ?*mut Symbol {
		if self.scopes.len == 0 {
			return null;
		}
		let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(self.arena, @of.size(Symbol));
		if raw == null {
			return null;
		}
		let ptr *mut Symbol = raw cast *mut Symbol;
		*ptr = sym;
		let s *mut Scope = self.scopes.data[self.scopes.len - 1];
		let idx = s.entries.len;
		let _ = s.entries.push(self.arena, ptr);
		scope.index_push(self.arena, s, ptr, idx);
		ptr
	}

	/// Rebinds `sym` in the innermost scope containing `sym.simple` to a fresh arena-allocated
	/// copy.
	pub fn rebind(self *mut ScopeStack, sym Symbol) ?*mut Symbol {
		let mut si = self.scopes.len;
		for si > 0 {
			si -= 1;
			let s *mut Scope = self.scopes.data[si];
			for let mut i usize = 0; i < s.entries.len; i += 1 {
				let existing *mut Symbol = s.entries.data[i];
				if std.str.eq(existing.simple, sym.simple) {
					let raw ?*mut u8 =
						front.aosoa.arena_mem.try_alloc(self.arena, @of.size(Symbol));
					if raw == null {
						return null;
					}
					let ptr *mut Symbol = raw cast *mut Symbol;
					*ptr = sym;
					s.entries.data[i] = ptr;
					return ptr;
				}
			}
		}
		null
	}

	/// Executes `define` (define).
	pub fn define(self *mut ScopeStack, sym Symbol) ?*mut Symbol {
		if self.scopes.len == 0 {
			return null;
		}
		if self.lookup_current(sym.simple) != null {
			return null;
		}
		let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(self.arena, @of.size(Symbol));
		if raw == null {
			return null;
		}
		let ptr *mut Symbol = raw cast *mut Symbol;
		*ptr = sym;
		let s *mut Scope = self.scopes.data[self.scopes.len - 1];
		let idx = s.entries.len;
		let _ = s.entries.push(self.arena, ptr);
		scope.index_push(self.arena, s, ptr, idx);
		ptr
	}

	/// Executes `free` (free).
	pub fn free(self *mut ScopeStack) {
		for self.scopes.len > 0 {
			self.leave();
		}
		self.scopes.free_array();
	}
}
