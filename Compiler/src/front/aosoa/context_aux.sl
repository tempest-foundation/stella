mod front.aosoa;
import "front/log.sl";

/// Operations on `TuplePatternId` nodes stored in `AoSoAContext`.
pub mod tuple_pattern {
	/// Allocates a `TuplePatternId`.
	pub fn alloc(
		ctx *mut AoSoAContext,
		kind TuplePatternKind,
		name []u8,
		is_mut bool,
		loc front.log.SourceLoc
	) TuplePatternId {
		let idx = ctx.tuple_patterns.alloc_slot(&ctx.arena);
		if idx == 0 {
			return null_id.pattern.TUPLE;
		}
		let sid = ctx.intern_str(name);
		let c *mut TuplePatternChunk = ctx.tuple_patterns.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.kind[lane] = kind;
		c.name[lane] = sid;
		c.is_mut[lane] = is_mut;
		c.loc[lane] = loc;
		c.children_start[lane] = 0;
		c.children_len[lane] = 0;
		c.sema_sym[lane] = null;
		.{ raw = idx }
	}

	/// Returns the pattern kind of `id`.
	pub fn kind(ctx *AoSoAContext, id TuplePatternId) TuplePatternKind {
		ctx.tuple_patterns.chunk(id.raw).kind[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns the binding name of `id`.
	pub fn name(ctx *AoSoAContext, id TuplePatternId) []u8 {
		ctx.str(ctx.tuple_patterns.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns whether binding `id` is mutable.
	pub fn is_mut(ctx *AoSoAContext, id TuplePatternId) bool {
		ctx.tuple_patterns.chunk(id.raw).is_mut[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns the source location of `id`.
	pub fn loc(ctx *AoSoAContext, id TuplePatternId) front.log.SourceLoc {
		ctx.tuple_patterns.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns the child pattern span of `id`.
	pub fn children(ctx *AoSoAContext, id TuplePatternId) SpanU32 {
		let c *TuplePatternChunk = ctx.tuple_patterns.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.children_start[lane], len = c.children_len[lane] }
	}

	/// Sets the child pattern span of `id`.
	pub fn set_children(ctx *mut AoSoAContext, id TuplePatternId, sp SpanU32) {
		let c *mut TuplePatternChunk = ctx.tuple_patterns.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.children_start[lane] = sp.start;
		c.children_len[lane] = sp.len;
	}

	/// Symbol pointer accessors for `TuplePatternId`.
	pub mod sym {
		/// Returns the resolved symbol pointer of `id`.
		pub fn get(ctx *AoSoAContext, id TuplePatternId) ?*opaque {
			ctx.tuple_patterns.chunk(id.raw).sema_sym[(id.raw & chunk.LANE_MASK) cast usize]
		}

		/// Sets the resolved symbol pointer of `id`.
		pub fn set(ctx *mut AoSoAContext, id TuplePatternId, val ?*opaque) {
			let lane = (id.raw & chunk.LANE_MASK) cast usize;
			ctx.tuple_patterns.chunk_mut(id.raw).sema_sym[lane] = val;
		}
	}
}

impl AoSoAContext {
	/// Allocates a `ParamId`.
	pub fn alloc_param(self *mut Self, name []u8, ty TypeRefId, loc front.log.SourceLoc) ParamId {
		let idx = self.params.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.PARAM;
		}
		let sid = self.intern_str(name);
		let c *mut ParamChunk = self.params.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.name[lane] = sid;
		c.ty[lane] = ty;
		c.loc[lane] = loc;
		c.attrs_loc[lane] = front.log.SourceLoc.empty();
		c.default_expr[lane] = null_id.EXPR;
		.{ raw = idx }
	}

	/// Returns `param name` for the given node handle.
	pub fn param_name(self *Self, id ParamId) []u8 {
		self.str(self.params.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `param ty` for the given node handle.
	pub fn param_ty(self *Self, id ParamId) TypeRefId {
		self.params.chunk(id.raw).ty[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `param loc` for the given node handle.
	pub fn param_loc(self *Self, id ParamId) front.log.SourceLoc {
		self.params.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `param flag` for the given node handle.
	pub fn param_flag(self *Self, id ParamId, mask u8) bool {
		(self.params.chunk(id.raw).flags[(id.raw & chunk.LANE_MASK) cast usize] & mask) != 0
	}

	/// Sets `param flag` on the target node.
	pub fn set_param_flag(self *mut Self, id ParamId, mask u8, val bool) {
		let c *mut ParamChunk = self.params.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if val {
			c.flags[lane] = c.flags[lane] | mask;
		} else {
			c.flags[lane] = c.flags[lane] & ~mask;
		}
	}

	/// Returns `param attrs` for the given node handle.
	pub fn param_attrs(self *Self, id ParamId) SpanU32 {
		let c *ParamChunk = self.params.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.attrs_start[lane], len = c.attrs_len[lane] }
	}

	/// Sets `param attrs` on the target node.
	pub fn set_param_attrs(self *mut Self, id ParamId, sp SpanU32, loc front.log.SourceLoc) {
		let c *mut ParamChunk = self.params.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.attrs_start[lane] = sp.start;
		c.attrs_len[lane] = sp.len;
		c.attrs_loc[lane] = loc;
	}

	/// Returns the default value expression for the given parameter (`null_id.EXPR` if none).
	pub fn param_default(self *Self, id ParamId) ExprId {
		self.params.chunk(id.raw).default_expr[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets the default value expression on the target parameter.
	pub fn set_param_default(self *mut Self, id ParamId, e ExprId) {
		self.params.chunk_mut(id.raw).default_expr[(id.raw & chunk.LANE_MASK) cast usize] = e;
	}

	/// Allocates a `VarDeclId`.
	pub fn alloc_var_decl(self *mut Self, name []u8, loc front.log.SourceLoc) VarDeclId {
		let idx = self.var_decls.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.decl.VAR;
		}
		let sid = self.intern_str(name);
		let c *mut VarDeclInfoChunk = self.var_decls.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.name[lane] = sid;
		c.loc[lane] = loc;
		c.attrs_loc[lane] = front.log.SourceLoc.empty();
		.{ raw = idx }
	}

	/// Returns `var name` for the given node handle.
	pub fn var_name(self *Self, id VarDeclId) []u8 {
		self.str(self.var_decls.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `var ty` for the given node handle.
	pub fn var_ty(self *Self, id VarDeclId) TypeRefId {
		self.var_decls.chunk(id.raw).ty[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `var ty` on the target node.
	pub fn set_var_ty(self *mut Self, id VarDeclId, t TypeRefId) {
		self.var_decls.chunk_mut(id.raw).ty[(id.raw & chunk.LANE_MASK) cast usize] = t;
	}

	/// Returns `var init` for the given node handle.
	pub fn var_init(self *Self, id VarDeclId) ExprId {
		self.var_decls.chunk(id.raw).init[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `var init` on the target node.
	pub fn set_var_init(self *mut Self, id VarDeclId, e ExprId) {
		self.var_decls.chunk_mut(id.raw).init[(id.raw & chunk.LANE_MASK) cast usize] = e;
	}

	/// Returns `var loc` for the given node handle.
	pub fn var_loc(self *Self, id VarDeclId) front.log.SourceLoc {
		self.var_decls.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `var flag` for the given node handle.
	pub fn var_flag(self *Self, id VarDeclId, mask u8) bool {
		(self.var_decls.chunk(id.raw).flags[(id.raw & chunk.LANE_MASK) cast usize] & mask) != 0
	}

	/// Sets `var flag` on the target node.
	pub fn set_var_flag(self *mut Self, id VarDeclId, mask u8, val bool) {
		let c *mut VarDeclInfoChunk = self.var_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if val {
			c.flags[lane] = c.flags[lane] | mask;
		} else {
			c.flags[lane] = c.flags[lane] & ~mask;
		}
	}

	/// Returns `var attrs` for the given node handle.
	pub fn var_attrs(self *Self, id VarDeclId) SpanU32 {
		let c *VarDeclInfoChunk = self.var_decls.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.attrs_start[lane], len = c.attrs_len[lane] }
	}

	/// Sets `var attrs` on the target node.
	pub fn set_var_attrs(self *mut Self, id VarDeclId, sp SpanU32, loc front.log.SourceLoc) {
		let c *mut VarDeclInfoChunk = self.var_decls.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.attrs_start[lane] = sp.start;
		c.attrs_len[lane] = sp.len;
		c.attrs_loc[lane] = loc;
	}

	/// Returns `var inferred ty` for the given node handle.
	pub fn var_inferred_ty(self *Self, id VarDeclId) ?*opaque {
		self.var_decls.chunk(id.raw).inferred_ty[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `var inferred ty` on the target node.
	pub fn set_var_inferred_ty(self *mut Self, id VarDeclId, ty *opaque) {
		self.var_decls.chunk_mut(id.raw).inferred_ty[(id.raw & chunk.LANE_MASK) cast usize] = ty;
	}

	/// Returns `var pattern` for the given node handle.
	pub fn var_pattern(self *Self, id VarDeclId) TuplePatternId {
		self.var_decls.chunk(id.raw).pattern[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `var pattern` on the target node.
	pub fn set_var_pattern(self *mut Self, id VarDeclId, pat TuplePatternId) {
		self.var_decls.chunk_mut(id.raw).pattern[(id.raw & chunk.LANE_MASK) cast usize] = pat;
	}

	/// Allocates a `MatchArmId`.
	pub fn alloc_match_arm(
		self *mut Self,
		patterns SpanU32,
		body StmtId,
		loc front.log.SourceLoc
	) MatchArmId {
		let idx = self.match_arms.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.arm.MATCH;
		}
		let c *mut MatchArmChunk = self.match_arms.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.patterns_start[lane] = patterns.start;
		c.patterns_len[lane] = patterns.len;
		c.body[lane] = body;
		c.loc[lane] = loc;
		.{ raw = idx }
	}

	/// Returns `match arm patterns` for the given node handle.
	pub fn match_arm_patterns(self *Self, id MatchArmId) SpanU32 {
		let c *MatchArmChunk = self.match_arms.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.patterns_start[lane], len = c.patterns_len[lane] }
	}

	/// Returns `match arm body` for the given node handle.
	pub fn match_arm_body(self *Self, id MatchArmId) StmtId {
		self.match_arms.chunk(id.raw).body[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `match arm loc` for the given node handle.
	pub fn match_arm_loc(self *Self, id MatchArmId) front.log.SourceLoc {
		self.match_arms.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Allocates a `MatchPatternId`.
	pub fn alloc_match_pattern(
		self *mut Self,
		kind MatchPatternKind,
		loc front.log.SourceLoc
	) MatchPatternId {
		let idx = self.match_patterns.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.pattern.MATCH;
		}
		let c *mut MatchPatternChunk = self.match_patterns.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.kind[lane] = kind;
		c.loc[lane] = loc;
		.{ raw = idx }
	}

	/// Returns `match pat kind` for the given node handle.
	pub fn match_pat_kind(self *Self, id MatchPatternId) MatchPatternKind {
		self.match_patterns.chunk(id.raw).kind[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `match pat is struct` for the given node handle.
	pub fn match_pat_is_struct(self *Self, id MatchPatternId) bool {
		self.match_patterns.chunk(id.raw).is_struct_pattern[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `match pat is struct` on the target node.
	pub fn set_match_pat_is_struct(self *mut Self, id MatchPatternId, v bool) {
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		self.match_patterns.chunk_mut(id.raw).is_struct_pattern[lane] = v;
	}

	/// Returns `match pat expr` for the given node handle.
	pub fn match_pat_expr(self *Self, id MatchPatternId) ExprId {
		self.match_patterns.chunk(id.raw).expr[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `match pat expr` on the target node.
	pub fn set_match_pat_expr(self *mut Self, id MatchPatternId, e ExprId) {
		self.match_patterns.chunk_mut(id.raw).expr[(id.raw & chunk.LANE_MASK) cast usize] = e;
	}

	/// Returns `match pat bindings` for the given node handle.
	pub fn match_pat_bindings(self *Self, id MatchPatternId) SpanU32 {
		let c *MatchPatternChunk = self.match_patterns.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.bindings_start[lane], len = c.bindings_len[lane] }
	}

	/// Sets `match pat bindings` on the target node.
	pub fn set_match_pat_bindings(self *mut Self, id MatchPatternId, sp SpanU32) {
		let c *mut MatchPatternChunk = self.match_patterns.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.bindings_start[lane] = sp.start;
		c.bindings_len[lane] = sp.len;
	}

	/// Returns `match pat loc` for the given node handle.
	pub fn match_pat_loc(self *Self, id MatchPatternId) front.log.SourceLoc {
		self.match_patterns.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Allocates a `MatchBindingId`.
	pub fn alloc_match_binding(
		self *mut Self,
		name []u8,
		field_name []u8,
		is_mut bool,
		loc front.log.SourceLoc
	) MatchBindingId {
		let idx = self.match_bindings.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.MATCH_BINDING;
		}
		let n_sid = self.intern_str(name);
		let f_sid = self.intern_str(field_name);
		let c *mut MatchBindingChunk = self.match_bindings.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.name[lane] = n_sid;
		c.field_name[lane] = f_sid;
		c.is_mut[lane] = is_mut;
		c.loc[lane] = loc;
		.{ raw = idx }
	}

	/// Returns `match bind name` for the given node handle.
	pub fn match_bind_name(self *Self, id MatchBindingId) []u8 {
		self.str(self.match_bindings.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `match bind field` for the given node handle.
	pub fn match_bind_field(self *Self, id MatchBindingId) []u8 {
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		self.str(self.match_bindings.chunk(id.raw).field_name[lane])
	}

	/// Returns `match bind is mut` for the given node handle.
	pub fn match_bind_is_mut(self *Self, id MatchBindingId) bool {
		self.match_bindings.chunk(id.raw).is_mut[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `match bind loc` for the given node handle.
	pub fn match_bind_loc(self *Self, id MatchBindingId) front.log.SourceLoc {
		self.match_bindings.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Allocates an `EnumMemberId`.
	pub fn alloc_enum_member(self *mut Self, name []u8, loc front.log.SourceLoc) EnumMemberId {
		let idx = self.enum_members.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.member.ENUM;
		}
		let sid = self.intern_str(name);
		let c *mut EnumMemberChunk = self.enum_members.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.name[lane] = sid;
		c.loc[lane] = loc;
		.{ raw = idx }
	}

	/// Returns `enum member name` for the given node handle.
	pub fn enum_member_name(self *Self, id EnumMemberId) []u8 {
		self.str(self.enum_members.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `enum member payload kind` for the given node handle.
	pub fn enum_member_payload_kind(self *Self, id EnumMemberId) EnumPayloadKind {
		self.enum_members.chunk(id.raw).payload_kind[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `enum member payload kind` on the target node.
	pub fn set_enum_member_payload_kind(self *mut Self, id EnumMemberId, k EnumPayloadKind) {
		self.enum_members.chunk_mut(id.raw).payload_kind[(id.raw & chunk.LANE_MASK) cast usize] = k;
	}

	/// Returns `enum member fields` for the given node handle.
	pub fn enum_member_fields(self *Self, id EnumMemberId) SpanU32 {
		let c *EnumMemberChunk = self.enum_members.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.payload_fields_start[lane], len = c.payload_fields_len[lane] }
	}

	/// Sets `enum member fields` on the target node.
	pub fn set_enum_member_fields(self *mut Self, id EnumMemberId, sp SpanU32) {
		let c *mut EnumMemberChunk = self.enum_members.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.payload_fields_start[lane] = sp.start;
		c.payload_fields_len[lane] = sp.len;
	}

	/// Returns `enum member value` for the given node handle.
	pub fn enum_member_value(self *Self, id EnumMemberId) ExprId {
		self.enum_members.chunk(id.raw).value[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `enum member value` on the target node.
	pub fn set_enum_member_value(self *mut Self, id EnumMemberId, e ExprId) {
		self.enum_members.chunk_mut(id.raw).value[(id.raw & chunk.LANE_MASK) cast usize] = e;
	}

	/// Returns `enum member loc` for the given node handle.
	pub fn enum_member_loc(self *Self, id EnumMemberId) front.log.SourceLoc {
		self.enum_members.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Allocates an `EnumVariantFieldId`.
	pub fn alloc_enum_field(
		self *mut Self,
		name []u8,
		ty TypeRefId,
		loc front.log.SourceLoc
	) EnumVariantFieldId {
		let idx = self.enum_fields.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.ENUM_VARIANT_FIELD;
		}
		let sid = self.intern_str(name);
		let c *mut EnumVariantFieldChunk = self.enum_fields.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.name[lane] = sid;
		c.ty[lane] = ty;
		c.loc[lane] = loc;
		.{ raw = idx }
	}

	/// Returns `enum field name` for the given node handle.
	pub fn enum_field_name(self *Self, id EnumVariantFieldId) []u8 {
		self.str(self.enum_fields.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `enum field ty` for the given node handle.
	pub fn enum_field_ty(self *Self, id EnumVariantFieldId) TypeRefId {
		self.enum_fields.chunk(id.raw).ty[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `enum field loc` for the given node handle.
	pub fn enum_field_loc(self *Self, id EnumVariantFieldId) front.log.SourceLoc {
		self.enum_fields.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Allocates an `AttrId`.
	pub fn alloc_attr(
		self *mut Self,
		name []u8,
		negated bool,
		args SpanU32,
		arg_is_str SpanU32,
		loc front.log.SourceLoc
	) AttrId {
		let idx = self.attrs.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.ATTR;
		}
		let sid = self.intern_str(name);
		let c *mut AttributeChunk = self.attrs.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.name[lane] = sid;
		c.negated[lane] = negated;
		c.args_start[lane] = args.start;
		c.arg_is_string_start[lane] = arg_is_str.start;
		c.args_len[lane] = args.len;
		c.loc[lane] = loc;
		.{ raw = idx }
	}

	/// Returns `attr name` for the given node handle.
	pub fn attr_name(self *Self, id AttrId) []u8 {
		self.str(self.attrs.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `attr negated` for the given node handle.
	pub fn attr_negated(self *Self, id AttrId) bool {
		self.attrs.chunk(id.raw).negated[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns the number of attr arg entries.
	pub fn attr_arg_count(self *Self, id AttrId) u32 {
		self.attrs.chunk(id.raw).args_len[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `attr arg` for the given node handle.
	pub fn attr_arg(self *Self, id AttrId, i usize) []u8 {
		let start u32 = self.attrs.chunk(id.raw).args_start[(id.raw & chunk.LANE_MASK) cast usize];
		self.str(.{ raw = self.u32_pool.get(start + (i cast u32)) })
	}

	/// Returns `attr arg is str` for the given node handle.
	pub fn attr_arg_is_str(self *Self, id AttrId, i usize) bool {
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		let start = self.attrs.chunk(id.raw).arg_is_string_start[lane];
		self.u32_pool.get(start + (i cast u32)) != 0
	}

	/// Returns `attr loc` for the given node handle.
	pub fn attr_loc(self *Self, id AttrId) front.log.SourceLoc {
		self.attrs.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Allocates a `GenericArgId`.
	pub fn alloc_generic_arg(
		self *mut Self,
		kind GenericArgKind,
		ty TypeRefId,
		value ExprId,
		loc front.log.SourceLoc
	) GenericArgId {
		let idx = self.generic_args.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.generic.ARG;
		}
		let c *mut GenericArgChunk = self.generic_args.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.kind[lane] = kind;
		c.ty[lane] = ty;
		c.value[lane] = value;
		c.loc[lane] = loc;
		.{ raw = idx }
	}

	/// Returns `garg kind` for the given node handle.
	pub fn garg_kind(self *Self, id GenericArgId) GenericArgKind {
		self.generic_args.chunk(id.raw).kind[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `garg ty` for the given node handle.
	pub fn garg_ty(self *Self, id GenericArgId) TypeRefId {
		self.generic_args.chunk(id.raw).ty[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `garg value` for the given node handle.
	pub fn garg_value(self *Self, id GenericArgId) ExprId {
		self.generic_args.chunk(id.raw).value[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `garg loc` for the given node handle.
	pub fn garg_loc(self *Self, id GenericArgId) front.log.SourceLoc {
		self.generic_args.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Allocates a `GenericParamId`.
	pub fn alloc_generic_param(
		self *mut Self,
		kind GenericParamKind,
		name []u8,
		loc front.log.SourceLoc
	) GenericParamId {
		let idx = self.generic_params.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.generic.PARAM;
		}
		let sid = self.intern_str(name);
		let c *mut GenericParamChunk = self.generic_params.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.kind[lane] = kind;
		c.name[lane] = sid;
		c.loc[lane] = loc;
		.{ raw = idx }
	}

	/// Returns `gparam kind` for the given node handle.
	pub fn gparam_kind(self *Self, id GenericParamId) GenericParamKind {
		self.generic_params.chunk(id.raw).kind[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `gparam name` for the given node handle.
	pub fn gparam_name(self *Self, id GenericParamId) []u8 {
		self.str(self.generic_params.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `gparam const type` for the given node handle.
	pub fn gparam_const_type(self *Self, id GenericParamId) TypeRefId {
		self.generic_params.chunk(id.raw).const_type[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `gparam const type` on the target node.
	pub fn set_gparam_const_type(self *mut Self, id GenericParamId, t TypeRefId) {
		self.generic_params.chunk_mut(id.raw).const_type[(id.raw & chunk.LANE_MASK) cast usize] = t;
	}

	/// Returns `gparam type set` for the given node handle.
	pub fn gparam_type_set(self *Self, id GenericParamId) SpanU32 {
		let c *GenericParamChunk = self.generic_params.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.type_set_start[lane], len = c.type_set_len[lane] }
	}

	/// Sets `gparam type set` on the target node.
	pub fn set_gparam_type_set(self *mut Self, id GenericParamId, sp SpanU32) {
		let c *mut GenericParamChunk = self.generic_params.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.type_set_start[lane] = sp.start;
		c.type_set_len[lane] = sp.len;
	}

	/// Returns `gparam trait bounds` for the given node handle.
	pub fn gparam_trait_bounds(self *Self, id GenericParamId) SpanU32 {
		let c *GenericParamChunk = self.generic_params.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.trait_bounds_start[lane], len = c.trait_bounds_len[lane] }
	}

	/// Sets `gparam trait bounds` on the target node.
	pub fn set_gparam_trait_bounds(self *mut Self, id GenericParamId, sp SpanU32) {
		let c *mut GenericParamChunk = self.generic_params.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.trait_bounds_start[lane] = sp.start;
		c.trait_bounds_len[lane] = sp.len;
	}

	/// Returns `gparam loc` for the given node handle.
	pub fn gparam_loc(self *Self, id GenericParamId) front.log.SourceLoc {
		self.generic_params.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Allocates a `TypeSetMemberId`.
	pub fn alloc_type_set_member(
		self *mut Self,
		kind TypeSetMemberKind,
		name []u8,
		loc front.log.SourceLoc
	) TypeSetMemberId {
		let idx = self.type_set_members.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.member.TYPE_SET;
		}
		let sid = self.intern_str(name);
		let c *mut TypeSetMemberChunk = self.type_set_members.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.kind[lane] = kind;
		c.name[lane] = sid;
		c.loc[lane] = loc;
		.{ raw = idx }
	}

	/// Returns `tsm kind` for the given node handle.
	pub fn tsm_kind(self *Self, id TypeSetMemberId) TypeSetMemberKind {
		self.type_set_members.chunk(id.raw).kind[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `tsm name` for the given node handle.
	pub fn tsm_name(self *Self, id TypeSetMemberId) []u8 {
		self.str(self.type_set_members.chunk(id.raw).name[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `tsm loc` for the given node handle.
	pub fn tsm_loc(self *Self, id TypeSetMemberId) front.log.SourceLoc {
		self.type_set_members.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Allocates an `AsmOperandId`.
	pub fn alloc_asm_operand(
		self *mut Self,
		constraint []u8,
		operand ExprId,
		is_clobber bool
	) AsmOperandId {
		let idx = self.asm_operands.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.ASM_OPERAND;
		}
		let sid = self.intern_str(constraint);
		let c *mut AsmOperandChunk = self.asm_operands.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.constraint[lane] = sid;
		c.operand[lane] = operand;
		c.is_clobber[lane] = is_clobber;
		.{ raw = idx }
	}

	/// Returns `asm op constraint` for the given node handle.
	pub fn asm_op_constraint(self *Self, id AsmOperandId) []u8 {
		self.str(self.asm_operands.chunk(id.raw).constraint[(id.raw & chunk.LANE_MASK) cast usize])
	}

	/// Returns `asm op expr` for the given node handle.
	pub fn asm_op_expr(self *Self, id AsmOperandId) ExprId {
		self.asm_operands.chunk(id.raw).operand[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `asm op is clobber` for the given node handle.
	pub fn asm_op_is_clobber(self *Self, id AsmOperandId) bool {
		self.asm_operands.chunk(id.raw).is_clobber[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Allocates a `CondArmId`.
	pub fn alloc_cond_arm(
		self *mut Self,
		cond ExprId,
		body SpanU32,
		loc front.log.SourceLoc
	) CondArmId {
		let idx = self.cond_arms.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.arm.COND;
		}
		let c *mut ConditionalArmChunk = self.cond_arms.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.cond[lane] = cond;
		c.body_start[lane] = body.start;
		c.body_len[lane] = body.len;
		c.loc[lane] = loc;
		.{ raw = idx }
	}

	/// Returns `cond arm cond` for the given node handle.
	pub fn cond_arm_cond(self *Self, id CondArmId) ExprId {
		self.cond_arms.chunk(id.raw).cond[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `cond arm body` for the given node handle.
	pub fn cond_arm_body(self *Self, id CondArmId) SpanU32 {
		let c *ConditionalArmChunk = self.cond_arms.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.body_start[lane], len = c.body_len[lane] }
	}

	/// Returns `cond arm loc` for the given node handle.
	pub fn cond_arm_loc(self *Self, id CondArmId) front.log.SourceLoc {
		self.cond_arms.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}
}
