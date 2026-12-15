mod middle.sema.validation;
import "front/aosoa.sl";
import "front/log.sl";
import "front/token.sl";
import "middle/resolver.sl";
import "middle/sema/const_eval.sl";
import "middle/sema/control_flow.sl";
import "middle/sema/generics.sl";
import "middle/symbol.sl";
import "middle/types.sl";
import "std/hash.sl";
import "std/mem.sl";
import "std/str.sl";

fn hash_id(id u32) usize {
	let mut x = id;
	x = (x ^ (x >> 16)) *% 0x45d9f3b;
	x = (x ^ (x >> 16)) *% 0x45d9f3b;
	x = x ^ (x >> 16);
	x cast usize
}

impl SemaContext {
	fn rehash_imp_name(self *mut SemaContext, new_cap usize) {
		let raw *mut u8 = front.aosoa.arena_mem.alloc(&self.aosoa.arena, new_cap * @of.size(isize));
		let buckets [*]mut isize = raw cast [*]mut isize;
		for let mut i usize = 0; i < new_cap; i += 1 {
			buckets[i] = -1;
		}
		let mask = new_cap - 1;
		for let mut i usize = 0; i < self.imported_syms.len; i += 1 {
			let sym *mut middle.symbol.Symbol = self.imported_syms.data[i].sym;
			let b usize = (std.hash.fnv.v1a.bits32.hash(sym.simple) cast usize) & mask;
			self.imp_name_next.data[i] = buckets[b];
			buckets[b] = i cast isize;
		}
		self.imp_name_buckets = buckets;
		self.imp_name_bucket_cap = new_cap;
	}

	fn rehash_imp_fn(self *mut SemaContext, new_cap usize) {
		let raw *mut u8 = front.aosoa.arena_mem.alloc(&self.aosoa.arena, new_cap * @of.size(isize));
		let buckets [*]mut isize = raw cast [*]mut isize;
		for let mut i usize = 0; i < new_cap; i += 1 {
			buckets[i] = -1;
		}
		let mask = new_cap - 1;
		for let mut i usize = 0; i < self.imported_syms.len; i += 1 {
			let sym *mut middle.symbol.Symbol = self.imported_syms.data[i].sym;
			if sym.fn_decl.is_valid() {
				let b usize = hash_id(sym.fn_decl.raw) & mask;
				self.imp_fn_next.data[i] = buckets[b];
				buckets[b] = i cast isize;
			} else {
				self.imp_fn_next.data[i] = -1;
			}
		}
		self.imp_fn_buckets = buckets;
		self.imp_fn_bucket_cap = new_cap;
	}

	/// Appends `qs` to `self.imported_syms` and updates hash indices.
	pub fn add_imported_sym(self *mut SemaContext, qs QualifiedSym) {
		let idx = self.imported_syms.len;
		let _ = self.imported_syms.push(&self.aosoa.arena, qs);
		let _ = self.imp_name_next.push(&self.aosoa.arena, -1);
		let _ = self.imp_fn_next.push(&self.aosoa.arena, -1);

		if self.imp_name_bucket_cap == 0 || self.imported_syms.len > self.imp_name_bucket_cap {
			let new_cap usize = if self.imp_name_bucket_cap == 0 {
				512
			} else {
				self.imp_name_bucket_cap * 2
			};
			self.rehash_imp_name(new_cap);
		} else {
			let mask = self.imp_name_bucket_cap - 1;
			let b usize = (std.hash.fnv.v1a.bits32.hash(qs.sym.simple) cast usize) & mask;
			self.imp_name_next.data[idx] = self.imp_name_buckets[b];
			self.imp_name_buckets[b] = idx cast isize;
		}

		if self.imp_fn_bucket_cap == 0 || self.imported_syms.len > self.imp_fn_bucket_cap {
			let new_cap usize = if self.imp_fn_bucket_cap == 0 {
				512
			} else {
				self.imp_fn_bucket_cap * 2
			};
			self.rehash_imp_fn(new_cap);
		} else if qs.sym.fn_decl.is_valid() {
			let mask = self.imp_fn_bucket_cap - 1;
			let b usize = hash_id(qs.sym.fn_decl.raw) & mask;
			self.imp_fn_next.data[idx] = self.imp_fn_buckets[b];
			self.imp_fn_buckets[b] = idx cast isize;
		}
	}

	/// Executes `lookup_fn_by_decl` (lookup fn by decl).
	pub fn lookup_fn_by_decl(
		self *SemaContext,
		mod_path ?*front.aosoa.ValList<[]u8>,
		fn_d front.aosoa.FnDeclId
	) ?*mut middle.symbol.Symbol {
		if fn_d.is_null() {
			return null;
		}
		if self.imp_fn_bucket_cap > 0 {
			let mask = self.imp_fn_bucket_cap - 1;
			let b usize = hash_id(fn_d.raw) & mask;
			let mut cur = self.imp_fn_buckets[b];
			for cur >= 0 {
				let qs = self.imported_syms.data[cur];
				if qs.sym.fn_decl.eq(fn_d) {
					if mod_path == null {
						return qs.sym;
					} else if qs.mod_path.len == mod_path.len {
						return qs.sym;
					}
				}
				cur = self.imp_fn_next.data[cur];
			}
		} else {
			for let mut i usize = 0; i < self.imported_syms.len; i += 1 {
				let qs = self.imported_syms.data[i];
				if qs.sym.fn_decl.eq(fn_d) {
					if mod_path == null {
						return qs.sym;
					} else if qs.mod_path.len == mod_path.len {
						return qs.sym;
					}
				}
			}
		}
		if self.scopes.scopes.len > 0 {
			let root *middle.symbol.Scope = self.scopes.scopes.data[0];
			for let mut i usize = 0; i < root.entries.len; i += 1 {
				let es *mut middle.symbol.Symbol = root.entries.data[i];
				if es.fn_decl.eq(fn_d) {
					return es;
				}
			}
		}
		null
	}

	/// Executes `lookup_in_mod` (lookup in mod).
	pub fn lookup_in_mod(
		self *SemaContext,
		mod_path ?*front.aosoa.ValList<[]u8>,
		name []u8
	) ?*mut middle.symbol.Symbol {
		if mod_path == null || mod_path.len == 0 {
			return null;
		}
		if self.imp_name_bucket_cap > 0 {
			let mask = self.imp_name_bucket_cap - 1;
			let b usize = (std.hash.fnv.v1a.bits32.hash(name) cast usize) & mask;
			let mut cur = self.imp_name_buckets[b];
			for cur >= 0 {
				let qs = self.imported_syms.data[cur];
				if qs.mod_path.len == mod_path.len && std.str.eq(qs.sym.simple, name) {
					let mut matched = true;
					for let mut j usize = 0; j < mod_path.len; j += 1 {
						if !std.str.eq(qs.mod_path.data[j], mod_path.data[j]) {
							matched = false;
							break;
						}
					}
					if matched && self.is_qualified_sym_visible(&qs) {
						return qs.sym;
					}
				}
				cur = self.imp_name_next.data[cur];
			}
			return null;
		}
		for let mut i usize = 0; i < self.imported_syms.len; i += 1 {
			let qs = self.imported_syms.data[i];
			if !std.str.eq(qs.sym.simple, name) {
				continue;
			}
			if qs.mod_path.len == mod_path.len {
				let mut matched = true;
				for let mut j usize = 0; j < mod_path.len; j += 1 {
					if !std.str.eq(qs.mod_path.data[j], mod_path.data[j]) {
						matched = false;
						break;
					}
				}
				if matched && self.is_qualified_sym_visible(&qs) {
					return qs.sym;
				}
			}
		}
		null
	}

	/// Executes `lookup_in_mod_or_parents` (lookup in mod or parents).
	pub fn lookup_in_mod_or_parents(
		self *SemaContext,
		mod_path ?*front.aosoa.ValList<[]u8>,
		name []u8
	) ?*mut middle.symbol.Symbol {
		if mod_path == null || mod_path.len == 0 {
			return null;
		}
		if self.imp_name_bucket_cap > 0 {
			let mask = self.imp_name_bucket_cap - 1;
			let b usize = (std.hash.fnv.v1a.bits32.hash(name) cast usize) & mask;
			let mut plen = mod_path.len;
			for plen > 0 {
				let mut cur = self.imp_name_buckets[b];
				for cur >= 0 {
					let qs = self.imported_syms.data[cur];
					if qs.mod_path.len == plen && std.str.eq(qs.sym.simple, name) {
						let mut matched = true;
						for let mut j usize = 0; j < plen; j += 1 {
							if !std.str.eq(qs.mod_path.data[j], mod_path.data[j]) {
								matched = false;
								break;
							}
						}
						if matched {
							return qs.sym;
						}
					}
					cur = self.imp_name_next.data[cur];
				}
				plen -= 1;
			}
			return null;
		}
		let mut plen = mod_path.len;
		for plen > 0 {
			for let mut i usize = 0; i < self.imported_syms.len; i += 1 {
				let qs = self.imported_syms.data[i];
				if !std.str.eq(qs.sym.simple, name) || qs.mod_path.len != plen {
					continue;
				}
				let mut matched = true;
				for let mut j usize = 0; j < plen; j += 1 {
					if !std.str.eq(qs.mod_path.data[j], mod_path.data[j]) {
						matched = false;
						break;
					}
				}
				if matched && self.is_qualified_sym_visible(&qs) {
					return qs.sym;
				}
			}
			plen -= 1;
		}
		null
	}

	/// Returns true if `p0_ty` is `target_ty`, `*target_ty`, or `*mut target_ty` (resolved).
	/// Unwraps transparent type aliases (`TypeBinding`) only; must not strip distinct types.
	pub fn is_receiver_param_type(
		p0_ty ?*mut middle.types.StType,
		target_ty ?*mut middle.types.StType
	) bool {
		if p0_ty == null || target_ty == null {
			return false;
		}
		let p0_u *mut middle.types.StType = middle.types.underlying(p0_ty);
		let t_u *mut middle.types.StType = middle.types.underlying(target_ty);
		if middle.types.eq(p0_u, t_u) {
			return true;
		}
		p0_u.kind == middle.types.TypeKind.Pointer
			&& middle.types.eq(middle.types.underlying(p0_u.base_type()), t_u)
	}

	/// Resolves `chain[0..len]` to a trait name if it identifies a visible trait, or `""`.
	pub fn resolve_trait_chain(
		self *SemaContext,
		chain *front.aosoa.ValList<[]u8>,
		len usize
	) []u8 {
		if len == 0 {
			return "";
		}
		let a *front.aosoa.AoSoAContext = self.aosoa;
		let tname []u8 = chain.data[len - 1];
		let tlen = if self.traits.len < self.trait_mod_paths.len {
			self.traits.len
		} else {
			self.trait_mod_paths.len
		};
		for let mut ti usize = 0; ti < tlen; ti += 1 {
			let tdecl = self.traits.data[ti];
			if !std.str.eq(a.trait_name(tdecl), tname) {
				continue;
			}
			if len == 1 {
				return tname;
			}
			let mp = &self.trait_mod_paths.data[ti].mod_path;
			if mp.len == len - 1 {
				let mut matched = true;
				for let mut k usize = 0; k < mp.len; k += 1 {
					if !std.str.eq(mp.data[k], chain.data[k]) {
						matched = false;
						break;
					}
				}
				if matched {
					return tname;
				}
			}
		}
		""
	}

	fn is_qualified_sym_visible(self *SemaContext, qs *QualifiedSym) bool {
		if qs.sym.is_pub {
			return true;
		}
		let cmp ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		if cmp != null {
			return SemaContext.mod_paths_equal(cmp, &qs.mod_path);
		}
		false
	}

	fn qualified_seg_at(
		self *SemaContext,
		path ?*front.aosoa.ValList<[]u8>,
		path_span front.aosoa.SpanU32,
		use_span bool,
		idx usize
	) []u8 {
		if use_span {
			return self.aosoa.str(.{ raw = self.aosoa.span_get(path_span, idx) });
		}
		if path != null {
			return path.data[idx];
		}
		""
	}

	fn match_qualified_prefix_len(
		self *SemaContext,
		qs_path *front.aosoa.ValList<[]u8>,
		path ?*front.aosoa.ValList<[]u8>,
		path_span front.aosoa.SpanU32,
		use_span bool,
		mod_len usize
	) isize {
		if qs_path.len < mod_len {
			return -1;
		}
		let prefix_len = qs_path.len - mod_len;
		if prefix_len > 0 {
			let cmp ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
			if cmp == null {
				return -1;
			}
			if prefix_len > cmp.len {
				return -1;
			}
			for let mut i usize = 0; i < prefix_len; i += 1 {
				if !std.str.eq(qs_path.data[i], cmp.data[i]) {
					return -1;
				}
			}
		}
		for let mut j usize = 0; j < mod_len; j += 1 {
			let seg []u8 = self.qualified_seg_at(path, path_span, use_span, j);
			if !std.str.eq(qs_path.data[prefix_len + j], seg) {
				return -1;
			}
		}
		prefix_len cast isize
	}

	fn find_shadowing_prefix_len(self *SemaContext, seg0 []u8) isize {
		let cmp ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		if cmp == null || cmp.len == 0 {
			return 0;
		}
		let mut max_k isize = 0;
		for let mut i usize = 0; i < self.imported_syms.len; i += 1 {
			let qs = self.imported_syms.data[i];
			if !self.is_qualified_sym_visible(&qs) {
				continue;
			}
			for let mut k usize = cmp.len; k >= 1; k -= 1 {
				if (k cast isize) <= max_k {
					break;
				}
				if qs.mod_path.len <= k {
					continue;
				}
				if !std.str.eq(qs.mod_path.data[k], seg0) {
					continue;
				}
				let mut eq = true;
				for let mut j usize = 0; j < k; j += 1 {
					if !std.str.eq(qs.mod_path.data[j], cmp.data[j]) {
						eq = false;
						break;
					}
				}
				if eq {
					max_k = k cast isize;
					break;
				}
			}
		}
		max_k
	}

	fn lookup_qualified_impl(
		self *SemaContext,
		target_name []u8,
		path ?*front.aosoa.ValList<[]u8>,
		path_span front.aosoa.SpanU32,
		use_span bool,
		mod_len usize
	) ?*mut middle.symbol.Symbol {
		let mut shadow_plen isize = 0;
		if mod_len > 0 {
			let seg0 []u8 = self.qualified_seg_at(path, path_span, use_span, 0);
			shadow_plen = self.find_shadowing_prefix_len(seg0);
		}
		let mut best_sym ?*mut middle.symbol.Symbol = null;
		let mut best_prefix isize = -1;
		if self.imp_name_bucket_cap > 0 {
			let mask = self.imp_name_bucket_cap - 1;
			let b usize = (std.hash.fnv.v1a.bits32.hash(target_name) cast usize) & mask;
			let mut cur = self.imp_name_buckets[b];
			for cur >= 0 {
				let qs = self.imported_syms.data[cur];
				if std.str.eq(qs.sym.simple, target_name) {
					let plen isize = self.match_qualified_prefix_len(
						&qs.mod_path,
						path,
						path_span,
						use_span,
						mod_len
					);
					if (shadow_plen == 0 || plen == shadow_plen)
						&& plen > best_prefix && self.is_qualified_sym_visible(&qs) {
						best_prefix = plen;
						best_sym = qs.sym;
					}
				}
				cur = self.imp_name_next.data[cur];
			}
			return best_sym;
		}
		for let mut i usize = 0; i < self.imported_syms.len; i += 1 {
			let qs = self.imported_syms.data[i];
			if !std.str.eq(qs.sym.simple, target_name) {
				continue;
			}
			let plen isize = self.match_qualified_prefix_len(
				&qs.mod_path,
				path,
				path_span,
				use_span,
				mod_len
			);
			if (shadow_plen == 0 || plen == shadow_plen)
				&& plen > best_prefix && self.is_qualified_sym_visible(&qs) {
				best_prefix = plen;
				best_sym = qs.sym;
			}
		}
		best_sym
	}

	/// Executes `lookup_qualified` (lookup qualified).
	pub fn lookup_qualified(
		self *SemaContext,
		path *front.aosoa.ValList<[]u8>,
		len usize
	) ?*mut middle.symbol.Symbol {
		if len == 0 {
			return null;
		}
		if len == 1 {
			return self.scopes.lookup(path.data[0]);
		}
		let empty_span front.aosoa.SpanU32 = .{ start = 0, len = 0 };
		return self.lookup_qualified_impl(
			path.data[len - 1],
			path,
			empty_span,
			false,
			len - 1
		);
	}

	/// Executes `lookup_qualified_span` (lookup qualified from `SpanU32` of `StrId`).
	pub fn lookup_qualified_span(
		self *SemaContext,
		path front.aosoa.SpanU32,
		len u32
	) ?*mut middle.symbol.Symbol {
		if len == 0 {
			return null;
		}
		if len == 1 {
			return self.scopes.lookup(self.aosoa.str(.{ raw = self.aosoa.span_get(path, 0) }));
		}
		let target_name []u8 = self.aosoa.str(
			.{ raw = self.aosoa.span_get(path, (len - 1) cast usize) }
		);
		return self.lookup_qualified_impl(
			target_name,
			null,
			path,
			true,
			(len - 1) cast usize
		);
	}

	fn type_contains_by_value(
		cur ?*mut middle.types.StType,
		target *mut middle.types.StType,
		visited *mut front.aosoa.PtrList<middle.types.StType>,
		arena *mut front.aosoa.NodeArena
	) bool {
		if cur == null {
			return false;
		}
		let u *mut middle.types.StType = middle.types.underlying(cur);
		if middle.types.eq(u, target) {
			return true;
		}
		for let mut i usize = 0; i < visited.len; i += 1 {
			if visited.data[i] == u {
				return false;
			}
		}
		let _ = visited.push(arena, u);
		match u.kind {
			.Array => {
				if u.array_len == 0 {
					return false;
				}
				return SemaContext.type_contains_by_value(u.base_type(), target, visited, arena);
			}
			.Tuple | .Struct | .Union => {
				for let mut i usize = 0; i < u.fields.len; i += 1 {
					if SemaContext.type_contains_by_value(u.fields.data[i], target, visited, arena) {
						return true;
					}
				}
				return false;
			}
			.Enum => {
				for let mut vi usize = 0; vi < u.enum_variants.len; vi += 1 {
					let v = u.enum_variants.data[vi];
					for let mut fi usize = 0; fi < v.field_types.len; fi += 1 {
						if SemaContext.type_contains_by_value(
							v.field_types.data[fi],
							target,
							visited,
							arena
						) {
							return true;
						}
					}
				}
				return false;
			}
			_ => return false
		}
	}

	/// Checks an aggregate (`Struct`/`Union`) for direct or indirect by-value cycles.
	pub fn check_aggregate_value_cycles(
		self *mut SemaContext,
		ty *mut middle.types.StType,
		loc front.log.SourceLoc
	) {
		let mut reported = false;
		for let mut i usize = 0; i < ty.fields.len; i += 1 {
			let mut visited = front.aosoa.PtrList<middle.types.StType>.empty();
			let has_cycle = SemaContext.type_contains_by_value(
				ty.fields.data[i],
				ty,
				&visited,
				&self.aosoa.arena
			);
			visited.free_array();
			if has_cycle {
				if !reported {
					front.log.report(
						self.diag,
						front.log.Level.Error,
						loc,
						"by-value recursive aggregate cycle",
						front.log.DiagCode.TypeBindingCycle
					);
					reported = true;
				}
				// Break the cycle so downstream layout and codegen cannot recurse infinitely.
				ty.fields.data[i] = self.tx.poison_t;
			}
		}
	}

	/// Executes `populate_enum_type` (populate enum type).
	pub fn populate_enum_type(
		self *mut SemaContext,
		en front.aosoa.EnumDeclId,
		ty *mut middle.types.StType
	) {
		if en.is_null() {
			return;
		}
		let prev_self ?*mut middle.types.StType = self.current_self_ty;
		self.current_self_ty = ty;
		let a *front.aosoa.AoSoAContext = self.aosoa;
		let mems = a.enum_members(en);
		let mut next_val u64 = 0;
		for let mut i usize = 0; i < (mems.len cast usize); i += 1 {
			let m front.aosoa.EnumMemberId = .{ raw = a.span_get(mems, i) };
			let mloc = a.enum_member_loc(m);
			let _ = ty.field_names.push(&self.aosoa.arena, a.enum_member_name(m));
			let mval = a.enum_member_value(m);
			if mval.is_valid() {
				let cv = self.eval_const(mval);
				if cv.kind == middle.sema.const_eval.ConstKind.Int {
					next_val = cv.int_val;
				}
			}
			let bu *mut middle.types.StType = middle.types.underlying(ty.base_type());
			if bu.kind == middle.types.TypeKind.UInt && bu.width < 64 {
				let max_v = ((1 cast u64) << (bu.width cast u64)) - 1;
				if next_val > max_v {
					front.log.report(
							self.diag,
						front.log.Level.Error,
						mloc,
						"enum discriminant does not fit backing type",
						front.log.DiagCode.TypeMismatch
					);
				}
			}
			for let mut di usize = 0; di < ty.enum_values.len; di += 1 {
				if ty.enum_values.data[di] == next_val {
					let prev front.aosoa.EnumMemberId = .{ raw = a.span_get(mems, di) };
					front.log.report.note(
						self.diag,
						.Error,
						mloc,
						"duplicate enum discriminant value",
						.DuplicateDeclaration,
						"previous use of this discriminant is here",
						a.enum_member_loc(prev)
					);
					break;
				}
			}
			let _ = ty.enum_values.push(&self.aosoa.arena, next_val);
			next_val += 1;

			let pk = a.enum_member_payload_kind(m);
			let pfields = a.enum_member_fields(m);
			if pk != front.aosoa.EnumPayloadKind.Unit || pfields.len > 0 {
				ty.is_tagged_enum = true;
			}
			let mut vinfo middle.types.EnumVariantInfo = .{
				payload_kind = pk,
				field_types = front.aosoa.PtrList<middle.types.StType>.empty(),
				field_names = front.aosoa.ValList<[]u8>.empty()
			};
			for let mut j usize = 0; j < (pfields.len cast usize); j += 1 {
				let pf front.aosoa.EnumVariantFieldId = .{ raw = a.span_get(pfields, j) };
				let pty *mut middle.types.StType = self.resolve_type(a.enum_field_ty(pf));
				if middle.types.eq(pty, ty) {
					front.log.report(
							self.diag,
						front.log.Level.Error,
						a.enum_field_loc(pf),
						"by-value recursive aggregate cycle",
						front.log.DiagCode.TypeMismatch
					);
				}
				let _ = vinfo.field_types.push(&self.aosoa.arena, pty);
				let _ = vinfo.field_names.push(&self.aosoa.arena, a.enum_field_name(pf));
			}
			let _ = ty.enum_variants.push(&self.aosoa.arena, vinfo);
		}
		self.current_self_ty = prev_self;
	}

	/// Returns true when two resolved type-argument lists have identical length and types.
	pub fn type_lists_eq(
		a *front.aosoa.PtrList<middle.types.StType>,
		b *front.aosoa.PtrList<middle.types.StType>
	) bool {
		if a.len != b.len {
			return false;
		}
		for let mut i usize = 0; i < a.len; i += 1 {
			if !middle.types.eq(a.data[i], b.data[i]) {
				return false;
			}
		}
		true
	}

	/// Looks up a registered trait declaration by simple name.
	pub fn find_trait_decl(self *SemaContext, name []u8) front.aosoa.TraitDeclId {
		let a *front.aosoa.AoSoAContext = self.aosoa;
		for let mut ti usize = 0; ti < self.traits.len; ti += 1 {
			let tdecl = self.traits.data[ti];
			if std.str.eq(a.trait_name(tdecl), name) {
				return tdecl;
			}
		}
		front.aosoa.null_id.decl.TRAIT
	}

	/// Resolves generic type arguments attached to `tr` under the current `generic_subst`.
	pub fn resolve_typeref_gargs(
		self *mut SemaContext,
		tr front.aosoa.TypeRefId
	) front.aosoa.PtrList<middle.types.StType> {
		let mut out = front.aosoa.PtrList<middle.types.StType>.empty();
		if tr.is_null() {
			return out;
		}
		let a *front.aosoa.AoSoAContext = self.aosoa;
		let gargs = a.typeref_generic_args(tr);
		for let mut i usize = 0; i < (gargs.len cast usize); i += 1 {
			let ga front.aosoa.GenericArgId = .{ raw = a.span_get(gargs, i) };
			let atr = a.garg_ty(ga);
			if atr.is_valid() {
				let _ = out.push(&self.aosoa.arena, self.resolve_type(atr));
			}
		}
		out
	}

	/// Pushes `tdecl`'s generic parameters mapped to `targs` onto `self.generic_subst`.
	pub fn push_trait_subst(
		self *mut SemaContext,
		tdecl front.aosoa.TraitDeclId,
		targs *front.aosoa.PtrList<middle.types.StType>
	) {
		if tdecl.is_null() || targs.len == 0 {
			return;
		}
		let a *front.aosoa.AoSoAContext = self.aosoa;
		let tgps = a.trait_generic_params(tdecl);
		let cnt usize = if (tgps.len cast usize) < targs.len {
			tgps.len cast usize
		} else {
			targs.len
		};
		for let mut k usize = 0; k < cnt; k += 1 {
			let gp front.aosoa.GenericParamId = .{ raw = a.span_get(tgps, k) };
			let _ = self.generic_subst.push(
				&self.aosoa.arena,
				make_type_subst(a.gparam_name(gp), targs.data[k])
			);
		}
	}

	/// Returns effective generic params for a generic `impl` (explicit or synthesized from target).
	pub fn impl_eff_gparams(
		self *mut SemaContext,
		imp front.aosoa.ImplDeclId
	) front.aosoa.SpanU32 {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let eff = a.impl_generic_params(imp);
		if eff.len > 0 {
			return eff;
		}
		let itt = a.impl_target_type(imp);
		if itt.is_null() || a.typeref_generic_args(itt).len == 0 {
			return front.aosoa.EMPTY_SPAN;
		}
		let it_gargs = a.typeref_generic_args(itt);
		let mut gbuf front.aosoa.ValList<u32>;
		gbuf.init();
		for let mut k usize = 0; k < (it_gargs.len cast usize); k += 1 {
			let ga front.aosoa.GenericArgId = .{ raw = a.span_get(it_gargs, k) };
			let atr = a.garg_ty(ga);
			let mut aname []u8 = "";
			if atr.is_valid() {
				let ap = a.typeref_path(atr);
				if ap.len > 0 {
					aname = a.str(.{ raw = a.span_get(ap, 0) });
				}
			}
			let gp = a.alloc_generic_param(
				front.aosoa.GenericParamKind.Type,
				aname,
				a.impl_loc(imp)
			);
			let _ = gbuf.push(&self.aosoa.arena, gp.raw);
		}
		a.push_u32_span(gbuf.data[0..gbuf.len])
	}

	fn gparam_index_for_typeref(
		a *front.aosoa.AoSoAContext,
		gps front.aosoa.SpanU32,
		tr front.aosoa.TypeRefId
	) isize {
		if tr.is_null() || a.typeref_kind(tr) != .Named {
			return -1;
		}
		let p = a.typeref_path(tr);
		if p.len != 1 {
			return -1;
		}
		let nm []u8 = a.str(.{ raw = a.span_get(p, 0) });
		for let mut i usize = 0; i < (gps.len cast usize); i += 1 {
			let gp front.aosoa.GenericParamId = .{ raw = a.span_get(gps, i) };
			if std.str.eq(a.gparam_name(gp), nm) {
				return i cast isize;
			}
		}
		-1
	}

	fn type_sets_can_overlap(
		a *front.aosoa.AoSoAContext,
		gp_a front.aosoa.GenericParamId,
		gp_b front.aosoa.GenericParamId
	) bool {
		let tsa = a.gparam_type_set(gp_a);
		let tsb = a.gparam_type_set(gp_b);
		if tsa.len == 0 || tsb.len == 0 {
			return true;
		}
		for let mut i usize = 0; i < (tsa.len cast usize); i += 1 {
			let ma front.aosoa.TypeSetMemberId = .{ raw = a.span_get(tsa, i) };
			let ka = a.tsm_kind(ma);
			for let mut j usize = 0; j < (tsb.len cast usize); j += 1 {
				let mb front.aosoa.TypeSetMemberId = .{ raw = a.span_get(tsb, j) };
				if ka == a.tsm_kind(mb) {
					return true;
				}
			}
		}
		false
	}

	/// Conservative (bound-ignoring, order-independent) check for whether generic impl `ge`
	/// overlaps concrete `(target_ty, trait_args)` for the same trait.
	pub fn generic_impl_overlaps_concrete(
		self *mut SemaContext,
		ge *GenericImplEntry,
		target_ty *mut middle.types.StType,
		trait_args *front.aosoa.PtrList<middle.types.StType>
	) bool {
		let a *front.aosoa.AoSoAContext = self.aosoa;
		let imp = ge.imp;
		if imp.is_null() || a.impl_is_inherent(imp) {
			return false;
		}
		let u *mut middle.types.StType = middle.types.underlying(target_ty);
		let eff_gps = self.impl_eff_gparams(imp);
		let itt = a.impl_target_type(imp);
		let prev_len = self.generic_subst.len;
		let bare_idx = SemaContext.gparam_index_for_typeref(a, eff_gps, itt);
		if bare_idx >= 0 {
			let gp front.aosoa.GenericParamId = .{ raw = a.span_get(eff_gps, bare_idx cast usize) };
			if !middle.sema.generics.type_set_constraint.matches(a, gp, u) {
				return false;
			}
			let _ = self.generic_subst.push(
				&self.aosoa.arena,
				make_type_subst(a.gparam_name(gp), u)
			);
		} else {
			if u.generic_origin_name.len == 0 || !self.generic_impl_matches_type(ge, u) {
				return false;
			}
			let cnt usize = if (eff_gps.len cast usize) < u.generic_args.len {
				eff_gps.len cast usize
			} else {
				u.generic_args.len
			};
			for let mut k usize = 0; k < cnt; k += 1 {
				let gp front.aosoa.GenericParamId = .{ raw = a.span_get(eff_gps, k) };
				if !middle.sema.generics.type_set_constraint.matches(
					a,
					gp,
					u.generic_args.data[k]
				) {
					self.generic_subst.len = prev_len;
					return false;
				}
				let _ = self.generic_subst.push(
					&self.aosoa.arena,
					make_type_subst(a.gparam_name(gp), u.generic_args.data[k])
				);
			}
		}
		let it_tr = a.impl_trait_type(imp);
		let it_gargs = if it_tr.is_valid() {
			a.typeref_generic_args(it_tr)
		} else {
			front.aosoa.EMPTY_SPAN
		};
		if (it_gargs.len cast usize) != trait_args.len {
			self.generic_subst.len = prev_len;
			return false;
		}
		let mut overlap = true;
		for let mut k usize = 0; k < trait_args.len; k += 1 {
			let ga front.aosoa.GenericArgId = .{ raw = a.span_get(it_gargs, k) };
			let atr = a.garg_ty(ga);
			if atr.is_null() {
				continue;
			}
			let gp_idx = SemaContext.gparam_index_for_typeref(a, eff_gps, atr);
			if gp_idx >= 0 {
				let gp front.aosoa.GenericParamId = .{
					raw = a.span_get(eff_gps, gp_idx cast usize)
				};
				let mut bound_ty ?*mut middle.types.StType = null;
				for let mut si usize = prev_len; si < self.generic_subst.len; si += 1 {
					if std.str.eq(self.generic_subst.data[si].name, a.gparam_name(gp)) {
						bound_ty = self.generic_subst.data[si].ty;
						break;
					}
				}
				if bound_ty != null {
					if !middle.types.eq(bound_ty, trait_args.data[k]) {
						overlap = false;
						break;
					}
				} else if !middle.sema.generics.type_set_constraint.matches(
					a,
					gp,
					trait_args.data[k]
				) {
					overlap = false;
					break;
				} else {
					let _ = self.generic_subst.push(
						&self.aosoa.arena,
						make_type_subst(a.gparam_name(gp), trait_args.data[k])
					);
				}
			} else {
				let resolved = self.resolve_type(atr);
				if !middle.types.eq(resolved, trait_args.data[k]) {
					overlap = false;
					break;
				}
			}
		}
		self.generic_subst.len = prev_len;
		overlap
	}

	fn typerefs_can_unify(
		self *mut SemaContext,
		tr_a front.aosoa.TypeRefId,
		gps_a front.aosoa.SpanU32,
		tr_b front.aosoa.TypeRefId,
		gps_b front.aosoa.SpanU32
	) bool {
		if tr_a.is_null() || tr_b.is_null() {
			return false;
		}
		let a *front.aosoa.AoSoAContext = self.aosoa;
		let ia = SemaContext.gparam_index_for_typeref(a, gps_a, tr_a);
		let ib = SemaContext.gparam_index_for_typeref(a, gps_b, tr_b);
		if ia >= 0 && ib >= 0 {
			let gpa front.aosoa.GenericParamId = .{ raw = a.span_get(gps_a, ia cast usize) };
			let gpb front.aosoa.GenericParamId = .{ raw = a.span_get(gps_b, ib cast usize) };
			return SemaContext.type_sets_can_overlap(a, gpa, gpb);
		}
		if ia >= 0 {
			let gpa front.aosoa.GenericParamId = .{ raw = a.span_get(gps_a, ia cast usize) };
			let tb = self.resolve_type(tr_b);
			return middle.types.is_ty.poison(tb)
				|| middle.sema.generics.type_set_constraint.matches(a, gpa, tb);
		}
		if ib >= 0 {
			let gpb front.aosoa.GenericParamId = .{ raw = a.span_get(gps_b, ib cast usize) };
			let ta = self.resolve_type(tr_a);
			return middle.types.is_ty.poison(ta)
				|| middle.sema.generics.type_set_constraint.matches(a, gpb, ta);
		}
		let ka = a.typeref_kind(tr_a);
		let kb = a.typeref_kind(tr_b);
		if ka != kb {
			return false;
		}
		if ka == .Named {
			let pa = a.typeref_path(tr_a);
			let pb = a.typeref_path(tr_b);
			let na []u8 = if pa.len > 0 {
				a.str(.{ raw = a.span_get(pa, (pa.len - 1) cast usize) })
			} else {
				a.typeref_name(tr_a)
			};
			let nb []u8 = if pb.len > 0 {
				a.str(.{ raw = a.span_get(pb, (pb.len - 1) cast usize) })
			} else {
				a.typeref_name(tr_b)
			};
			if !std.str.eq(na, nb) {
				return false;
			}
			let gaa = a.typeref_generic_args(tr_a);
			let gab = a.typeref_generic_args(tr_b);
			if gaa.len != gab.len {
				return false;
			}
			for let mut k usize = 0; k < (gaa.len cast usize); k += 1 {
				let aa front.aosoa.GenericArgId = .{ raw = a.span_get(gaa, k) };
				let ab front.aosoa.GenericArgId = .{ raw = a.span_get(gab, k) };
				if !self.typerefs_can_unify(a.garg_ty(aa), gps_a, a.garg_ty(ab), gps_b) {
					return false;
				}
			}
			return true;
		}
		let ta = self.resolve_type(tr_a);
		let tb = self.resolve_type(tr_b);
		middle.types.eq(ta, tb)
	}

	/// Conservative (bound-ignoring, order-independent) check for whether two generic trait impls
	/// overlap on `(target_type, trait_args)`.
	pub fn generic_impls_overlap(
		self *mut SemaContext,
		ga *GenericImplEntry,
		gb *GenericImplEntry
	) bool {
		let a *front.aosoa.AoSoAContext = self.aosoa;
		if ga.imp.is_null() || gb.imp.is_null()
			|| a.impl_is_inherent(ga.imp) || a.impl_is_inherent(gb.imp) {
			return false;
		}
		if !std.str.eq(a.impl_trait_name(ga.imp), a.impl_trait_name(gb.imp)) {
			return false;
		}
		let gps_a = self.impl_eff_gparams(ga.imp);
		let gps_b = self.impl_eff_gparams(gb.imp);
		let ta_tr = a.impl_target_type(ga.imp);
		let tb_tr = a.impl_target_type(gb.imp);
		if SemaContext.gparam_index_for_typeref(a, gps_a, ta_tr) < 0
			&& SemaContext.gparam_index_for_typeref(a, gps_b, tb_tr) < 0 {
			let pa = a.typeref_path(ta_tr);
			let pb = a.typeref_path(tb_tr);
			if pa.len == 1 && pb.len == 1
				&& !SemaContext.mod_paths_equal(&ga.mod_path, &gb.mod_path) {
				return false;
			}
			if pa.len > 1 && pb.len > 1 {
				if pa.len != pb.len {
					return false;
				}
				for let mut pi usize = 0; pi < (pa.len cast usize); pi += 1 {
					if !std.str.eq(
						a.str(.{ raw = a.span_get(pa, pi) }),
						a.str(.{ raw = a.span_get(pb, pi) })
					) {
						return false;
					}
				}
			}
		}
		if !self.typerefs_can_unify(ta_tr, gps_a, tb_tr, gps_b) {
			return false;
		}
		let tra = a.impl_trait_type(ga.imp);
		let trb = a.impl_trait_type(gb.imp);
		let gaa = if tra.is_valid() { a.typeref_generic_args(tra) } else { front.aosoa.EMPTY_SPAN };
		let gab = if trb.is_valid() { a.typeref_generic_args(trb) } else { front.aosoa.EMPTY_SPAN };
		if gaa.len != gab.len {
			return false;
		}
		for let mut k usize = 0; k < (gaa.len cast usize); k += 1 {
			let aa front.aosoa.GenericArgId = .{ raw = a.span_get(gaa, k) };
			let ab front.aosoa.GenericArgId = .{ raw = a.span_get(gab, k) };
			if !self.typerefs_can_unify(a.garg_ty(aa), gps_a, a.garg_ty(ab), gps_b) {
				return false;
			}
		}
		true
	}

	fn first_unsatisfied_trait_bound(
		self *mut SemaContext,
		gp front.aosoa.GenericParamId,
		arg_ty *mut middle.types.StType
	) front.aosoa.TypeRefId {
		if gp.is_null() {
			return front.aosoa.null_id.TYPEREF;
		}
		let a *front.aosoa.AoSoAContext = self.aosoa;
		let tbs = a.gparam_trait_bounds(gp);
		if tbs.len == 0 {
			return front.aosoa.null_id.TYPEREF;
		}
		let u *mut middle.types.StType = middle.types.underlying(arg_ty);
		if u.kind == middle.types.TypeKind.Poison {
			return front.aosoa.null_id.TYPEREF;
		}
		for let mut b usize = 0; b < (tbs.len cast usize); b += 1 {
			let tr front.aosoa.TypeRefId = .{ raw = a.span_get(tbs, b) };
			if tr.is_null() {
				continue;
			}
			let tpath = a.typeref_path(tr);
			if tpath.len == 0 {
				continue;
			}
			let tname []u8 = a.str(.{ raw = a.span_get(tpath, (tpath.len - 1) cast usize) });
			let mut req_args = self.resolve_typeref_gargs(tr);
			let mut found = false;
			if u.kind == middle.types.TypeKind.TypeParam && u.generic_param_id != 0 {
				let src_tbs = a.gparam_trait_bounds(.{ raw = u.generic_param_id });
				for let mut sb usize = 0; sb < (src_tbs.len cast usize); sb += 1 {
					let str_tr front.aosoa.TypeRefId = .{ raw = a.span_get(src_tbs, sb) };
					if str_tr.is_null() {
						continue;
					}
					let spath = a.typeref_path(str_tr);
					if spath.len == 0 {
						continue;
					}
					let sname []u8 =
						a.str(.{ raw = a.span_get(spath, (spath.len - 1) cast usize) });
					if std.str.eq(sname, tname) {
						let mut src_args = self.resolve_typeref_gargs(str_tr);
						let eq_args = SemaContext.type_lists_eq(&src_args, &req_args);
						src_args.free_array();
						if eq_args {
							found = true;
							break;
						}
					}
				}
				req_args.free_array();
				if !found {
					return tr;
				}
				continue;
			}
			for let mut i usize = 0; i < self.trait_impls.len; i += 1 {
				let ti = self.trait_impls.data[i];
				if std.str.eq(ti.trait_name, tname) && middle.types.eq(ti.target_ty, u)
					&& SemaContext.type_lists_eq(&ti.trait_args, &req_args) {
					found = true;
					break;
				}
			}
			if !found && u.generic_origin_name.len > 0 {
				for let mut gi usize = 0; gi < self.generic_impls.len; gi += 1 {
					let ge = self.generic_impls.data[gi];
					let imp = ge.imp;
					if imp.is_valid() && !a.impl_is_inherent(imp)
						&& std.str.eq(a.impl_trait_name(imp), tname)
						&& self.generic_impl_matches_type(&ge, u) {
						let mut args_ok = true;
						let igps = self.impl_eff_gparams(imp);
						let gcnt usize = if (igps.len cast usize) < u.generic_args.len {
							(igps.len cast usize)
						} else {
							u.generic_args.len
						};
						let prev_sub = self.generic_subst.len;
						for let mut gk usize = 0; gk < gcnt; gk += 1 {
							let gpk front.aosoa.GenericParamId = .{ raw = a.span_get(igps, gk) };
							if !middle.sema.generics.type_set_constraint.matches(
								a,
								gpk,
								u.generic_args.data[gk]
							) || self.first_unsatisfied_trait_bound(
								gpk,
								u.generic_args.data[gk]
							).is_valid() {
								args_ok = false;
								break;
							}
							let _ = self.generic_subst.push(
								&self.aosoa.arena,
								make_type_subst(a.gparam_name(gpk), u.generic_args.data[gk])
							);
						}
						if args_ok {
							let mut imp_targs = self.resolve_typeref_gargs(a.impl_trait_type(imp));
							args_ok = SemaContext.type_lists_eq(&imp_targs, &req_args);
							imp_targs.free_array();
						}
						self.generic_subst.len = prev_sub;
						if args_ok {
							found = true;
							break;
						}
					}
				}
			}
			req_args.free_array();
			if !found {
				return tr;
			}
		}
		front.aosoa.null_id.TYPEREF
	}

	/// Reports the first unmet trait bound at the use site and points to its declaration.
	pub fn check_trait_bounds(
		self *mut SemaContext,
		gp front.aosoa.GenericParamId,
		arg_ty *mut middle.types.StType,
		use_span front.log.SourceSpan
	) {
		let bound = self.first_unsatisfied_trait_bound(gp, arg_ty);
		if bound.is_null() {
			return;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let path = a.typeref_path(bound);
		let trait_name []u8 = a.str(.{ raw = a.span_get(path, (path.len - 1) cast usize) });
		let type_name []u8 = middle.types.format.in_arena(arg_ty, &a.arena);
		let prefix []u8 = "type `";
		let separator []u8 = "` does not implement trait `";
		let size = prefix.len + type_name.len + separator.len + trait_name.len + 1;
		let buf *mut u8 = front.aosoa.arena_mem.alloc(&a.arena, size);
		let mut pos usize = 0;
		put.buf.str(buf, &pos, size, prefix);
		put.buf.str(buf, &pos, size, type_name);
		put.buf.str(buf, &pos, size, separator);
		put.buf.str(buf, &pos, size, trait_name);
		put.buf.str(buf, &pos, size, "`");
		front.log.report.error_span(
			self.diag,
			use_span,
			(buf cast [*]u8)[0..pos],
			.GenericConstraint,
			"trait bound required here",
			a.typeref_loc(bound)
		);
	}

	/// Executes `instantiate_generic_type` (instantiate generic type).
	pub fn instantiate_generic_type(
		self *mut SemaContext,
		sym *middle.symbol.Symbol,
		args front.aosoa.SpanU32,
		loc front.log.SourceLoc
	) *mut middle.types.StType {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let mut gparams = front.aosoa.EMPTY_SPAN;
		if sym.kind == middle.symbol.SymKind.Struct && sym.st.is_valid() {
			gparams = a.struct_generic_params(sym.st);
		} else if sym.kind == middle.symbol.SymKind.Union && sym.un.is_valid() {
			gparams = a.union_generic_params(sym.un);
		} else if sym.kind == middle.symbol.SymKind.Enum && sym.en.is_valid() {
			gparams = a.enum_generic_params(sym.en);
		}
		let mut resolved front.aosoa.PtrList<middle.types.StType> =
			front.aosoa.PtrList<middle.types.StType>.empty();
		for let mut i usize = 0; i < (args.len cast usize); i += 1 {
			let ga front.aosoa.GenericArgId = .{ raw = a.span_get(args, i) };
			if i < (gparams.len cast usize)
				&& a.gparam_kind(.{ raw = a.span_get(gparams, i) })
				== front.aosoa.GenericParamKind.Const {
				let mut cval u64 = 0;
				let gval = a.garg_value(ga);
				let gty = a.garg_ty(ga);
				if gval.is_valid() {
					let cv = self.eval_const(gval);
					if cv.kind == middle.sema.const_eval.ConstKind.Int {
						cval = cv.int_val;
					}
				} else if gty.is_valid() && a.typeref_kind(gty) == front.aosoa.TypeRefKind.Named {
					let _ = self.resolve_const_typeref(gty, &cval);
				}
				let cw i32 = if cval > 0 { (cval cast i32) } else { 1 };
				let _ = resolved.push(&self.aosoa.arena, self.tx.uint(cw));
			} else {
				let _ = resolved.push(&self.aosoa.arena, self.resolve_type(a.garg_ty(ga)));
			}
		}
		self.instantiate_generic_type_resolved(sym, resolved, args, loc)
	}

	/// Instantiates a generic struct/union/enum from pre-resolved type arguments.
	pub fn instantiate_generic_type_resolved(
		self *mut SemaContext,
		sym *middle.symbol.Symbol,
		mut resolved front.aosoa.PtrList<middle.types.StType>,
		args front.aosoa.SpanU32,
		loc front.log.SourceLoc
	) *mut middle.types.StType {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let mut gparams = front.aosoa.EMPTY_SPAN;
		for let mut i usize = 0; i < self.generic_types.len; i += 1 {
			let inst = self.generic_types.data[i];
			let same_origin bool = inst.origin_sym == sym
				|| ((sym.st.is_valid() && inst.origin_sym.st.eq(sym.st))
				|| (sym.un.is_valid() && inst.origin_sym.un.eq(sym.un))
				|| (sym.en.is_valid() && inst.origin_sym.en.eq(sym.en)));
			if same_origin && inst.args.len == resolved.len {
				let mut all_eq = true;
				for let mut j usize = 0; j < resolved.len; j += 1 {
					if !middle.types.eq(inst.args.data[j], resolved.data[j]) {
						all_eq = false;
						break;
					}
				}
				if all_eq {
					resolved.free_array();
					return inst.ty;
				}
			}
		}

		let origin_ty ?*mut middle.types.StType = sym.ty;
		if origin_ty == null {
			resolved.free_array();
			front.log.report(
				self.diag,
				front.log.Level.Error,
				loc,
				"symbol does not name a type",
				front.log.DiagCode.UndefinedType
			);
			return self.tx.poison_t;
		}
		let mut ty *mut middle.types.StType;
		if sym.kind == middle.symbol.SymKind.Struct && sym.st.is_valid() {
			ty = self.tx.struct_of(
				a.struct_name(sym.st),
				a.struct_flag(sym.st, front.aosoa.decl_flag.agg.PUB)
			);
			ty.is_foreign = origin_ty.is_foreign;
			ty.is_opaque = a.struct_flag(sym.st, front.aosoa.decl_flag.agg.OPAQUE);
			gparams = a.struct_generic_params(sym.st);
		} else if sym.kind == middle.symbol.SymKind.Union && sym.un.is_valid() {
			ty = self.tx.union_of(
				a.union_name(sym.un),
				a.union_flag(sym.un, front.aosoa.decl_flag.agg.PUB)
			);
			ty.is_foreign = origin_ty.is_foreign;
			gparams = a.union_generic_params(sym.un);
		} else if sym.kind == middle.symbol.SymKind.Enum && sym.en.is_valid() {
			let btr = a.enum_backing(sym.en);
			let backing *mut middle.types.StType = if btr.is_valid() {
				self.resolve_type(btr)
			} else {
				self.tx.uint(32)
			};
			ty = self.tx.enum_of(a.enum_name(sym.en), backing, a.enum_is_pub(sym.en));
			gparams = a.enum_generic_params(sym.en);
		} else {
			resolved.free_array();
			return origin_ty;
		}

		ty.generic_origin_name = sym.simple;
		ty.generic_origin_sym = sym cast ?*opaque;
		ty.generic_args = resolved;
		ty.no_discard = origin_ty.no_discard;
		ty.no_discard_msg = origin_ty.no_discard_msg;
		let entry GenericTypeInst = .{
			origin_sym = sym,
			args = resolved,
			ty = ty
		};
		let _ = self.generic_types.push(&self.aosoa.arena, entry);

		let prev_len = self.generic_subst.len;
		let count usize = if (gparams.len cast usize) < resolved.len {
			(gparams.len cast usize)
		} else {
			resolved.len
		};
		for let mut i usize = 0; i < count; i += 1 {
			let gp front.aosoa.GenericParamId = .{ raw = a.span_get(gparams, i) };
			if a.gparam_kind(gp) == front.aosoa.GenericParamKind.Const {
				let mut cval = resolved.data[i].width cast u64;
				if i < (args.len cast usize) {
					let ga front.aosoa.GenericArgId = .{ raw = a.span_get(args, i) };
					let gval = a.garg_value(ga);
					let gty = a.garg_ty(ga);
					if gval.is_valid() {
						let cv = self.eval_const(gval);
						if cv.kind == middle.sema.const_eval.ConstKind.Int {
							cval = cv.int_val;
						}
					} else if gty.is_valid() && a.typeref_kind(gty)
						== front.aosoa.TypeRefKind.Named {
						let _ = self.resolve_const_typeref(gty, &cval);
					}
				}
				let ge middle.sema.generics.GenericSubstEntry = .{
					name = a.gparam_name(gp),
					is_const = true,
					ty = self.tx.usize_t,
					const_val = cval cast i64,
					gp_id = 0
				};
				let _ = self.generic_subst.push(&self.aosoa.arena, ge);
			} else {
				let _ = middle.sema.generics.type_set_constraint.check(
					self.diag,
					a,
					gp,
					resolved.data[i],
					loc
				);
				self.check_trait_bounds(gp, resolved.data[i], front.log.SourceSpan.from_loc(loc));
				let ge middle.sema.generics.GenericSubstEntry = .{
					name = a.gparam_name(gp),
					is_const = false,
					ty = resolved.data[i],
					const_val = 0,
					gp_id = 0
				};
				let _ = self.generic_subst.push(&self.aosoa.arena, ge);
			}
		}

		let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
		if sym.mod_path.len > 0 {
			self.current_mod_path = &sym.mod_path;
		}
		let prev_self ?*mut middle.types.StType = self.current_self_ty;
		self.current_self_ty = ty;
		if sym.kind == middle.symbol.SymKind.Struct && sym.st.is_valid() {
			let fcnt = a.struct_field_count(sym.st);
			for let mut i usize = 0; i < (fcnt cast usize); i += 1 {
				let _ = ty.field_names.push(&self.aosoa.arena, a.struct_field_name(sym.st, i));
				let _ = ty.fields.push(
					&self.aosoa.arena,
					self.resolve_type(a.struct_field_type(sym.st, i))
				);
				let _ = ty.field_is_pub.push(&self.aosoa.arena, a.struct_field_is_pub(sym.st, i));
			}
			self.check_aggregate_value_cycles(ty, loc);
			struct_layout.finalize(
				self.diag,
				a,
				ty,
				a.struct_attrs(sym.st),
				(self.tx.pointer_width / 8) cast usize,
				loc
			);
		} else if sym.kind == middle.symbol.SymKind.Union && sym.un.is_valid() {
			let fcnt = a.union_field_count(sym.un);
			for let mut i usize = 0; i < (fcnt cast usize); i += 1 {
				let _ = ty.field_names.push(&self.aosoa.arena, a.union_field_name(sym.un, i));
				let _ = ty.fields.push(
					&self.aosoa.arena,
					self.resolve_type(a.union_field_type(sym.un, i))
				);
				let _ = ty.field_is_pub.push(&self.aosoa.arena, a.union_field_is_pub(sym.un, i));
			}
			self.check_aggregate_value_cycles(ty, loc);
		} else if sym.kind == middle.symbol.SymKind.Enum && sym.en.is_valid() {
			self.populate_enum_type(sym.en, ty);
		}
		self.current_self_ty = prev_self;
		self.current_mod_path = prev_mod;

		self.generic_subst.len = prev_len;
		ty
	}

	/// Executes `mangle_method_name` (mangle method name).
	pub fn mangle_method_name(
		self *mut SemaContext,
		mod_path ?*front.aosoa.ValList<[]u8>,
		target_ty *mut middle.types.StType,
		mname []u8
	) []u8 {
		let base []u8 = middle.symbol.mangle.symbol_name(
			self.aosoa,
			mod_path,
			target_ty.name,
			front.aosoa.EMPTY_SPAN
		);
		let idx = self.impl_methods.len;
		let total = base.len + 2 + mname.len + 8;
		let buf [*]mut u8 = front.aosoa.arena_mem.alloc(&self.aosoa.arena, total) cast [*]mut u8;
		std.mem.copy(buf, base.ptr, base.len);
		let mut pos = base.len;
		buf[pos] = '$' cast u8;
		pos += 1;
		std.mem.copy((&buf[pos]) cast [*]mut u8, mname.ptr, mname.len);
		pos += mname.len;
		buf[pos] = '$' cast u8;
		pos += 1;
		let mut v = idx;
		for let mut d usize = 0; d < 4; d += 1 {
			let nib = ((v >> ((3 - d) * 4)) & 0xF) cast u8;
			buf[pos] = if nib < 10 { ('0' cast u8 + nib) } else { ('a' cast u8 + (nib - 10)) };
			pos += 1;
		}
		buf[0..pos]
	}

	/// Executes `mod_paths_equal`.
	pub fn mod_paths_equal(
		a *front.aosoa.ValList<[]u8>,
		b *front.aosoa.ValList<[]u8>
	) bool {
		if a.len != b.len {
			return false;
		}
		for let mut i usize = 0; i < a.len; i += 1 {
			if !std.str.eq(a.data[i], b.data[i]) {
				return false;
			}
		}
		true
	}

	/// Returns true if `ge`'s target type refers to the same declaration as `u`.
	pub fn generic_impl_matches_type(
		self *mut SemaContext,
		ge *GenericImplEntry,
		u *middle.types.StType
	) bool {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let imp = ge.imp;
		if imp.is_null() {
			return false;
		}
		let itt = a.impl_target_type(imp);
		if itt.is_null() || a.typeref_kind(itt) != front.aosoa.TypeRefKind.Named {
			return false;
		}
		let itp = a.typeref_path(itt);
		let tname []u8 = if itp.len > 0 {
			a.str(.{ raw = a.span_get(itp, (itp.len - 1) cast usize) })
		} else {
			a.typeref_name(itt)
		};
		if !std.str.eq(tname, u.generic_origin_name) {
			return false;
		}
		let u_sym_opt ?*opaque = u.generic_origin_sym;
		if u_sym_opt == null {
			return true;
		}
		let u_sym *middle.symbol.Symbol = u_sym_opt cast *middle.symbol.Symbol;
		let mut tsym ?*middle.symbol.Symbol = null;
		if itp.len > 1 {
			let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
			if ge.mod_path.len > 0 {
				self.current_mod_path = &ge.mod_path;
			}
			tsym = self.lookup_qualified_span(itp, itp.len);
			self.current_mod_path = prev_mod;
		} else {
			tsym = self.lookup_in_mod_or_parents(&ge.mod_path, tname);
			if tsym == null && !ge.is_imported {
				tsym = self.scopes.lookup(tname);
			}
		}
		if tsym == null {
			return false;
		}
		return tsym == u_sym
			|| (tsym.st.is_valid() && u_sym.st.is_valid() && tsym.st.eq(u_sym.st))
			|| (tsym.un.is_valid() && u_sym.un.is_valid() && tsym.un.eq(u_sym.un))
			|| (tsym.en.is_valid() && u_sym.en.is_valid() && tsym.en.eq(u_sym.en));
	}

	/// Instantiates generic overloads of a variadic macro mapper for `arg`.
	pub fn lookup_impl_method(
		self *mut SemaContext,
		target_ty ?*mut middle.types.StType,
		name []u8
	) ?*mut middle.symbol.Symbol {
		self.lookup_impl_method_filtered(target_ty, name, false, false)
	}

	/// Looks up an impl or trait method on `target_ty`, optionally filtering by macro kind.
	pub fn lookup_impl_method_filtered(
		self *mut SemaContext,
		target_ty ?*mut middle.types.StType,
		name []u8,
		filter_macro bool,
		want_macro bool
	) ?*mut middle.symbol.Symbol {
		self.lookup_impl_method_detailed(target_ty, name, filter_macro, want_macro, "", null).sym
	}

	/// Looks up a method or macro on `target_ty` restricted to `only_trait` (and optional
	/// `only_trait_args`), enforcing inherent-over-trait precedence and reporting ambiguity.
	pub fn lookup_impl_method_detailed(
		self *mut SemaContext,
		target_ty ?*mut middle.types.StType,
		name []u8,
		filter_macro bool,
		want_macro bool,
		only_trait []u8,
		only_trait_args ?*front.aosoa.PtrList<middle.types.StType>
	) MethodLookupResult {
		let empty MethodLookupResult = .{
			sym = null,
			is_ambiguous = false,
			conflict_a = "",
			conflict_b = ""
		};
		if target_ty == null {
			return empty;
		}
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let u *mut middle.types.StType = middle.types.underlying(target_ty);
		if u.kind == middle.types.TypeKind.TypeParam && u.generic_param_id != 0 {
			let mut found_sym ?*mut middle.symbol.Symbol = null;
			let mut found_trait []u8 = "";
			let mut found_targs = front.aosoa.PtrList<middle.types.StType>.empty();
			let tbs = a.gparam_trait_bounds(.{ raw = u.generic_param_id });
			for let mut bi usize = 0; bi < (tbs.len cast usize); bi += 1 {
				let btr front.aosoa.TypeRefId = .{ raw = a.span_get(tbs, bi) };
				if btr.is_null() {
					continue;
				}
				let bp = a.typeref_path(btr);
				if bp.len == 0 {
					continue;
				}
				let bname []u8 = a.str(.{ raw = a.span_get(bp, (bp.len - 1) cast usize) });
				if only_trait.len > 0 && !std.str.eq(bname, only_trait) {
					continue;
				}
				let mut b_targs = self.resolve_typeref_gargs(btr);
				if only_trait_args != null
					&& !SemaContext.type_lists_eq(&b_targs, only_trait_args) {
					b_targs.free_array();
					continue;
				}
				for let mut ti usize = 0; ti < self.traits.len; ti += 1 {
					let tdecl = self.traits.data[ti];
					if !std.str.eq(a.trait_name(tdecl), bname) {
						continue;
					}
					let tmethods = a.trait_methods(tdecl);
					for let mut tm usize = 0; tm < (tmethods.len cast usize); tm += 1 {
						let m front.aosoa.FnDeclId = .{ raw = a.span_get(tmethods, tm) };
						if std.str.eq(a.fn_name(m), name)
							&& (!filter_macro
							|| a.fn_flag(m, front.aosoa.decl_flag.fn_decl.MACRO) == want_macro) {
							if found_sym != null
								&& (!std.str.eq(found_trait, bname)
								|| !SemaContext.type_lists_eq(&found_targs, &b_targs)) {
								b_targs.free_array();
								found_targs.free_array();
								return .{
									sym = null,
									is_ambiguous = true,
									conflict_a = found_trait,
									conflict_b = bname
								};
							}
							let prev_self ?*mut middle.types.StType = self.current_self_ty;
							let prev_gsubst = self.generic_subst.len;
							self.current_self_ty = u;
							self.push_trait_subst(tdecl, &b_targs);
							let mgps = a.fn_generic_params(m);
							for let mut gi usize = 0; gi < (mgps.len cast usize); gi += 1 {
								let gp front.aosoa.GenericParamId = .{
									raw = a.span_get(mgps, gi)
								};
								let gname []u8 = a.gparam_name(gp);
								let _ = self.generic_subst.push(
									&self.aosoa.arena,
									.{
										name = gname,
										is_const = a.gparam_kind(gp) == .Const,
										ty = self.tx.type_param(gname, gp.raw),
										const_val = 0,
										gp_id = gp.raw
									}
								);
							}
							let mut ptypes = front.aosoa.PtrList<middle.types.StType>.empty();
							let params = a.fn_params(m);
							for let mut pi usize = 0; pi < (params.len cast usize); pi += 1 {
								let pid front.aosoa.ParamId = .{ raw = a.span_get(params, pi) };
								let _ = ptypes.push(
									&self.aosoa.arena,
									self.resolve_type(a.param_ty(pid))
								);
							}
							let ret_tr = a.fn_ret(m);
							let rty *mut middle.types.StType = if ret_tr.is_valid() {
								self.resolve_type(ret_tr)
							} else {
								self.tx.unit_t
							};
							let fty *mut middle.types.StType = self.tx.function_of(
								ptypes,
								rty,
								a.fn_flag(m, front.aosoa.decl_flag.fn_decl.VARIADIC),
								middle.types.AbiKind.Stella
							);
							ptypes.free_array();
							self.generic_subst.len = prev_gsubst;
							self.current_self_ty = prev_self;
							let mut sym = middle.symbol.Symbol.new(
								middle.symbol.SymKind.Fn,
								name,
								a.fn_loc(m)
							);
							sym.ty = fty;
							sym.fn_decl = m;
							sym.is_pub = true;
							let raw ?*mut u8 = front.aosoa.arena_mem.try_alloc(
								&self.aosoa.arena,
								@of.size(middle.symbol.Symbol)
							);
							if raw == null {
								b_targs.free_array();
								found_targs.free_array();
								return empty;
							}
							let ptr = raw cast *mut middle.symbol.Symbol;
							*ptr = sym;
							found_sym = ptr;
							found_trait = bname;
							found_targs.free_array();
							found_targs = b_targs;
							break;
						}
					}
				}
				if found_sym == null || !std.str.eq(found_trait, bname) {
					b_targs.free_array();
				}
			}
			found_targs.free_array();
			return .{
				sym = found_sym,
				is_ambiguous = false,
				conflict_a = "",
				conflict_b = ""
			};
		}
		// Pass 1: inherent impl methods (skipped when restricted to a specific trait).
		if only_trait.len == 0 {
			for let mut i usize = 0; i < self.impl_methods.len; i += 1 {
				let e = self.impl_methods.data[i];
				if e.is_inherent && middle.types.eq(e.target_ty, u)
					&& std.str.eq(a.fn_name(e.fn_decl), name)
					&& (!filter_macro
					|| a.fn_flag(e.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO) == want_macro) {
					return .{
						sym = e.sym,
						is_ambiguous = false,
						conflict_a = "",
						conflict_b = ""
					};
				}
			}
			if u.generic_origin_name.len > 0 {
				let inh_sym = self.lookup_generic_impl_method(
					u,
					name,
					filter_macro,
					want_macro,
					true,
					""
				);
				if inh_sym != null {
					return .{
						sym = inh_sym,
						is_ambiguous = false,
						conflict_a = "",
						conflict_b = ""
					};
				}
			}
		}
		// Pass 2: trait impl methods (detect ambiguity across distinct traits/args).
		let mut trait_sym ?*mut middle.symbol.Symbol = null;
		let mut trait_name_hit []u8 = "";
		let mut trait_args_hit = front.aosoa.PtrList<middle.types.StType>.empty();
		for let mut i usize = 0; i < self.impl_methods.len; i += 1 {
			let e = self.impl_methods.data[i];
			if !e.is_inherent && middle.types.eq(e.target_ty, u)
				&& std.str.eq(a.fn_name(e.fn_decl), name)
				&& (!filter_macro
				|| a.fn_flag(e.fn_decl, front.aosoa.decl_flag.fn_decl.MACRO) == want_macro)
				&& (only_trait.len == 0 || std.str.eq(e.trait_name, only_trait))
				&& (only_trait_args == null
				|| SemaContext.type_lists_eq(&e.trait_args, only_trait_args)) {
				if trait_sym != null
					&& (!std.str.eq(trait_name_hit, e.trait_name)
					|| !SemaContext.type_lists_eq(&trait_args_hit, &e.trait_args)) {
					if only_trait.len == 0 && only_trait_args == null {
						let disamb = self.disambiguate_trait_method(
							u,
							name,
							filter_macro,
							want_macro
						);
						if disamb != null {
							return .{
								sym = disamb,
								is_ambiguous = false,
								conflict_a = "",
								conflict_b = ""
							};
						}
					}
					return .{
						sym = null,
						is_ambiguous = true,
						conflict_a = trait_name_hit,
						conflict_b = e.trait_name
					};
				}
				trait_sym = e.sym;
				trait_name_hit = e.trait_name;
				trait_args_hit = e.trait_args;
			}
		}
		if u.generic_origin_name.len > 0 {
			for let mut i usize = 0; i < self.generic_impls.len; i += 1 {
				let ge = self.generic_impls.data[i];
				let imp = ge.imp;
				if a.impl_is_inherent(imp) {
					continue;
				}
				let itn []u8 = a.impl_trait_name(imp);
				if only_trait.len > 0 && !std.str.eq(itn, only_trait) {
					continue;
				}
				if !self.generic_impl_matches_type(&ge, u) {
					continue;
				}
				let mut already_inst = false;
				if trait_sym != null && std.str.eq(trait_name_hit, itn) {
					let igps_c = self.impl_eff_gparams(imp);
					let gcnt_c usize = if (igps_c.len cast usize) < u.generic_args.len {
						igps_c.len cast usize
					} else {
						u.generic_args.len
					};
					let prev_sc = self.generic_subst.len;
					for let mut gk usize = 0; gk < gcnt_c; gk += 1 {
						let gpk front.aosoa.GenericParamId = .{
							raw = a.span_get(igps_c, gk)
						};
						let _ = self.generic_subst.push(
							&self.aosoa.arena,
							make_type_subst(a.gparam_name(gpk), u.generic_args.data[gk])
						);
					}
					let mut cand_targs = self.resolve_typeref_gargs(a.impl_trait_type(imp));
					self.generic_subst.len = prev_sc;
					already_inst = SemaContext.type_lists_eq(&trait_args_hit, &cand_targs);
					cand_targs.free_array();
				}
				if already_inst {
					continue;
				}
				let gsym = self.instantiate_generic_impl_entry(
					&ge,
					u,
					name,
					filter_macro,
					want_macro
				);
				if gsym != null {
					let ge_targs = self.impl_methods.data[self.impl_methods.len - 1].trait_args;
					if only_trait_args != null
						&& !SemaContext.type_lists_eq(&ge_targs, only_trait_args) {
						continue;
					}
					if trait_sym != null
						&& (!std.str.eq(trait_name_hit, itn)
						|| !SemaContext.type_lists_eq(&trait_args_hit, &ge_targs)) {
						if only_trait.len == 0 && only_trait_args == null {
							let disamb = self.disambiguate_trait_method(
								u,
								name,
								filter_macro,
								want_macro
							);
							if disamb != null {
								return .{
									sym = disamb,
									is_ambiguous = false,
									conflict_a = "",
									conflict_b = ""
								};
							}
						}
						return .{
							sym = null,
							is_ambiguous = true,
							conflict_a = trait_name_hit,
							conflict_b = itn
						};
					}
					trait_sym = gsym;
					trait_name_hit = itn;
					trait_args_hit = ge_targs;
				}
			}
		}
		.{
			sym = trait_sym,
			is_ambiguous = false,
			conflict_a = "",
			conflict_b = ""
		}
	}

	/// Resolves an ambiguous trait method call using the active trait impl or generic fn bounds.
	fn disambiguate_trait_method(
		self *mut SemaContext,
		u *mut middle.types.StType,
		name []u8,
		filter_macro bool,
		want_macro bool
	) ?*mut middle.symbol.Symbol {
		let a *front.aosoa.AoSoAContext = self.aosoa;
		let cur_self ?*mut middle.types.StType = self.current_self_ty;
		if self.current_trait_name.len > 0 && cur_self != null
			&& middle.types.eq(u, middle.types.underlying(cur_self)) {
			let res = self.lookup_impl_method_detailed(
				u,
				name,
				filter_macro,
				want_macro,
				self.current_trait_name,
				&self.current_trait_args
			);
			if res.sym != null && !res.is_ambiguous {
				return res.sym;
			}
		}
		if self.active_fn_gparams.len > 0 {
			let mut matched ?*mut middle.symbol.Symbol = null;
			let mut match_count usize = 0;
			for let mut i usize = 0; i < (self.active_fn_gparams.len cast usize); i += 1 {
				let gp front.aosoa.GenericParamId = .{
					raw = a.span_get(self.active_fn_gparams, i)
				};
				if a.gparam_kind(gp) != front.aosoa.GenericParamKind.Type {
					continue;
				}
				let bounds = a.gparam_trait_bounds(gp);
				if bounds.len == 0 {
					continue;
				}
				let gp_name []u8 = a.gparam_name(gp);
				let mut sub_ty ?*mut middle.types.StType = null;
				for let mut si usize = self.generic_subst.len; si > 0; si -= 1 {
					let se = self.generic_subst.data[si - 1];
					if !se.is_const && std.str.eq(se.name, gp_name) {
						sub_ty = se.ty;
						break;
					}
				}
				if sub_ty == null || !middle.types.eq(middle.types.underlying(sub_ty), u) {
					continue;
				}
				for let mut bi usize = 0; bi < (bounds.len cast usize); bi += 1 {
					let btr front.aosoa.TypeRefId = .{ raw = a.span_get(bounds, bi) };
					let bpath = a.typeref_path(btr);
					if bpath.len == 0 {
						continue;
					}
					let bname []u8 = a.str(.{
						raw = a.span_get(bpath, (bpath.len - 1) cast usize)
					});
					let mut b_targs = self.resolve_typeref_gargs(btr);
					let res = self.lookup_impl_method_detailed(
						u,
						name,
						filter_macro,
						want_macro,
						bname,
						&b_targs
					);
					b_targs.free_array();
					if res.sym != null && !res.is_ambiguous {
						if matched != res.sym {
							matched = res.sym;
							match_count += 1;
						}
					}
				}
			}
			if match_count == 1 {
				return matched;
			}
		}
		null
	}

	fn lookup_generic_impl_method(
		self *mut SemaContext,
		u *mut middle.types.StType,
		name []u8,
		filter_macro bool,
		want_macro bool,
		want_inherent bool,
		only_trait []u8
	) ?*mut middle.symbol.Symbol {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		for let mut i usize = 0; i < self.generic_impls.len; i += 1 {
			let ge = self.generic_impls.data[i];
			let imp = ge.imp;
			if a.impl_is_inherent(imp) != want_inherent {
				continue;
			}
			if !want_inherent && only_trait.len > 0
				&& !std.str.eq(a.impl_trait_name(imp), only_trait) {
				continue;
			}
			if !self.generic_impl_matches_type(&ge, u) {
				continue;
			}
			let msym = self.instantiate_generic_impl_entry(&ge, u, name, filter_macro, want_macro);
			if msym != null {
				return msym;
			}
		}
		null
	}

	fn instantiate_generic_impl_entry(
		self *mut SemaContext,
		ge *GenericImplEntry,
		u *mut middle.types.StType,
		name []u8,
		filter_macro bool,
		want_macro bool
	) ?*mut middle.symbol.Symbol {
		let a *mut front.aosoa.AoSoAContext = self.aosoa;
		let imp = ge.imp;
		let itt = a.impl_target_type(imp);
		let mut m front.aosoa.FnDeclId = front.aosoa.null_id.decl.FN;
		let mut default_trait_name []u8 = "";
		let methods = a.impl_methods(imp);
		for let mut j usize = 0; j < (methods.len cast usize); j += 1 {
			let cand front.aosoa.FnDeclId = .{ raw = a.span_get(methods, j) };
			if std.str.eq(a.fn_name(cand), name)
				&& a.fn_generic_params(cand).len == 0
				&& (!filter_macro
				|| a.fn_flag(cand, front.aosoa.decl_flag.fn_decl.MACRO) == want_macro) {
				m = cand;
				break;
			}
		}
		if m.is_null() && !a.impl_is_inherent(imp) && a.impl_trait_name(imp).len > 0 {
			let itn []u8 = a.impl_trait_name(imp);
			for let mut ti usize = 0; ti < self.traits.len; ti += 1 {
				let tdecl = self.traits.data[ti];
				if std.str.eq(a.trait_name(tdecl), itn) {
					let tmethods = a.trait_methods(tdecl);
					let tm_len = (tmethods.len cast usize);
					for let mut tm usize = 0; tm < tm_len; tm += 1 {
						let dm front.aosoa.FnDeclId = .{ raw = a.span_get(tmethods, tm) };
						if std.str.eq(a.fn_name(dm), name)
							&& a.fn_body(dm).is_valid()
							&& a.fn_generic_params(dm).len == 0
							&& (!filter_macro
							|| a.fn_flag(dm, front.aosoa.decl_flag.fn_decl.MACRO) == want_macro) {
							m = dm;
							default_trait_name = itn;
							break;
						}
					}
					break;
				}
			}
		}
		if m.is_null() {
			return null;
		}
		let prev_len = self.generic_subst.len;
		let mut eff_gparams = a.impl_generic_params(imp);
		if eff_gparams.len == 0 && a.typeref_generic_args(itt).len > 0 {
			let it_gargs = a.typeref_generic_args(itt);
			let mut gbuf front.aosoa.ValList<u32>;
			gbuf.init();
			for let mut k usize = 0; k < (it_gargs.len cast usize); k += 1 {
				let ga front.aosoa.GenericArgId = .{ raw = a.span_get(it_gargs, k) };
				let atr = a.garg_ty(ga);
				let mut aname []u8 = "";
				if atr.is_valid() {
					let ap = a.typeref_path(atr);
					if ap.len > 0 {
						aname = a.str(.{ raw = a.span_get(ap, 0) });
					}
				}
				let gp front.aosoa.GenericParamId = a.alloc_generic_param(
					front.aosoa.GenericParamKind.Type,
					aname,
					a.impl_loc(imp)
				);
				let _ = gbuf.push(&self.aosoa.arena, gp.raw);
			}
			eff_gparams = a.push_u32_span(gbuf.data[0..gbuf.len]);
		}
		let count usize = if (eff_gparams.len cast usize) < u.generic_args.len {
			(eff_gparams.len cast usize)
		} else {
			u.generic_args.len
		};
		let mut bounds_ok = true;
		for let mut k usize = 0; k < count; k += 1 {
			let gp front.aosoa.GenericParamId = .{ raw = a.span_get(eff_gparams, k) };
			if !middle.sema.generics.type_set_constraint.matches(a, gp, u.generic_args.data[k])
				|| self.first_unsatisfied_trait_bound(gp, u.generic_args.data[k]).is_valid() {
				bounds_ok = false;
				break;
			}
		}
		if !bounds_ok {
			return null;
		}
		for let mut k usize = 0; k < count; k += 1 {
			let gp front.aosoa.GenericParamId = .{ raw = a.span_get(eff_gparams, k) };
			let sub middle.sema.generics.GenericSubstEntry = .{
				name = a.gparam_name(gp),
				is_const = false,
				ty = u.generic_args.data[k],
				const_val = 0,
				gp_id = 0
			};
			let _ = self.generic_subst.push(&self.aosoa.arena, sub);
		}
		let is_inh = a.impl_is_inherent(imp);
		let tr_name []u8 = if is_inh { "" } else { a.impl_trait_name(imp) };
		let mut tr_args = front.aosoa.PtrList<middle.types.StType>.empty();
		let mut tr_gps = front.aosoa.EMPTY_SPAN;
		if !is_inh && tr_name.len > 0 {
			tr_args = self.resolve_typeref_gargs(a.impl_trait_type(imp));
			let td = self.find_trait_decl(tr_name);
			if td.is_valid() {
				tr_gps = a.trait_generic_params(td);
				self.push_trait_subst(td, &tr_args);
			}
		}
		let msym ?*mut middle.symbol.Symbol = self.register_impl_method(
			u,
			m,
			&ge.mod_path,
			is_inh,
			tr_name
		);
		if msym == null {
			tr_args.free_array();
			self.generic_subst.len = prev_len;
			return null;
		}
		self.impl_methods.data[self.impl_methods.len - 1].trait_args = tr_args;
		self.impl_methods.data[self.impl_methods.len - 1].trait_gparams = tr_gps;
		if default_trait_name.len > 0 {
			msym.is_pub = true;
			let old_m []u8 = msym.mangled;
			let mbuf ?[*]mut u8 = front.aosoa.arena_mem.try_alloc(
				&self.aosoa.arena,
				default_trait_name.len + 1 + old_m.len
			) cast ?[*]mut u8;
			if mbuf != null {
				std.mem.copy(mbuf, default_trait_name.ptr, default_trait_name.len);
				mbuf[default_trait_name.len] = '$' cast u8;
				std.mem.copy(
					(&mbuf[default_trait_name.len + 1]) cast [*]mut u8,
					old_m.ptr,
					old_m.len
				);
				msym.mangled = mbuf[0..(default_trait_name.len + 1 + old_m.len)];
			}
		}
		self.impl_methods.data[self.impl_methods.len - 1].generic_params = eff_gparams;
		if !a.fn_flag(m, front.aosoa.decl_flag.fn_decl.MACRO) {
			let prev_self ?*mut middle.types.StType = self.current_self_ty;
			let prev_mod ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
			let prev_imp = self.in_imported_mod;
			let prev_tname []u8 = self.current_trait_name;
			let prev_targs = self.current_trait_args;
			let cur_im = self.impl_methods.data[self.impl_methods.len - 1];
			self.current_self_ty = u;
			self.current_mod_path = &ge.mod_path;
			if !cur_im.is_inherent && cur_im.trait_name.len > 0 {
				self.current_trait_name = cur_im.trait_name;
				self.current_trait_args = cur_im.trait_args;
			}
			if ge.is_imported {
				self.in_imported_mod = true;
			}
			self.check_fn_body(m);
			self.current_trait_name = prev_tname;
			self.current_trait_args = prev_targs;
			self.in_imported_mod = prev_imp;
			self.current_self_ty = prev_self;
			self.current_mod_path = prev_mod;
		}
		self.generic_subst.len = prev_len;
		msym
	}

	/// Evaluates a constant expression with full module-qualified symbol lookup.
	pub fn eval_const(
		self *mut SemaContext,
		e front.aosoa.ExprId,
		expected ?*mut middle.types.StType = null
	) middle.sema.const_eval.ConstVal {
		let cv = middle.sema.const_eval.eval.expr(
			self.diag,
			self.aosoa,
			e,
			&self.scopes,
			&self.tx,
			self cast *opaque,
			sema_const_lookup,
			expected
		);
		if cv.kind != .Invalid {
			return cv;
		}
		if e.is_valid() {
			let ct_v = ct.eval.expr(self, e, null, expected, 0);
			match ct_v.kind {
				.Int => return middle.sema.const_eval.make_const.integer(ct_v.int_val),
				.Float => return middle.sema.const_eval.make_const.floating(ct_v.flt_val),
				.Bool => return middle.sema.const_eval.make_const.boolean(ct_v.bool_val),
				.Str => return middle.sema.const_eval.make_const.string(ct_v.str_val),
				.Null => return middle.sema.const_eval.make_const.null_value(),
				_ => {}
			}
		}
		cv
	}

	/// Resolves a named type-ref path (e.g., `N` or `mod.CONST`) to an integer constant.
	pub fn resolve_const_typeref(
		self *SemaContext,
		gty front.aosoa.TypeRefId,
		out_val *mut u64
	) bool {
		let a *front.aosoa.AoSoAContext = self.aosoa;
		let gtp = a.typeref_path(gty);
		if gtp.len == 1 {
			let aname []u8 = a.str(.{ raw = a.span_get(gtp, 0) });
			for let mut si usize = self.generic_subst.len; si > 0; {
				si -= 1;
				if self.generic_subst.data[si].is_const
					&& std.str.eq(self.generic_subst.data[si].name, aname) {
					*out_val = self.generic_subst.data[si].const_val cast u64;
					return true;
				}
			}
			let mut csym ?*mut middle.symbol.Symbol = null;
			if self.current_mod_path != null {
				csym = self.lookup_in_mod_or_parents(self.current_mod_path, aname);
			}
			if csym == null {
				csym = self.scopes.lookup(aname);
			}
			if csym != null && csym.has_const_value {
				csym.used = true;
				*out_val = csym.const_int_val;
				return true;
			}
		} else if gtp.len >= 2 {
			let qsym ?*mut middle.symbol.Symbol = self.lookup_qualified_span(gtp, gtp.len);
			if qsym != null && qsym.has_const_value {
				qsym.used = true;
				*out_val = qsym.const_int_val;
				return true;
			}
		}
		false
	}
}

fn sema_const_lookup(raw_ctx *opaque, e front.aosoa.ExprId) ?*middle.symbol.Symbol {
	let self = raw_ctx cast *SemaContext;
	let a *mut front.aosoa.AoSoAContext = self.aosoa;
	if e.is_null() {
		return null;
	}
	match a.expr_kind(e) {
		.Ident => {
			let path = a.expr_path(e);
			if path.len == 1 {
				let name []u8 = a.str(.{ raw = a.span_get(path, 0) });
				let cmp ?*front.aosoa.ValList<[]u8> = self.current_mod_path;
				if cmp != null {
					let msym ?*mut middle.symbol.Symbol = self.lookup_in_mod_or_parents(cmp, name);
					if msym != null {
						msym.used = true;
						a.set_expr_sema_sym(e, msym cast *opaque);
						return msym;
					}
				}
				let sym ?*mut middle.symbol.Symbol = self.scopes.lookup(name);
				if sym != null {
					sym.used = true;
					a.set_expr_sema_sym(e, sym cast *opaque);
					return sym;
				}
			} else if path.len > 1 {
				let qsym ?*mut middle.symbol.Symbol = self.lookup_qualified_span(path, path.len);
				if qsym != null {
					qsym.used = true;
					a.set_expr_sema_sym(e, qsym cast *opaque);
					return qsym;
				}
			}
			null
		}
		.Member => {
			let mut chain front.aosoa.ValList<[]u8> = front.aosoa.ValList<[]u8>.empty();
			if extract_member_chain(a, e, &chain) && chain.len >= 2 {
				let qsym ?*mut middle.symbol.Symbol = self.lookup_qualified(&chain, chain.len);
				chain.free_array();
				if qsym != null {
					qsym.used = true;
					a.set_expr_sema_sym(e, qsym cast *opaque);
					return qsym;
				}
				return null;
			}
			chain.free_array();
			null
		}
		_ => null
	}
}
