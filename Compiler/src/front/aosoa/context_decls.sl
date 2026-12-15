mod front.aosoa;
import "front/log.sl";

impl AoSoAContext {
	/// Allocates a `TopDeclId` with `kind` and `payload`.
	pub fn alloc_top_decl(self *mut Self, kind TopKind, payload u32) TopDeclId {
		let idx = self.top_decls.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.decl.TOP;
		}
		let c *mut TopDeclChunk = self.top_decls.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.kind[lane] = kind;
		c.payload[lane] = payload;
		.{ raw = idx }
	}

	/// Returns `top kind` for the given node handle.
	pub fn top_kind(self *Self, id TopDeclId) TopKind {
		self.top_decls.chunk(id.raw).kind[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `top payload` for the given node handle.
	pub fn top_payload(self *Self, id TopDeclId) u32 {
		self.top_decls.chunk(id.raw).payload[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `top payload` on the target node.
	pub fn set_top_payload(self *mut Self, id TopDeclId, p u32) {
		self.top_decls.chunk_mut(id.raw).payload[(id.raw & chunk.LANE_MASK) cast usize] = p;
	}

	/// Allocates a `ModDeclId`.
	pub fn alloc_mod_decl(self *mut Self, name []u8, loc front.log.SourceLoc) ModDeclId {
		let idx = self.mod_decls.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.decl.MOD;
		}
		let sid = self.intern_str(name);
		let c *mut ModDeclChunk = self.mod_decls.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.name[lane] = sid;
		c.loc[lane] = loc;
		c.attrs_loc[lane] = front.log.SourceLoc.empty();
		.{ raw = idx }
	}

	/// Returns `mod name` for the given node handle.
	pub fn mod_name(self *Self, id ModDeclId) []u8 {
		self.str(self.mod_decls.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `mod body` for the given node handle.
	pub fn mod_body(self *Self, id ModDeclId) SpanU32 {
		let c *ModDeclChunk = self.mod_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.body_start[lane], len = c.body_len[lane] }
	}

	/// Sets `mod body` on the target node.
	pub fn set_mod_body(self *mut Self, id ModDeclId, sp SpanU32) {
		let c *mut ModDeclChunk = self.mod_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.body_start[lane] = sp.start;
		c.body_len[lane] = sp.len;
	}

	/// Returns `mod is pub` for the given node handle.
	pub fn mod_is_pub(self *Self, id ModDeclId) bool {
		self.mod_decls.chunk(id.raw).is_pub[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `mod is pub` on the target node.
	pub fn set_mod_is_pub(self *mut Self, id ModDeclId, v bool) {
		self.mod_decls.chunk_mut(id.raw).is_pub[(id.raw & chunk.LANE_MASK) cast usize] = v;
	}

	/// Returns `mod loc` for the given node handle.
	pub fn mod_loc(self *Self, id ModDeclId) front.log.SourceLoc {
		self.mod_decls.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `mod attrs` for the given node handle.
	pub fn mod_attrs(self *Self, id ModDeclId) SpanU32 {
		let c *ModDeclChunk = self.mod_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.attrs_start[lane], len = c.attrs_len[lane] }
	}

	/// Sets `mod attrs` on the target node.
	pub fn set_mod_attrs(self *mut Self, id ModDeclId, sp SpanU32, loc front.log.SourceLoc) {
		let c *mut ModDeclChunk = self.mod_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.attrs_start[lane] = sp.start;
		c.attrs_len[lane] = sp.len;
		c.attrs_loc[lane] = loc;
	}

	/// Allocates a `FnDeclId`.
	pub fn alloc_fn_decl(self *mut Self, name []u8, loc front.log.SourceLoc) FnDeclId {
		let idx = self.fn_decls.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.decl.FN;
		}
		let sid = self.intern_str(name);
		let c *mut FnDeclChunk = self.fn_decls.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.name[lane] = sid;
		c.loc[lane] = loc;
		c.attrs_loc[lane] = front.log.SourceLoc.empty();
		.{ raw = idx }
	}

	/// Returns `fn name` for the given node handle.
	pub fn fn_name(self *Self, id FnDeclId) []u8 {
		self.str(self.fn_decls.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Sets `fn name` on the target node.
	pub fn set_fn_name(self *mut Self, id FnDeclId, name []u8) {
		let sid = self.intern_str(name);
		self.fn_decls.chunk_mut(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize] = sid;
	}

	/// Returns `fn flag` for the given node handle.
	pub fn fn_flag(self *Self, id FnDeclId, mask u8) bool {
		(self.fn_decls.chunk(id.raw).flags[(id.raw & chunk.LANE_MASK) cast usize] & mask) != 0
	}

	/// Sets `fn flag` on the target node.
	pub fn set_fn_flag(self *mut Self, id FnDeclId, mask u8, val bool) {
		let c *mut FnDeclChunk = self.fn_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if val {
			c.flags[lane] = c.flags[lane] | mask;
		} else {
			c.flags[lane] = c.flags[lane] & ~mask;
		}
	}

	/// Returns `fn ret` for the given node handle.
	pub fn fn_ret(self *Self, id FnDeclId) TypeRefId {
		self.fn_decls.chunk(id.raw).ret[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `fn ret` on the target node.
	pub fn set_fn_ret(self *mut Self, id FnDeclId, r TypeRefId) {
		self.fn_decls.chunk_mut(id.raw).ret[(id.raw & chunk.LANE_MASK) cast usize] = r;
	}

	/// Returns `fn body` for the given node handle.
	pub fn fn_body(self *Self, id FnDeclId) StmtId {
		self.fn_decls.chunk(id.raw).body[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `fn body` on the target node.
	pub fn set_fn_body(self *mut Self, id FnDeclId, b StmtId) {
		self.fn_decls.chunk_mut(id.raw).body[(id.raw & chunk.LANE_MASK) cast usize] = b;
	}

	/// Returns `fn loc` for the given node handle.
	pub fn fn_loc(self *Self, id FnDeclId) front.log.SourceLoc {
		self.fn_decls.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `fn params` for the given node handle.
	pub fn fn_params(self *Self, id FnDeclId) SpanU32 {
		let c *FnDeclChunk = self.fn_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.params_start[lane], len = c.params_len[lane] }
	}

	/// Sets `fn params` on the target node.
	pub fn set_fn_params(self *mut Self, id FnDeclId, sp SpanU32) {
		let c *mut FnDeclChunk = self.fn_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.params_start[lane] = sp.start;
		c.params_len[lane] = sp.len;
	}

	/// Returns `fn generic params` for the given node handle.
	pub fn fn_generic_params(self *Self, id FnDeclId) SpanU32 {
		let c *FnDeclChunk = self.fn_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.generic_params_start[lane], len = c.generic_params_len[lane] }
	}

	/// Sets `fn generic params` on the target node.
	pub fn set_fn_generic_params(self *mut Self, id FnDeclId, sp SpanU32) {
		let c *mut FnDeclChunk = self.fn_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.generic_params_start[lane] = sp.start;
		c.generic_params_len[lane] = sp.len;
	}

	/// Returns `fn attrs` for the given node handle.
	pub fn fn_attrs(self *Self, id FnDeclId) SpanU32 {
		let c *FnDeclChunk = self.fn_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.attrs_start[lane], len = c.attrs_len[lane] }
	}

	/// Returns `fn attrs loc` for the given node handle.
	pub fn fn_attrs_loc(self *Self, id FnDeclId) front.log.SourceLoc {
		self.fn_decls.chunk(id.raw).attrs_loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `fn attrs` on the target node.
	pub fn set_fn_attrs(self *mut Self, id FnDeclId, sp SpanU32, loc front.log.SourceLoc) {
		let c *mut FnDeclChunk = self.fn_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.attrs_start[lane] = sp.start;
		c.attrs_len[lane] = sp.len;
		c.attrs_loc[lane] = loc;
	}

	/// Allocates a `StructDeclId`.
	pub fn alloc_struct_decl(self *mut Self, name []u8, loc front.log.SourceLoc) StructDeclId {
		let idx = self.struct_decls.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.decl.STRUCT;
		}
		let sid = self.intern_str(name);
		let c *mut AggregateDeclChunk = self.struct_decls.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.name[lane] = sid;
		c.loc[lane] = loc;
		c.attrs_loc[lane] = front.log.SourceLoc.empty();
		.{ raw = idx }
	}

	/// Returns `struct name` for the given node handle.
	pub fn struct_name(self *Self, id StructDeclId) []u8 {
		self.str(self.struct_decls.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `struct flag` for the given node handle.
	pub fn struct_flag(self *Self, id StructDeclId, mask u8) bool {
		(self.struct_decls.chunk(id.raw).flags[(id.raw & chunk.LANE_MASK) cast usize] & mask) != 0
	}

	/// Sets `struct flag` on the target node.
	pub fn set_struct_flag(self *mut Self, id StructDeclId, mask u8, val bool) {
		let c *mut AggregateDeclChunk = self.struct_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if val {
			c.flags[lane] = c.flags[lane] | mask;
		} else {
			c.flags[lane] = c.flags[lane] & ~mask;
		}
	}

	/// Returns `struct loc` for the given node handle.
	pub fn struct_loc(self *Self, id StructDeclId) front.log.SourceLoc {
		self.struct_decls.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns the number of struct field entries.
	pub fn struct_field_count(self *Self, id StructDeclId) u32 {
		self.struct_decls.chunk(id.raw).field_len[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `struct field name` for the given node handle.
	pub fn struct_field_name(self *Self, id StructDeclId, i usize) []u8 {
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		let start = self.struct_decls.chunk(id.raw).field_names_start[lane];
		self.str(.{ raw = self.u32_pool.get(start + (i cast u32)) })
	}

	/// Returns `struct field type` for the given node handle.
	pub fn struct_field_type(self *Self, id StructDeclId, i usize) TypeRefId {
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		let start = self.struct_decls.chunk(id.raw).field_types_start[lane];
		.{ raw = self.u32_pool.get(start + (i cast u32)) }
	}

	/// Returns `struct field is pub` for the given node handle.
	pub fn struct_field_is_pub(self *Self, id StructDeclId, i usize) bool {
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		let start = self.struct_decls.chunk(id.raw).field_is_pub_start[lane];
		self.u32_pool.get(start + (i cast u32)) != 0
	}

	/// Sets `struct fields` on the target node.
	pub fn set_struct_fields(
		self *mut Self,
		id StructDeclId,
		names SpanU32,
		types SpanU32,
		is_pub SpanU32
	) {
		let c *mut AggregateDeclChunk = self.struct_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.field_names_start[lane] = names.start;
		c.field_types_start[lane] = types.start;
		c.field_is_pub_start[lane] = is_pub.start;
		c.field_len[lane] = names.len;
	}

	/// Returns `struct generic params` for the given node handle.
	pub fn struct_generic_params(self *Self, id StructDeclId) SpanU32 {
		let c *AggregateDeclChunk = self.struct_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.generic_params_start[lane], len = c.generic_params_len[lane] }
	}

	/// Sets `struct generic params` on the target node.
	pub fn set_struct_generic_params(self *mut Self, id StructDeclId, sp SpanU32) {
		let c *mut AggregateDeclChunk = self.struct_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.generic_params_start[lane] = sp.start;
		c.generic_params_len[lane] = sp.len;
	}

	/// Returns `struct attrs` for the given node handle.
	pub fn struct_attrs(self *Self, id StructDeclId) SpanU32 {
		let c *AggregateDeclChunk = self.struct_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.attrs_start[lane], len = c.attrs_len[lane] }
	}

	/// Sets `struct attrs` on the target node.
	pub fn set_struct_attrs(
		self *mut Self,
		id StructDeclId,
		sp SpanU32,
		loc front.log.SourceLoc
	) {
		let c *mut AggregateDeclChunk = self.struct_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.attrs_start[lane] = sp.start;
		c.attrs_len[lane] = sp.len;
		c.attrs_loc[lane] = loc;
	}

	/// Allocates a `UnionDeclId`.
	pub fn alloc_union_decl(self *mut Self, name []u8, loc front.log.SourceLoc) UnionDeclId {
		let idx = self.union_decls.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.decl.UNION;
		}
		let sid = self.intern_str(name);
		let c *mut AggregateDeclChunk = self.union_decls.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.name[lane] = sid;
		c.loc[lane] = loc;
		c.attrs_loc[lane] = front.log.SourceLoc.empty();
		.{ raw = idx }
	}

	/// Returns `union name` for the given node handle.
	pub fn union_name(self *Self, id UnionDeclId) []u8 {
		self.str(self.union_decls.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `union flag` for the given node handle.
	pub fn union_flag(self *Self, id UnionDeclId, mask u8) bool {
		(self.union_decls.chunk(id.raw).flags[(id.raw & chunk.LANE_MASK) cast usize] & mask) != 0
	}

	/// Sets `union flag` on the target node.
	pub fn set_union_flag(self *mut Self, id UnionDeclId, mask u8, val bool) {
		let c *mut AggregateDeclChunk = self.union_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if val {
			c.flags[lane] = c.flags[lane] | mask;
		} else {
			c.flags[lane] = c.flags[lane] & ~mask;
		}
	}

	/// Returns `union loc` for the given node handle.
	pub fn union_loc(self *Self, id UnionDeclId) front.log.SourceLoc {
		self.union_decls.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns the number of union field entries.
	pub fn union_field_count(self *Self, id UnionDeclId) u32 {
		self.union_decls.chunk(id.raw).field_len[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `union field name` for the given node handle.
	pub fn union_field_name(self *Self, id UnionDeclId, i usize) []u8 {
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		let start = self.union_decls.chunk(id.raw).field_names_start[lane];
		self.str(.{ raw = self.u32_pool.get(start + (i cast u32)) })
	}

	/// Returns `union field type` for the given node handle.
	pub fn union_field_type(self *Self, id UnionDeclId, i usize) TypeRefId {
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		let start = self.union_decls.chunk(id.raw).field_types_start[lane];
		.{ raw = self.u32_pool.get(start + (i cast u32)) }
	}

	/// Returns `union field is pub` for the given node handle.
	pub fn union_field_is_pub(self *Self, id UnionDeclId, i usize) bool {
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		let start = self.union_decls.chunk(id.raw).field_is_pub_start[lane];
		self.u32_pool.get(start + (i cast u32)) != 0
	}

	/// Sets `union fields` on the target node.
	pub fn set_union_fields(
		self *mut Self,
		id UnionDeclId,
		names SpanU32,
		types SpanU32,
		is_pub SpanU32
	) {
		let c *mut AggregateDeclChunk = self.union_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.field_names_start[lane] = names.start;
		c.field_types_start[lane] = types.start;
		c.field_is_pub_start[lane] = is_pub.start;
		c.field_len[lane] = names.len;
	}

	/// Returns `union generic params` for the given node handle.
	pub fn union_generic_params(self *Self, id UnionDeclId) SpanU32 {
		let c *AggregateDeclChunk = self.union_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.generic_params_start[lane], len = c.generic_params_len[lane] }
	}

	/// Sets `union generic params` on the target node.
	pub fn set_union_generic_params(self *mut Self, id UnionDeclId, sp SpanU32) {
		let c *mut AggregateDeclChunk = self.union_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.generic_params_start[lane] = sp.start;
		c.generic_params_len[lane] = sp.len;
	}

	/// Returns `union attrs` for the given node handle.
	pub fn union_attrs(self *Self, id UnionDeclId) SpanU32 {
		let c *AggregateDeclChunk = self.union_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.attrs_start[lane], len = c.attrs_len[lane] }
	}

	/// Sets `union attrs` on the target node.
	pub fn set_union_attrs(
		self *mut Self,
		id UnionDeclId,
		sp SpanU32,
		loc front.log.SourceLoc
	) {
		let c *mut AggregateDeclChunk = self.union_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.attrs_start[lane] = sp.start;
		c.attrs_len[lane] = sp.len;
		c.attrs_loc[lane] = loc;
	}

	/// Allocates a `TypeBindingDeclId`.
	pub fn alloc_tb_decl(self *mut Self, name []u8, loc front.log.SourceLoc) TypeBindingDeclId {
		let idx = self.tb_decls.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.decl.TYPE_BINDING;
		}
		let sid = self.intern_str(name);
		let c *mut TypeBindingDeclChunk = self.tb_decls.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.name[lane] = sid;
		c.loc[lane] = loc;
		c.attrs_loc[lane] = front.log.SourceLoc.empty();
		.{ raw = idx }
	}

	/// Returns `tb name` for the given node handle.
	pub fn tb_name(self *Self, id TypeBindingDeclId) []u8 {
		self.str(self.tb_decls.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `tb target` for the given node handle.
	pub fn tb_target(self *Self, id TypeBindingDeclId) TypeRefId {
		self.tb_decls.chunk(id.raw).target[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `tb target` on the target node.
	pub fn set_tb_target(self *mut Self, id TypeBindingDeclId, t TypeRefId) {
		self.tb_decls.chunk_mut(id.raw).target[(id.raw & chunk.LANE_MASK) cast usize] = t;
	}

	/// Returns `tb is pub` for the given node handle.
	pub fn tb_is_pub(self *Self, id TypeBindingDeclId) bool {
		self.tb_decls.chunk(id.raw).is_pub[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `tb is pub` on the target node.
	pub fn set_tb_is_pub(self *mut Self, id TypeBindingDeclId, v bool) {
		self.tb_decls.chunk_mut(id.raw).is_pub[(id.raw & chunk.LANE_MASK) cast usize] = v;
	}

	/// Returns `tb loc` for the given node handle.
	pub fn tb_loc(self *Self, id TypeBindingDeclId) front.log.SourceLoc {
		self.tb_decls.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `tb generic params` for the given node handle.
	pub fn tb_generic_params(self *Self, id TypeBindingDeclId) SpanU32 {
		let c *TypeBindingDeclChunk = self.tb_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.generic_params_start[lane], len = c.generic_params_len[lane] }
	}

	/// Sets `tb generic params` on the target node.
	pub fn set_tb_generic_params(self *mut Self, id TypeBindingDeclId, sp SpanU32) {
		let c *mut TypeBindingDeclChunk = self.tb_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.generic_params_start[lane] = sp.start;
		c.generic_params_len[lane] = sp.len;
	}

	/// Returns `tb attrs` for the given node handle.
	pub fn tb_attrs(self *Self, id TypeBindingDeclId) SpanU32 {
		let c *TypeBindingDeclChunk = self.tb_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.attrs_start[lane], len = c.attrs_len[lane] }
	}

	/// Sets `tb attrs` on the target node.
	pub fn set_tb_attrs(
		self *mut Self,
		id TypeBindingDeclId,
		sp SpanU32,
		loc front.log.SourceLoc
	) {
		let c *mut TypeBindingDeclChunk = self.tb_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.attrs_start[lane] = sp.start;
		c.attrs_len[lane] = sp.len;
		c.attrs_loc[lane] = loc;
	}

	/// Allocates a `GlobalDeclId`.
	pub fn alloc_global_decl(self *mut Self, name []u8, loc front.log.SourceLoc) GlobalDeclId {
		let idx = self.global_decls.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.decl.GLOBAL;
		}
		let sid = self.intern_str(name);
		let c *mut GlobalDeclChunk = self.global_decls.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.name[lane] = sid;
		c.loc[lane] = loc;
		c.attrs_loc[lane] = front.log.SourceLoc.empty();
		.{ raw = idx }
	}

	/// Returns `global name` for the given node handle.
	pub fn global_name(self *Self, id GlobalDeclId) []u8 {
		self.str(self.global_decls.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `global flag` for the given node handle.
	pub fn global_flag(self *Self, id GlobalDeclId, mask u8) bool {
		(self.global_decls.chunk(id.raw).flags[(id.raw & chunk.LANE_MASK) cast usize] & mask) != 0
	}

	/// Sets `global flag` on the target node.
	pub fn set_global_flag(self *mut Self, id GlobalDeclId, mask u8, val bool) {
		let c *mut GlobalDeclChunk = self.global_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if val {
			c.flags[lane] = c.flags[lane] | mask;
		} else {
			c.flags[lane] = c.flags[lane] & ~mask;
		}
	}

	/// Returns `global ty` for the given node handle.
	pub fn global_ty(self *Self, id GlobalDeclId) TypeRefId {
		self.global_decls.chunk(id.raw).ty[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `global ty` on the target node.
	pub fn set_global_ty(self *mut Self, id GlobalDeclId, t TypeRefId) {
		self.global_decls.chunk_mut(id.raw).ty[(id.raw & chunk.LANE_MASK) cast usize] = t;
	}

	/// Returns `global init` for the given node handle.
	pub fn global_init(self *Self, id GlobalDeclId) ExprId {
		self.global_decls.chunk(id.raw).init[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `global init` on the target node.
	pub fn set_global_init(self *mut Self, id GlobalDeclId, e ExprId) {
		self.global_decls.chunk_mut(id.raw).init[(id.raw & chunk.LANE_MASK) cast usize] = e;
	}

	/// Returns `global loc` for the given node handle.
	pub fn global_loc(self *Self, id GlobalDeclId) front.log.SourceLoc {
		self.global_decls.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `global attrs` for the given node handle.
	pub fn global_attrs(self *Self, id GlobalDeclId) SpanU32 {
		let c *GlobalDeclChunk = self.global_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.attrs_start[lane], len = c.attrs_len[lane] }
	}

	/// Sets `global attrs` on the target node.
	pub fn set_global_attrs(
		self *mut Self,
		id GlobalDeclId,
		sp SpanU32,
		loc front.log.SourceLoc
	) {
		let c *mut GlobalDeclChunk = self.global_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.attrs_start[lane] = sp.start;
		c.attrs_len[lane] = sp.len;
		c.attrs_loc[lane] = loc;
	}

	/// Allocates an `ImportDeclId`.
	pub fn alloc_import_decl(
		self *mut Self,
		written_path []u8,
		loc front.log.SourceLoc
	) ImportDeclId {
		let idx = self.import_decls.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.decl.IMPORT;
		}
		let sid = self.intern_str(written_path);
		let c *mut ImportDeclChunk = self.import_decls.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.written_path[lane] = sid;
		c.loc[lane] = loc;
		c.attrs_loc[lane] = front.log.SourceLoc.empty();
		.{ raw = idx }
	}

	/// Returns `import written path` for the given node handle.
	pub fn import_written_path(self *Self, id ImportDeclId) []u8 {
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		self.str(self.import_decls.chunk(id.raw).written_path[lane])
	}

	/// Returns `import path` for the given node handle.
	pub fn import_path(self *Self, id ImportDeclId) SpanU32 {
		let c *ImportDeclChunk = self.import_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.path_start[lane], len = c.path_len[lane] }
	}

	/// Sets `import path` on the target node.
	pub fn set_import_path(self *mut Self, id ImportDeclId, sp SpanU32) {
		let c *mut ImportDeclChunk = self.import_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.path_start[lane] = sp.start;
		c.path_len[lane] = sp.len;
	}

	/// Returns `import is pub` for the given node handle.
	pub fn import_is_pub(self *Self, id ImportDeclId) bool {
		self.import_decls.chunk(id.raw).is_pub[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `import is pub` on the target node.
	pub fn set_import_is_pub(self *mut Self, id ImportDeclId, v bool) {
		self.import_decls.chunk_mut(id.raw).is_pub[(id.raw & chunk.LANE_MASK) cast usize] = v;
	}

	/// Returns `import loc` for the given node handle.
	pub fn import_loc(self *Self, id ImportDeclId) front.log.SourceLoc {
		self.import_decls.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `import attrs` for the given node handle.
	pub fn import_attrs(self *Self, id ImportDeclId) SpanU32 {
		let c *ImportDeclChunk = self.import_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.attrs_start[lane], len = c.attrs_len[lane] }
	}

	/// Sets `import attrs` on the target node.
	pub fn set_import_attrs(
		self *mut Self,
		id ImportDeclId,
		sp SpanU32,
		loc front.log.SourceLoc
	) {
		let c *mut ImportDeclChunk = self.import_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.attrs_start[lane] = sp.start;
		c.attrs_len[lane] = sp.len;
		c.attrs_loc[lane] = loc;
	}

	/// Allocates an `EnumDeclId`.
	pub fn alloc_enum_decl(self *mut Self, name []u8, loc front.log.SourceLoc) EnumDeclId {
		let idx = self.enum_decls.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.decl.ENUM;
		}
		let sid = self.intern_str(name);
		let c *mut EnumDeclChunk = self.enum_decls.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.name[lane] = sid;
		c.loc[lane] = loc;
		c.attrs_loc[lane] = front.log.SourceLoc.empty();
		.{ raw = idx }
	}

	/// Returns `enum name` for the given node handle.
	pub fn enum_name(self *Self, id EnumDeclId) []u8 {
		self.str(self.enum_decls.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `enum is pub` for the given node handle.
	pub fn enum_is_pub(self *Self, id EnumDeclId) bool {
		self.enum_decls.chunk(id.raw).is_pub[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `enum is pub` on the target node.
	pub fn set_enum_is_pub(self *mut Self, id EnumDeclId, v bool) {
		self.enum_decls.chunk_mut(id.raw).is_pub[(id.raw & chunk.LANE_MASK) cast usize] = v;
	}

	/// Returns `enum backing` for the given node handle.
	pub fn enum_backing(self *Self, id EnumDeclId) TypeRefId {
		self.enum_decls.chunk(id.raw).backing[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `enum backing` on the target node.
	pub fn set_enum_backing(self *mut Self, id EnumDeclId, t TypeRefId) {
		self.enum_decls.chunk_mut(id.raw).backing[(id.raw & chunk.LANE_MASK) cast usize] = t;
	}

	/// Returns `enum loc` for the given node handle.
	pub fn enum_loc(self *Self, id EnumDeclId) front.log.SourceLoc {
		self.enum_decls.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `enum members` for the given node handle.
	pub fn enum_members(self *Self, id EnumDeclId) SpanU32 {
		let c *EnumDeclChunk = self.enum_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.members_start[lane], len = c.members_len[lane] }
	}

	/// Sets `enum members` on the target node.
	pub fn set_enum_members(self *mut Self, id EnumDeclId, sp SpanU32) {
		let c *mut EnumDeclChunk = self.enum_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.members_start[lane] = sp.start;
		c.members_len[lane] = sp.len;
	}

	/// Returns `enum generic params` for the given node handle.
	pub fn enum_generic_params(self *Self, id EnumDeclId) SpanU32 {
		let c *EnumDeclChunk = self.enum_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.generic_params_start[lane], len = c.generic_params_len[lane] }
	}

	/// Sets `enum generic params` on the target node.
	pub fn set_enum_generic_params(self *mut Self, id EnumDeclId, sp SpanU32) {
		let c *mut EnumDeclChunk = self.enum_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.generic_params_start[lane] = sp.start;
		c.generic_params_len[lane] = sp.len;
	}

	/// Returns `enum attrs` for the given node handle.
	pub fn enum_attrs(self *Self, id EnumDeclId) SpanU32 {
		let c *EnumDeclChunk = self.enum_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.attrs_start[lane], len = c.attrs_len[lane] }
	}

	/// Sets `enum attrs` on the target node.
	pub fn set_enum_attrs(self *mut Self, id EnumDeclId, sp SpanU32, loc front.log.SourceLoc) {
		let c *mut EnumDeclChunk = self.enum_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.attrs_start[lane] = sp.start;
		c.attrs_len[lane] = sp.len;
		c.attrs_loc[lane] = loc;
	}

	/// Allocates a `ConditionalDeclId`.
	pub fn alloc_cond_decl(self *mut Self, loc front.log.SourceLoc) ConditionalDeclId {
		let idx = self.cond_decls.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.decl.CONDITIONAL;
		}
		self.cond_decls.chunk_mut(idx).loc[(idx & chunk.LANE_MASK) cast usize] = loc;
		.{ raw = idx }
	}

	/// Records that a conditional declaration represents a compile-time module block.
	pub fn mark_cond_block(self *mut Self, id ConditionalDeclId) {
		self.cond_decls.chunk_mut(id.raw).is_block[(id.raw & chunk.LANE_MASK) cast usize] = true;
	}

	/// Returns whether this node represents a compile-time module block.
	pub fn cond_is_block(self *Self, id ConditionalDeclId) bool {
		self.cond_decls.chunk(id.raw).is_block[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `cond arms` for the given node handle.
	pub fn cond_arms(self *Self, id ConditionalDeclId) SpanU32 {
		let c *ConditionalDeclChunk = self.cond_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.arms_start[lane], len = c.arms_len[lane] }
	}

	/// Sets `cond arms` on the target node.
	pub fn set_cond_arms(self *mut Self, id ConditionalDeclId, sp SpanU32) {
		let c *mut ConditionalDeclChunk = self.cond_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.arms_start[lane] = sp.start;
		c.arms_len[lane] = sp.len;
	}

	/// Returns `cond loc` for the given node handle.
	pub fn cond_loc(self *Self, id ConditionalDeclId) front.log.SourceLoc {
		self.cond_decls.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Allocates a `TraitDeclId`.
	pub fn alloc_trait_decl(self *mut Self, name []u8, loc front.log.SourceLoc) TraitDeclId {
		let idx = self.trait_decls.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.decl.TRAIT;
		}
		let sid = self.intern_str(name);
		let c *mut TraitDeclChunk = self.trait_decls.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.name[lane] = sid;
		c.loc[lane] = loc;
		c.attrs_loc[lane] = front.log.SourceLoc.empty();
		.{ raw = idx }
	}

	/// Returns `trait name` for the given node handle.
	pub fn trait_name(self *Self, id TraitDeclId) []u8 {
		self.str(self.trait_decls.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `trait is pub` for the given node handle.
	pub fn trait_is_pub(self *Self, id TraitDeclId) bool {
		self.trait_decls.chunk(id.raw).is_pub[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `trait is pub` on the target node.
	pub fn set_trait_is_pub(self *mut Self, id TraitDeclId, v bool) {
		self.trait_decls.chunk_mut(id.raw).is_pub[(id.raw & chunk.LANE_MASK) cast usize] = v;
	}

	/// Returns `trait loc` for the given node handle.
	pub fn trait_loc(self *Self, id TraitDeclId) front.log.SourceLoc {
		self.trait_decls.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `trait generic params` for the given node handle.
	pub fn trait_generic_params(self *Self, id TraitDeclId) SpanU32 {
		let c *TraitDeclChunk = self.trait_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.generic_params_start[lane], len = c.generic_params_len[lane] }
	}

	/// Sets `trait generic params` on the target node.
	pub fn set_trait_generic_params(self *mut Self, id TraitDeclId, sp SpanU32) {
		let c *mut TraitDeclChunk = self.trait_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.generic_params_start[lane] = sp.start;
		c.generic_params_len[lane] = sp.len;
	}

	/// Returns `trait methods` for the given node handle.
	pub fn trait_methods(self *Self, id TraitDeclId) SpanU32 {
		let c *TraitDeclChunk = self.trait_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.methods_start[lane], len = c.methods_len[lane] }
	}

	/// Sets `trait methods` on the target node.
	pub fn set_trait_methods(self *mut Self, id TraitDeclId, sp SpanU32) {
		let c *mut TraitDeclChunk = self.trait_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.methods_start[lane] = sp.start;
		c.methods_len[lane] = sp.len;
	}

	/// Returns `trait attrs` for the given node handle.
	pub fn trait_attrs(self *Self, id TraitDeclId) SpanU32 {
		let c *TraitDeclChunk = self.trait_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.attrs_start[lane], len = c.attrs_len[lane] }
	}

	/// Sets `trait attrs` on the target node.
	pub fn set_trait_attrs(
		self *mut Self,
		id TraitDeclId,
		sp SpanU32,
		loc front.log.SourceLoc
	) {
		let c *mut TraitDeclChunk = self.trait_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.attrs_start[lane] = sp.start;
		c.attrs_len[lane] = sp.len;
		c.attrs_loc[lane] = loc;
	}

	/// Allocates an `ImplDeclId`.
	pub fn alloc_impl_decl(self *mut Self, loc front.log.SourceLoc) ImplDeclId {
		let idx = self.impl_decls.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.decl.IMPL;
		}
		let c *mut ImplDeclChunk = self.impl_decls.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.loc[lane] = loc;
		c.attrs_loc[lane] = front.log.SourceLoc.empty();
		.{ raw = idx }
	}

	/// Returns `impl is inherent` for the given node handle.
	pub fn impl_is_inherent(self *Self, id ImplDeclId) bool {
		self.impl_decls.chunk(id.raw).is_inherent[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `impl is inherent` on the target node.
	pub fn set_impl_is_inherent(self *mut Self, id ImplDeclId, v bool) {
		self.impl_decls.chunk_mut(id.raw).is_inherent[(id.raw & chunk.LANE_MASK) cast usize] = v;
	}

	/// Returns `impl trait name` for the given node handle.
	pub fn impl_trait_name(self *Self, id ImplDeclId) []u8 {
		self.str(self.impl_decls.chunk(id.raw).trait_name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Sets `impl trait name` on the target node.
	pub fn set_impl_trait_name(self *mut Self, id ImplDeclId, name []u8) {
		let sid = self.intern_str(name);
		self.impl_decls.chunk_mut(id.raw).trait_name[(id.raw & chunk.LANE_MASK) cast usize] = sid;
	}

	/// Returns `impl trait path` for the given node handle.
	pub fn impl_trait_path(self *Self, id ImplDeclId) SpanU32 {
		let c *ImplDeclChunk = self.impl_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.trait_path_start[lane], len = c.trait_path_len[lane] }
	}

	/// Sets `impl trait path` on the target node.
	pub fn set_impl_trait_path(self *mut Self, id ImplDeclId, sp SpanU32) {
		let c *mut ImplDeclChunk = self.impl_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.trait_path_start[lane] = sp.start;
		c.trait_path_len[lane] = sp.len;
	}

	/// Returns `impl trait type` for the given node handle.
	pub fn impl_trait_type(self *Self, id ImplDeclId) TypeRefId {
		self.impl_decls.chunk(id.raw).trait_type[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `impl trait type` on the target node.
	pub fn set_impl_trait_type(self *mut Self, id ImplDeclId, t TypeRefId) {
		self.impl_decls.chunk_mut(id.raw).trait_type[(id.raw & chunk.LANE_MASK) cast usize] = t;
	}

	/// Returns `impl target type` for the given node handle.
	pub fn impl_target_type(self *Self, id ImplDeclId) TypeRefId {
		self.impl_decls.chunk(id.raw).target_type[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `impl target type` on the target node.
	pub fn set_impl_target_type(self *mut Self, id ImplDeclId, t TypeRefId) {
		self.impl_decls.chunk_mut(id.raw).target_type[(id.raw & chunk.LANE_MASK) cast usize] = t;
	}

	/// Returns `impl loc` for the given node handle.
	pub fn impl_loc(self *Self, id ImplDeclId) front.log.SourceLoc {
		self.impl_decls.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `impl generic params` for the given node handle.
	pub fn impl_generic_params(self *Self, id ImplDeclId) SpanU32 {
		let c *ImplDeclChunk = self.impl_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.generic_params_start[lane], len = c.generic_params_len[lane] }
	}

	/// Sets `impl generic params` on the target node.
	pub fn set_impl_generic_params(self *mut Self, id ImplDeclId, sp SpanU32) {
		let c *mut ImplDeclChunk = self.impl_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.generic_params_start[lane] = sp.start;
		c.generic_params_len[lane] = sp.len;
	}

	/// Returns `impl methods` for the given node handle.
	pub fn impl_methods(self *Self, id ImplDeclId) SpanU32 {
		let c *ImplDeclChunk = self.impl_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.methods_start[lane], len = c.methods_len[lane] }
	}

	/// Sets `impl methods` on the target node.
	pub fn set_impl_methods(self *mut Self, id ImplDeclId, sp SpanU32) {
		let c *mut ImplDeclChunk = self.impl_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.methods_start[lane] = sp.start;
		c.methods_len[lane] = sp.len;
	}

	/// Returns `impl consts` for the given node handle.
	pub fn impl_consts(self *Self, id ImplDeclId) SpanU32 {
		let c *ImplDeclChunk = self.impl_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.consts_start[lane], len = c.consts_len[lane] }
	}

	/// Sets `impl consts` on the target node.
	pub fn set_impl_consts(self *mut Self, id ImplDeclId, sp SpanU32) {
		let c *mut ImplDeclChunk = self.impl_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.consts_start[lane] = sp.start;
		c.consts_len[lane] = sp.len;
	}

	/// Returns `impl attrs` for the given node handle.
	pub fn impl_attrs(self *Self, id ImplDeclId) SpanU32 {
		let c *ImplDeclChunk = self.impl_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.attrs_start[lane], len = c.attrs_len[lane] }
	}

	/// Sets `impl attrs` on the target node.
	pub fn set_impl_attrs(self *mut Self, id ImplDeclId, sp SpanU32, loc front.log.SourceLoc) {
		let c *mut ImplDeclChunk = self.impl_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.attrs_start[lane] = sp.start;
		c.attrs_len[lane] = sp.len;
		c.attrs_loc[lane] = loc;
	}
}
