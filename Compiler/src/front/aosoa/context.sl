mod front.aosoa;
import "front/log.sl";
import "front/token.sl";
import "std/mem.sl";

mod slots {
	pub mod extra {
		pub const let EXPR u32 = 6;
		pub const let TYPEREF u32 = 6;
	}
	pub mod stmt {
		pub const let FOR u32 = 6;
		pub const let ASM u32 = 6;
	}
}

/// Explicit AoSoA AST store passed across all compiler phases.
pub struct AoSoAContext {
	/// Context-owned bump arena.
	pub arena NodeArena,
	/// Active source and target flags.
	pub flags ValList<[]u8>,
	/// Contiguous `u32` pool for normalized payloads and `SpanU32` ranges.
	pub u32_pool SlabPool<u32>,
	/// Contiguous `u64` pool for 64-bit literals and array lengths.
	pub u64_pool SlabPool<u64>,
	/// Interned string slice table (`StrId` -> `[]u8`).
	pub str_pool SlabPool<[]u8>,
	/// Core AoSoA tables.
	pub exprs ChunkTable<ExprChunk>,
	pub stmts ChunkTable<StmtChunk>,
	pub typerefs ChunkTable<TypeRefChunk>,
	pub top_decls ChunkTable<TopDeclChunk>,
	/// Sub-declaration AoSoA tables.
	pub mod_decls ChunkTable<ModDeclChunk>,
	pub fn_decls ChunkTable<FnDeclChunk>,
	pub struct_decls ChunkTable<AggregateDeclChunk>,
	pub union_decls ChunkTable<AggregateDeclChunk>,
	pub tb_decls ChunkTable<TypeBindingDeclChunk>,
	pub global_decls ChunkTable<GlobalDeclChunk>,
	pub import_decls ChunkTable<ImportDeclChunk>,
	pub enum_decls ChunkTable<EnumDeclChunk>,
	pub cond_decls ChunkTable<ConditionalDeclChunk>,
	pub trait_decls ChunkTable<TraitDeclChunk>,
	pub impl_decls ChunkTable<ImplDeclChunk>,
	/// Auxiliary AoSoA tables.
	pub params ChunkTable<ParamChunk>,
	pub var_decls ChunkTable<VarDeclInfoChunk>,
	pub tuple_patterns ChunkTable<TuplePatternChunk>,
	pub match_arms ChunkTable<MatchArmChunk>,
	pub match_patterns ChunkTable<MatchPatternChunk>,
	pub match_bindings ChunkTable<MatchBindingChunk>,
	pub enum_members ChunkTable<EnumMemberChunk>,
	pub enum_fields ChunkTable<EnumVariantFieldChunk>,
	pub attrs ChunkTable<AttributeChunk>,
	pub generic_args ChunkTable<GenericArgChunk>,
	pub generic_params ChunkTable<GenericParamChunk>,
	pub type_set_members ChunkTable<TypeSetMemberChunk>,
	pub asm_operands ChunkTable<AsmOperandChunk>,
	pub cond_arms ChunkTable<ConditionalArmChunk>
}

impl AoSoAContext {
	/// Initializes a new `AoSoAContext` with slot 0 reserved as null in every table.
	pub fn init() AoSoAContext {
		let mut ctx AoSoAContext = .{
			arena = NodeArena.init(),
			flags = ValList<[]u8>.empty(),
			u32_pool = SlabPool<u32>.init(),
			u64_pool = SlabPool<u64>.init(),
			str_pool = SlabPool<[]u8>.init(),
			exprs = ChunkTable<ExprChunk>.init(),
			stmts = ChunkTable<StmtChunk>.init(),
			typerefs = ChunkTable<TypeRefChunk>.init(),
			top_decls = ChunkTable<TopDeclChunk>.init(),
			mod_decls = ChunkTable<ModDeclChunk>.init(),
			fn_decls = ChunkTable<FnDeclChunk>.init(),
			struct_decls = ChunkTable<AggregateDeclChunk>.init(),
			union_decls = ChunkTable<AggregateDeclChunk>.init(),
			tb_decls = ChunkTable<TypeBindingDeclChunk>.init(),
			global_decls = ChunkTable<GlobalDeclChunk>.init(),
			import_decls = ChunkTable<ImportDeclChunk>.init(),
			enum_decls = ChunkTable<EnumDeclChunk>.init(),
			cond_decls = ChunkTable<ConditionalDeclChunk>.init(),
			trait_decls = ChunkTable<TraitDeclChunk>.init(),
			impl_decls = ChunkTable<ImplDeclChunk>.init(),
			params = ChunkTable<ParamChunk>.init(),
			var_decls = ChunkTable<VarDeclInfoChunk>.init(),
			tuple_patterns = ChunkTable<TuplePatternChunk>.init(),
			match_arms = ChunkTable<MatchArmChunk>.init(),
			match_patterns = ChunkTable<MatchPatternChunk>.init(),
			match_bindings = ChunkTable<MatchBindingChunk>.init(),
			enum_members = ChunkTable<EnumMemberChunk>.init(),
			enum_fields = ChunkTable<EnumVariantFieldChunk>.init(),
			attrs = ChunkTable<AttributeChunk>.init(),
			generic_args = ChunkTable<GenericArgChunk>.init(),
			generic_params = ChunkTable<GenericParamChunk>.init(),
			type_set_members = ChunkTable<TypeSetMemberChunk>.init(),
			asm_operands = ChunkTable<AsmOperandChunk>.init(),
			cond_arms = ChunkTable<ConditionalArmChunk>.init()
		};
		ctx.u32_pool.reserve_null(&ctx.arena);
		ctx.u64_pool.reserve_null(&ctx.arena);
		ctx.str_pool.reserve_null(&ctx.arena);
		ctx.exprs.reserve_null(&ctx.arena);
		ctx.stmts.reserve_null(&ctx.arena);
		ctx.typerefs.reserve_null(&ctx.arena);
		ctx.top_decls.reserve_null(&ctx.arena);
		ctx.mod_decls.reserve_null(&ctx.arena);
		ctx.fn_decls.reserve_null(&ctx.arena);
		ctx.struct_decls.reserve_null(&ctx.arena);
		ctx.union_decls.reserve_null(&ctx.arena);
		ctx.tb_decls.reserve_null(&ctx.arena);
		ctx.global_decls.reserve_null(&ctx.arena);
		ctx.import_decls.reserve_null(&ctx.arena);
		ctx.enum_decls.reserve_null(&ctx.arena);
		ctx.cond_decls.reserve_null(&ctx.arena);
		ctx.trait_decls.reserve_null(&ctx.arena);
		ctx.impl_decls.reserve_null(&ctx.arena);
		ctx.params.reserve_null(&ctx.arena);
		ctx.var_decls.reserve_null(&ctx.arena);
		ctx.tuple_patterns.reserve_null(&ctx.arena);
		ctx.match_arms.reserve_null(&ctx.arena);
		ctx.match_patterns.reserve_null(&ctx.arena);
		ctx.match_bindings.reserve_null(&ctx.arena);
		ctx.enum_members.reserve_null(&ctx.arena);
		ctx.enum_fields.reserve_null(&ctx.arena);
		ctx.attrs.reserve_null(&ctx.arena);
		ctx.generic_args.reserve_null(&ctx.arena);
		ctx.generic_params.reserve_null(&ctx.arena);
		ctx.type_set_members.reserve_null(&ctx.arena);
		ctx.asm_operands.reserve_null(&ctx.arena);
		ctx.cond_arms.reserve_null(&ctx.arena);
		ctx
	}

	/// Attempts to allocate `size` bytes with `align` alignment from the context arena.
	pub fn alloc_bytes(self *mut Self, size usize, align usize) ?*mut u8 {
		self.arena.alloc(size, align)
	}

	/// Stores a string slice in `str_pool` and returns its `StrId`.
	pub fn intern_str(self *mut Self, s []u8) StrId {
		if s.len == 0 && self.str_pool.len > 0 {
			return null_id.STR;
		}
		.{ raw = self.str_pool.push(&self.arena, s) }
	}

	/// Returns the string slice for `id`.
	pub fn str(self *Self, id StrId) []u8 {
		if id.raw == 0 {
			return "";
		}
		self.str_pool.get(id.raw)
	}

	/// Copies a `u32` slice into `u32_pool` and returns a `SpanU32`.
	pub fn push_u32_span(self *mut Self, items []u32) SpanU32 {
		self.u32_pool.push_slice(&self.arena, items)
	}

	/// Reads element `i` from `span` in `u32_pool`.
	pub fn span_get(self *Self, sp SpanU32, i usize) u32 {
		self.u32_pool.get(sp.start + (i cast u32))
	}

	/// Allocates a new `ExprId` initialized with `kind` and `loc`.
	pub fn alloc_expr(self *mut Self, kind ExprKind, loc front.log.SourceLoc) ExprId {
		let idx = self.exprs.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.EXPR;
		}
		let c *mut ExprChunk = self.exprs.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.kind[lane] = kind;
		c.loc[lane] = loc;
		c.op[lane] = front.token.Op.Add;
		c.op_variant[lane] = front.token.OpVariant.Normal;
		.{ raw = idx }
	}

	/// Returns `expr kind` for the given node handle.
	pub fn expr_kind(self *Self, id ExprId) ExprKind {
		self.exprs.chunk(id.raw).kind[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `expr loc` for the given node handle.
	pub fn expr_loc(self *Self, id ExprId) front.log.SourceLoc {
		self.exprs.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns the full parsed range, or the anchor range for a synthetic expression.
	pub fn expr_span(self *Self, id ExprId) front.log.SourceSpan {
		let mut span = front.log.SourceSpan.from_loc(self.expr_loc(id));
		let coords [4]i32 = self.exprs.chunk(id.raw).range[(id.raw & chunk.LANE_MASK) cast usize];
		if coords[0] > 0 {
			span.start.line = coords[0];
			span.start.column = coords[1];
			span.end.line = coords[2];
			span.end.column = coords[3];
		}
		span
	}

	/// Stores the coordinates of the full parsed expression.
	pub fn set_expr_span(self *mut Self, id ExprId, span front.log.SourceSpan) {
		let coords [4]i32 = [span.start.line, span.start.column, span.end.line, span.end.column];
		self.exprs.chunk_mut(id.raw).range[(id.raw & chunk.LANE_MASK) cast usize] = coords;
	}

	/// Sets `expr loc` on the target node.
	pub fn set_expr_loc(self *mut Self, id ExprId, loc front.log.SourceLoc) {
		self.exprs.chunk_mut(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize] = loc;
	}

	/// Returns `expr flag` for the given node handle.
	pub fn expr_flag(self *Self, id ExprId, mask u32) bool {
		(self.exprs.chunk(id.raw).flags[(id.raw & chunk.LANE_MASK) cast usize] & mask) != 0
	}

	/// Sets `expr flag` on the target node.
	pub fn set_expr_flag(self *mut Self, id ExprId, mask u32, val bool) {
		let c *mut ExprChunk = self.exprs.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if val {
			c.flags[lane] = c.flags[lane] | mask;
		} else {
			c.flags[lane] = c.flags[lane] & ~mask;
		}
	}

	/// Returns `expr op` for the given node handle.
	pub fn expr_op(self *Self, id ExprId) front.token.Op {
		self.exprs.chunk(id.raw).op[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `expr op` on the target node.
	pub fn set_expr_op(self *mut Self, id ExprId, op front.token.Op) {
		self.exprs.chunk_mut(id.raw).op[(id.raw & chunk.LANE_MASK) cast usize] = op;
	}

	/// Returns `expr op variant` for the given node handle.
	pub fn expr_op_variant(self *Self, id ExprId) front.token.OpVariant {
		self.exprs.chunk(id.raw).op_variant[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `expr op variant` on the target node.
	pub fn set_expr_op_variant(self *mut Self, id ExprId, v front.token.OpVariant) {
		self.exprs.chunk_mut(id.raw).op_variant[(id.raw & chunk.LANE_MASK) cast usize] = v;
	}

	/// Returns `expr lhs` for the given node handle.
	pub fn expr_lhs(self *Self, id ExprId) ExprId {
		.{ raw = self.exprs.chunk(id.raw).lhs[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `expr lhs` on the target node.
	pub fn set_expr_lhs(self *mut Self, id ExprId, lhs ExprId) {
		self.exprs.chunk_mut(id.raw).lhs[(id.raw & chunk.LANE_MASK) cast usize] = lhs.raw;
	}

	/// Returns `expr rhs` for the given node handle.
	pub fn expr_rhs(self *Self, id ExprId) ExprId {
		.{ raw = self.exprs.chunk(id.raw).rhs[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `expr rhs` on the target node.
	pub fn set_expr_rhs(self *mut Self, id ExprId, rhs ExprId) {
		self.exprs.chunk_mut(id.raw).rhs[(id.raw & chunk.LANE_MASK) cast usize] = rhs.raw;
	}

	/// Returns `expr sema ty` for the given node handle.
	pub fn expr_sema_ty(self *Self, id ExprId) ?*opaque {
		self.exprs.chunk(id.raw).sema_ty[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `expr sema ty` on the target node.
	pub fn set_expr_sema_ty(self *mut Self, id ExprId, ty *opaque) {
		self.exprs.chunk_mut(id.raw).sema_ty[(id.raw & chunk.LANE_MASK) cast usize] = ty;
	}

	/// Returns `expr sema sym` for the given node handle.
	pub fn expr_sema_sym(self *Self, id ExprId) ?*opaque {
		self.exprs.chunk(id.raw).sema_sym[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `expr sema sym` on the target node.
	pub fn set_expr_sema_sym(self *mut Self, id ExprId, sym *opaque) {
		self.exprs.chunk_mut(id.raw).sema_sym[(id.raw & chunk.LANE_MASK) cast usize] = sym;
	}

	/// Returns the macro body created for a call.
	pub fn macro_body(self *Self, id ExprId) StmtId {
		self.exprs.chunk(id.raw).macro_body[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Records the macro body created for a call.
	pub fn set_macro_body(self *mut Self, id ExprId, body StmtId) {
		self.exprs.chunk_mut(id.raw).macro_body[(id.raw & chunk.LANE_MASK) cast usize] = body;
	}

	/// Returns the checked index within a macro variadic pack.
	pub fn variadic_index(self *Self, id ExprId) usize {
		self.exprs.chunk(id.raw).variadic_index[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Records the checked index within a macro variadic pack.
	pub fn set_variadic_index(self *mut Self, id ExprId, index usize) {
		self.exprs.chunk_mut(id.raw).variadic_index[(id.raw & chunk.LANE_MASK) cast usize] = index;
	}

	/// Returns materialized default arguments attached to a `.Call` expression.
	pub fn expr_default_args(self *Self, id ExprId) SpanU32 {
		let c *ExprChunk = self.exprs.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.default_args_start[lane], len = c.default_args_len[lane] }
	}

	/// Records materialized default arguments on a `.Call` expression.
	pub fn set_expr_default_args(self *mut Self, id ExprId, sp SpanU32) {
		let c *mut ExprChunk = self.exprs.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.default_args_start[lane] = sp.start;
		c.default_args_len[lane] = sp.len;
	}

	/// Returns `expr int val` for the given node handle.
	pub fn expr_int_val(self *Self, id ExprId) u64 {
		let idx u32 = self.exprs.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if idx == 0 { 0 } else { self.u64_pool.get(idx) }
	}

	/// Sets `expr int val` on the target node.
	pub fn set_expr_int_val(self *mut Self, id ExprId, val u64) {
		let c *mut ExprChunk = self.exprs.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if c.extra[lane] == 0 {
			c.extra[lane] = self.u64_pool.push(&self.arena, val);
		} else {
			self.u64_pool.set(c.extra[lane], val);
		}
	}

	/// Returns `expr flt val` for the given node handle.
	pub fn expr_flt_val(self *Self, id ExprId) f64 {
		let idx u32 = self.exprs.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		let bits u64 = if idx == 0 { 0 } else { self.u64_pool.get(idx) };
		bits bitcast f64
	}

	/// Sets `expr flt val` on the target node.
	pub fn set_expr_flt_val(self *mut Self, id ExprId, val f64) {
		let bits = val bitcast u64;
		let c *mut ExprChunk = self.exprs.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if c.extra[lane] == 0 {
			c.extra[lane] = self.u64_pool.push(&self.arena, bits);
		} else {
			self.u64_pool.set(c.extra[lane], bits);
		}
	}

	/// Returns `expr str val` for the given node handle.
	pub fn expr_str_val(self *Self, id ExprId) []u8 {
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		let sid StrId = .{ raw = self.exprs.chunk(id.raw).lhs[lane] };
		self.str(sid)
	}

	/// Sets `expr str val` on the target node.
	pub fn set_expr_str_val(self *mut Self, id ExprId, s []u8) {
		let sid = self.intern_str(s);
		self.exprs.chunk_mut(id.raw).lhs[(id.raw & chunk.LANE_MASK) cast usize] = sid.raw;
	}

	/// Returns `expr char val` for the given node handle.
	pub fn expr_char_val(self *Self, id ExprId) u32 {
		self.exprs.chunk(id.raw).lhs[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Sets `expr char val` on the target node.
	pub fn set_expr_char_val(self *mut Self, id ExprId, ch u32) {
		self.exprs.chunk_mut(id.raw).lhs[(id.raw & chunk.LANE_MASK) cast usize] = ch;
	}

	/// Returns `expr bool val` for the given node handle.
	pub fn expr_bool_val(self *Self, id ExprId) bool {
		self.exprs.chunk(id.raw).lhs[(id.raw & chunk.LANE_MASK) cast usize] != 0
	}

	/// Sets `expr bool val` on the target node.
	pub fn set_expr_bool_val(self *mut Self, id ExprId, b bool) {
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		self.exprs.chunk_mut(id.raw).lhs[lane] = if b { 1 } else { 0 };
	}

	/// Returns `expr unary op` for the given node handle.
	pub fn expr_unary_op(self *Self, id ExprId) []u8 {
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		let sid StrId = .{ raw = self.exprs.chunk(id.raw).lhs[lane] };
		self.str(sid)
	}

	/// Sets `expr unary op` on the target node.
	pub fn set_expr_unary_op(self *mut Self, id ExprId, op []u8) {
		let sid = self.intern_str(op);
		self.exprs.chunk_mut(id.raw).lhs[(id.raw & chunk.LANE_MASK) cast usize] = sid.raw;
	}

	/// Returns `expr member` for the given node handle.
	pub fn expr_member(self *Self, id ExprId) []u8 {
		let k = self.expr_kind(id);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		let c *ExprChunk = self.exprs.chunk(id.raw);
		let raw u32 = if k == ExprKind.Member { c.rhs[lane] } else { c.lhs[lane] };
		self.str(.{ raw = raw })
	}

	/// Sets `expr member` on the target node.
	pub fn set_expr_member(self *mut Self, id ExprId, m []u8) {
		let sid = self.intern_str(m);
		let k = self.expr_kind(id);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		let c *mut ExprChunk = self.exprs.chunk_mut(id.raw);
		if k == ExprKind.Member {
			c.rhs[lane] = sid.raw;
		} else {
			c.lhs[lane] = sid.raw;
		}
	}

	/// Returns `expr block` for the given node handle.
	pub fn expr_block(self *Self, id ExprId) StmtId {
		.{ raw = self.exprs.chunk(id.raw).lhs[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `expr block` on the target node.
	pub fn set_expr_block(self *mut Self, id ExprId, s StmtId) {
		self.exprs.chunk_mut(id.raw).lhs[(id.raw & chunk.LANE_MASK) cast usize] = s.raw;
	}

	/// Returns `expr index low` for the given node handle.
	pub fn expr_index_low(self *Self, id ExprId) ExprId {
		.{ raw = self.exprs.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `expr index low` on the target node.
	pub fn set_expr_index_low(self *mut Self, id ExprId, low ExprId) {
		self.exprs.chunk_mut(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize] = low.raw;
	}

	/// Returns `expr cast type` for the given node handle.
	pub fn expr_cast_type(self *Self, id ExprId) TypeRefId {
		.{ raw = self.exprs.chunk(id.raw).rhs[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `expr cast type` on the target node.
	pub fn set_expr_cast_type(self *mut Self, id ExprId, ty TypeRefId) {
		self.exprs.chunk_mut(id.raw).rhs[(id.raw & chunk.LANE_MASK) cast usize] = ty.raw;
	}

	/// Returns `expr layout type` for the given node handle.
	pub fn expr_layout_type(self *Self, id ExprId) TypeRefId {
		.{ raw = self.exprs.chunk(id.raw).lhs[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `expr layout type` on the target node.
	pub fn set_expr_layout_type(self *mut Self, id ExprId, ty TypeRefId) {
		self.exprs.chunk_mut(id.raw).lhs[(id.raw & chunk.LANE_MASK) cast usize] = ty.raw;
	}

	/// Returns `expr offsetof member` for the given node handle.
	pub fn expr_offsetof_member(self *Self, id ExprId) []u8 {
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		let sid StrId = .{ raw = self.exprs.chunk(id.raw).rhs[lane] };
		self.str(sid)
	}

	/// Sets `expr offsetof member` on the target node.
	pub fn set_expr_offsetof_member(self *mut Self, id ExprId, m []u8) {
		let sid = self.intern_str(m);
		self.exprs.chunk_mut(id.raw).rhs[(id.raw & chunk.LANE_MASK) cast usize] = sid.raw;
	}

	/// Returns `expr va arg ty` for the given node handle.
	pub fn expr_va_arg_ty(self *Self, id ExprId) TypeRefId {
		.{ raw = self.exprs.chunk(id.raw).rhs[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `expr va arg ty` on the target node.
	pub fn set_expr_va_arg_ty(self *mut Self, id ExprId, ty TypeRefId) {
		self.exprs.chunk_mut(id.raw).rhs[(id.raw & chunk.LANE_MASK) cast usize] = ty.raw;
	}

	/// Returns `expr path` for the given node handle.
	pub fn expr_path(self *Self, id ExprId) SpanU32 {
		let c *ExprChunk = self.exprs.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.lhs[lane], len = c.rhs[lane] }
	}

	/// Sets `expr path` on the target node.
	pub fn set_expr_path(self *mut Self, id ExprId, sp SpanU32) {
		let c *mut ExprChunk = self.exprs.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.lhs[lane] = sp.start;
		c.rhs[lane] = sp.len;
	}

	fn ensure_expr_extra(self *mut Self, id ExprId) u32 {
		let c *mut ExprChunk = self.exprs.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if c.extra[lane] == 0 {
			c.extra[lane] = self.u32_pool.alloc_span(&self.arena, slots.extra.EXPR);
		}
		c.extra[lane]
	}

	/// Returns `expr args` for the given node handle.
	pub fn expr_args(self *Self, id ExprId) SpanU32 {
		let ex u32 = self.exprs.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 {
			return EMPTY_SPAN;
		}
		.{ start = self.u32_pool.get(ex), len = self.u32_pool.get(ex + 1) }
	}

	/// Sets `expr args` on the target node.
	pub fn set_expr_args(self *mut Self, id ExprId, sp SpanU32) {
		let ex = self.ensure_expr_extra(id);
		self.u32_pool.set(ex, sp.start);
		self.u32_pool.set(ex + 1, sp.len);
	}

	/// Returns the primary memory ordering for an `@atomic.*` expression.
	pub fn expr_atomic_ord(self *Self, id ExprId) AtomicOrdering {
		(self.exprs.chunk(id.raw).lhs[(id.raw & chunk.LANE_MASK) cast usize] cast u8)
			cast AtomicOrdering
	}

	/// Sets the primary memory ordering on an `@atomic.*` expression.
	pub fn set_expr_atomic_ord(self *mut Self, id ExprId, ord AtomicOrdering) {
		self.exprs.chunk_mut(id.raw).lhs[(id.raw & chunk.LANE_MASK) cast usize] = ord cast u32;
	}

	/// Returns the failure memory ordering for `@atomic.cas` / `@atomic.cas_weak`.
	pub fn expr_atomic_fail_ord(self *Self, id ExprId) AtomicOrdering {
		(self.exprs.chunk(id.raw).rhs[(id.raw & chunk.LANE_MASK) cast usize] cast u8)
			cast AtomicOrdering
	}

	/// Sets the failure memory ordering on `@atomic.cas` / `@atomic.cas_weak`.
	pub fn set_expr_atomic_fail_ord(self *mut Self, id ExprId, ord AtomicOrdering) {
		self.exprs.chunk_mut(id.raw).rhs[(id.raw & chunk.LANE_MASK) cast usize] = ord cast u32;
	}

	/// Returns `expr generic args` for the given node handle.
	pub fn expr_generic_args(self *Self, id ExprId) SpanU32 {
		let ex u32 = self.exprs.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 {
			return EMPTY_SPAN;
		}
		.{ start = self.u32_pool.get(ex + 2), len = self.u32_pool.get(ex + 3) }
	}

	/// Sets `expr generic args` on the target node.
	pub fn set_expr_generic_args(self *mut Self, id ExprId, sp SpanU32) {
		let ex = self.ensure_expr_extra(id);
		self.u32_pool.set(ex + 2, sp.start);
		self.u32_pool.set(ex + 3, sp.len);
	}

	/// Returns `expr field names` for the given node handle.
	pub fn expr_field_names(self *Self, id ExprId) SpanU32 {
		let ex u32 = self.exprs.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 {
			return EMPTY_SPAN;
		}
		.{ start = self.u32_pool.get(ex + 4), len = self.u32_pool.get(ex + 5) }
	}

	/// Sets `expr field names` on the target node.
	pub fn set_expr_field_names(self *mut Self, id ExprId, sp SpanU32) {
		let ex = self.ensure_expr_extra(id);
		self.u32_pool.set(ex + 4, sp.start);
		self.u32_pool.set(ex + 5, sp.len);
	}

	/// Allocates a new `StmtId` initialized with `kind` and `loc`.
	pub fn alloc_stmt(self *mut Self, kind StmtKind, loc front.log.SourceLoc) StmtId {
		let idx = self.stmts.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.STMT;
		}
		let c *mut StmtChunk = self.stmts.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.kind[lane] = kind;
		c.loc[lane] = loc;
		.{ raw = idx }
	}

	/// Returns `stmt kind` for the given node handle.
	pub fn stmt_kind(self *Self, id StmtId) StmtKind {
		self.stmts.chunk(id.raw).kind[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `stmt loc` for the given node handle.
	pub fn stmt_loc(self *Self, id StmtId) front.log.SourceLoc {
		self.stmts.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `stmt flag` for the given node handle.
	pub fn stmt_flag(self *Self, id StmtId, mask u8) bool {
		(self.stmts.chunk(id.raw).flags[(id.raw & chunk.LANE_MASK) cast usize] & mask) != 0
	}

	/// Sets `stmt flag` on the target node.
	pub fn set_stmt_flag(self *mut Self, id StmtId, mask u8, val bool) {
		let c *mut StmtChunk = self.stmts.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if val {
			c.flags[lane] = c.flags[lane] | mask;
		} else {
			c.flags[lane] = c.flags[lane] & ~mask;
		}
	}

	/// Returns whether the checked body replaces this control-flow statement.
	pub fn stmt_expands(self *Self, id StmtId) bool {
		let kind = self.stmt_kind(id);
		if !self.stmt_flag(id, stmt_flag.EXPAND) {
			return false;
		}
		kind == .If || kind == .For || (kind == .Block && self.expansion(id).is_valid())
	}

	/// Returns the expanded statement produced during checking.
	pub fn expansion(self *Self, id StmtId) StmtId {
		self.stmts.chunk(id.raw).expansion[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Records the expanded statement produced during checking.
	pub fn set_expansion(self *mut Self, id StmtId, body StmtId) {
		self.stmts.chunk_mut(id.raw).expansion[(id.raw & chunk.LANE_MASK) cast usize] = body;
	}

	/// Returns `stmt body` for the given node handle.
	pub fn stmt_body(self *Self, id StmtId) SpanU32 {
		let c *StmtChunk = self.stmts.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.a[lane], len = c.b[lane] }
	}

	/// Sets `stmt body` on the target node.
	pub fn set_stmt_body(self *mut Self, id StmtId, sp SpanU32) {
		let c *mut StmtChunk = self.stmts.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.a[lane] = sp.start;
		c.b[lane] = sp.len;
	}

	/// Returns `stmt tail expr` for the given node handle.
	pub fn stmt_tail_expr(self *Self, id StmtId) ExprId {
		.{ raw = self.stmts.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `stmt tail expr` on the target node.
	pub fn set_stmt_tail_expr(self *mut Self, id StmtId, e ExprId) {
		self.stmts.chunk_mut(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize] = e.raw;
	}

	/// Returns `stmt expr` for the given node handle.
	pub fn stmt_expr(self *Self, id StmtId) ExprId {
		.{ raw = self.stmts.chunk(id.raw).a[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `stmt expr` on the target node.
	pub fn set_stmt_expr(self *mut Self, id StmtId, e ExprId) {
		self.stmts.chunk_mut(id.raw).a[(id.raw & chunk.LANE_MASK) cast usize] = e.raw;
	}

	/// Returns `stmt vars` for the given node handle.
	pub fn stmt_vars(self *Self, id StmtId) SpanU32 {
		let c *StmtChunk = self.stmts.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.a[lane], len = c.b[lane] }
	}

	/// Sets `stmt vars` on the target node.
	pub fn set_stmt_vars(self *mut Self, id StmtId, sp SpanU32) {
		let c *mut StmtChunk = self.stmts.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.a[lane] = sp.start;
		c.b[lane] = sp.len;
	}

	/// Returns `stmt cond` for the given node handle.
	pub fn stmt_cond(self *Self, id StmtId) ExprId {
		.{ raw = self.stmts.chunk(id.raw).a[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `stmt cond` on the target node.
	pub fn set_stmt_cond(self *mut Self, id StmtId, e ExprId) {
		self.stmts.chunk_mut(id.raw).a[(id.raw & chunk.LANE_MASK) cast usize] = e.raw;
	}

	/// Returns `stmt then block` for the given node handle.
	pub fn stmt_then_block(self *Self, id StmtId) StmtId {
		.{ raw = self.stmts.chunk(id.raw).b[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `stmt then block` on the target node.
	pub fn set_stmt_then_block(self *mut Self, id StmtId, s StmtId) {
		self.stmts.chunk_mut(id.raw).b[(id.raw & chunk.LANE_MASK) cast usize] = s.raw;
	}

	/// Returns `stmt else block` for the given node handle.
	pub fn stmt_else_block(self *Self, id StmtId) StmtId {
		.{ raw = self.stmts.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `stmt else block` on the target node.
	pub fn set_stmt_else_block(self *mut Self, id StmtId, s StmtId) {
		self.stmts.chunk_mut(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize] = s.raw;
	}

	fn ensure_stmt_for(self *mut Self, id StmtId) u32 {
		let c *mut StmtChunk = self.stmts.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if c.extra[lane] == 0 {
			c.extra[lane] = self.u32_pool.alloc_span(&self.arena, slots.stmt.FOR);
		}
		c.extra[lane]
	}

	/// Returns `stmt for inits` for the given node handle.
	pub fn stmt_for_inits(self *Self, id StmtId) SpanU32 {
		let ex u32 = self.stmts.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 {
			EMPTY_SPAN
		} else {
			.{ start = self.u32_pool.get(ex), len = self.u32_pool.get(ex + 1) }
		}
	}

	/// Sets `stmt for inits` on the target node.
	pub fn set_stmt_for_inits(self *mut Self, id StmtId, sp SpanU32) {
		let ex = self.ensure_stmt_for(id);
		self.u32_pool.set(ex, sp.start);
		self.u32_pool.set(ex + 1, sp.len);
	}

	/// Returns `stmt for cond` for the given node handle.
	pub fn stmt_for_cond(self *Self, id StmtId) ExprId {
		let ex u32 = self.stmts.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 { null_id.EXPR } else { .{ raw = self.u32_pool.get(ex + 2) } }
	}

	/// Sets `stmt for cond` on the target node.
	pub fn set_stmt_for_cond(self *mut Self, id StmtId, e ExprId) {
		let ex = self.ensure_stmt_for(id);
		self.u32_pool.set(ex + 2, e.raw);
	}

	/// Returns `stmt for steps` for the given node handle.
	pub fn stmt_for_steps(self *Self, id StmtId) SpanU32 {
		let ex u32 = self.stmts.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 {
			EMPTY_SPAN
		} else {
			.{ start = self.u32_pool.get(ex + 3), len = self.u32_pool.get(ex + 4) }
		}
	}

	/// Sets `stmt for steps` on the target node.
	pub fn set_stmt_for_steps(self *mut Self, id StmtId, sp SpanU32) {
		let ex = self.ensure_stmt_for(id);
		self.u32_pool.set(ex + 3, sp.start);
		self.u32_pool.set(ex + 4, sp.len);
	}

	/// Returns `stmt loop body` for the given node handle.
	pub fn stmt_loop_body(self *Self, id StmtId) StmtId {
		let ex u32 = self.stmts.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 { null_id.STMT } else { .{ raw = self.u32_pool.get(ex + 5) } }
	}

	/// Sets `stmt loop body` on the target node.
	pub fn set_stmt_loop_body(self *mut Self, id StmtId, s StmtId) {
		let ex = self.ensure_stmt_for(id);
		self.u32_pool.set(ex + 5, s.raw);
	}

	/// Returns `stmt scrutinee` for the given node handle.
	pub fn stmt_scrutinee(self *Self, id StmtId) ExprId {
		.{ raw = self.stmts.chunk(id.raw).a[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `stmt scrutinee` on the target node.
	pub fn set_stmt_scrutinee(self *mut Self, id StmtId, e ExprId) {
		self.stmts.chunk_mut(id.raw).a[(id.raw & chunk.LANE_MASK) cast usize] = e.raw;
	}

	/// Returns `stmt arms` for the given node handle.
	pub fn stmt_arms(self *Self, id StmtId) SpanU32 {
		let c *StmtChunk = self.stmts.chunk(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		.{ start = c.b[lane], len = c.extra[lane] }
	}

	/// Sets `stmt arms` on the target node.
	pub fn set_stmt_arms(self *mut Self, id StmtId, sp SpanU32) {
		let c *mut StmtChunk = self.stmts.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		c.b[lane] = sp.start;
		c.extra[lane] = sp.len;
	}

	/// Returns `stmt ret val` for the given node handle.
	pub fn stmt_ret_val(self *Self, id StmtId) ExprId {
		.{ raw = self.stmts.chunk(id.raw).a[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `stmt ret val` on the target node.
	pub fn set_stmt_ret_val(self *mut Self, id StmtId, e ExprId) {
		self.stmts.chunk_mut(id.raw).a[(id.raw & chunk.LANE_MASK) cast usize] = e.raw;
	}

	/// Returns `stmt defer body` for the given node handle.
	pub fn stmt_defer_body(self *Self, id StmtId) StmtId {
		.{ raw = self.stmts.chunk(id.raw).a[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `stmt defer body` on the target node.
	pub fn set_stmt_defer_body(self *mut Self, id StmtId, s StmtId) {
		self.stmts.chunk_mut(id.raw).a[(id.raw & chunk.LANE_MASK) cast usize] = s.raw;
	}

	/// Returns `stmt asm code` for the given node handle.
	pub fn stmt_asm_code(self *Self, id StmtId) []u8 {
		self.str(.{ raw = self.stmts.chunk(id.raw).a[(id.raw & chunk.LANE_MASK) cast usize] })
	}

	/// Sets `stmt asm code` on the target node.
	pub fn set_stmt_asm_code(self *mut Self, id StmtId, code []u8) {
		let sid = self.intern_str(code);
		self.stmts.chunk_mut(id.raw).a[(id.raw & chunk.LANE_MASK) cast usize] = sid.raw;
	}

	fn ensure_stmt_asm(self *mut Self, id StmtId) u32 {
		let c *mut StmtChunk = self.stmts.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if c.extra[lane] == 0 {
			c.extra[lane] = self.u32_pool.alloc_span(&self.arena, slots.stmt.ASM);
		}
		c.extra[lane]
	}

	/// Returns `stmt asm outputs` for the given node handle.
	pub fn stmt_asm_outputs(self *Self, id StmtId) SpanU32 {
		let ex u32 = self.stmts.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 {
			EMPTY_SPAN
		} else {
			.{ start = self.u32_pool.get(ex), len = self.u32_pool.get(ex + 1) }
		}
	}

	/// Sets `stmt asm outputs` on the target node.
	pub fn set_stmt_asm_outputs(self *mut Self, id StmtId, sp SpanU32) {
		let ex = self.ensure_stmt_asm(id);
		self.u32_pool.set(ex, sp.start);
		self.u32_pool.set(ex + 1, sp.len);
	}

	/// Returns `stmt asm inputs` for the given node handle.
	pub fn stmt_asm_inputs(self *Self, id StmtId) SpanU32 {
		let ex u32 = self.stmts.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 {
			EMPTY_SPAN
		} else {
			.{ start = self.u32_pool.get(ex + 2), len = self.u32_pool.get(ex + 3) }
		}
	}

	/// Sets `stmt asm inputs` on the target node.
	pub fn set_stmt_asm_inputs(self *mut Self, id StmtId, sp SpanU32) {
		let ex = self.ensure_stmt_asm(id);
		self.u32_pool.set(ex + 2, sp.start);
		self.u32_pool.set(ex + 3, sp.len);
	}

	/// Returns `stmt asm clobbers` for the given node handle.
	pub fn stmt_asm_clobbers(self *Self, id StmtId) SpanU32 {
		let ex u32 = self.stmts.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 {
			EMPTY_SPAN
		} else {
			.{ start = self.u32_pool.get(ex + 4), len = self.u32_pool.get(ex + 5) }
		}
	}

	/// Sets `stmt asm clobbers` on the target node.
	pub fn set_stmt_asm_clobbers(self *mut Self, id StmtId, sp SpanU32) {
		let ex = self.ensure_stmt_asm(id);
		self.u32_pool.set(ex + 4, sp.start);
		self.u32_pool.set(ex + 5, sp.len);
	}

	/// Allocates a new `TypeRefId` initialized with `kind` and `loc`.
	pub fn alloc_typeref(self *mut Self, kind TypeRefKind, loc front.log.SourceLoc) TypeRefId {
		let idx = self.typerefs.alloc_slot(&self.arena);
		if idx == 0 {
			return null_id.TYPEREF;
		}
		let c *mut TypeRefChunk = self.typerefs.chunk_mut(idx);
		let lane = (idx & chunk.LANE_MASK) cast usize;
		c.kind[lane] = kind;
		c.loc[lane] = loc;
		.{ raw = idx }
	}

	/// Returns `typeref kind` for the given node handle.
	pub fn typeref_kind(self *Self, id TypeRefId) TypeRefKind {
		self.typerefs.chunk(id.raw).kind[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `typeref loc` for the given node handle.
	pub fn typeref_loc(self *Self, id TypeRefId) front.log.SourceLoc {
		self.typerefs.chunk(id.raw).loc[(id.raw & chunk.LANE_MASK) cast usize]
	}

	/// Returns `typeref flag` for the given node handle.
	pub fn typeref_flag(self *Self, id TypeRefId, mask u8) bool {
		(self.typerefs.chunk(id.raw).flags[(id.raw & chunk.LANE_MASK) cast usize] & mask) != 0
	}

	/// Sets `typeref flag` on the target node.
	pub fn set_typeref_flag(self *mut Self, id TypeRefId, mask u8, val bool) {
		let c *mut TypeRefChunk = self.typerefs.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if val {
			c.flags[lane] = c.flags[lane] | mask;
		} else {
			c.flags[lane] = c.flags[lane] & ~mask;
		}
	}

	/// Returns `typeref base` for the given node handle.
	pub fn typeref_base(self *Self, id TypeRefId) TypeRefId {
		.{ raw = self.typerefs.chunk(id.raw).base[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `typeref base` on the target node.
	pub fn set_typeref_base(self *mut Self, id TypeRefId, b TypeRefId) {
		self.typerefs.chunk_mut(id.raw).base[(id.raw & chunk.LANE_MASK) cast usize] = b.raw;
	}

	/// Returns `typeref fn ret` for the given node handle.
	pub fn typeref_fn_ret(self *Self, id TypeRefId) TypeRefId {
		self.typeref_base(id)
	}

	/// Sets `typeref fn ret` on the target node.
	pub fn set_typeref_fn_ret(self *mut Self, id TypeRefId, r TypeRefId) {
		self.set_typeref_base(id, r);
	}

	/// Returns `typeref name` for the given node handle.
	pub fn typeref_name(self *Self, id TypeRefId) []u8 {
		self.str(.{ raw = self.typerefs.chunk(id.raw).aux[(id.raw & chunk.LANE_MASK) cast usize] })
	}

	/// Sets `typeref name` on the target node.
	pub fn set_typeref_name(self *mut Self, id TypeRefId, name []u8) {
		let sid = self.intern_str(name);
		self.typerefs.chunk_mut(id.raw).aux[(id.raw & chunk.LANE_MASK) cast usize] = sid.raw;
	}

	/// Returns `typeref array len expr` for the given node handle.
	pub fn typeref_array_len_expr(self *Self, id TypeRefId) ExprId {
		.{ raw = self.typerefs.chunk(id.raw).aux[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `typeref array len expr` on the target node.
	pub fn set_typeref_array_len_expr(self *mut Self, id TypeRefId, e ExprId) {
		self.typerefs.chunk_mut(id.raw).aux[(id.raw & chunk.LANE_MASK) cast usize] = e.raw;
	}

	/// Returns `typeref typeof expr` for the given node handle.
	pub fn typeref_typeof_expr(self *Self, id TypeRefId) ExprId {
		.{ raw = self.typerefs.chunk(id.raw).aux[(id.raw & chunk.LANE_MASK) cast usize] }
	}

	/// Sets `typeref typeof expr` on the target node.
	pub fn set_typeref_typeof_expr(self *mut Self, id TypeRefId, e ExprId) {
		self.typerefs.chunk_mut(id.raw).aux[(id.raw & chunk.LANE_MASK) cast usize] = e.raw;
	}

	/// Returns `typeref array len` for the given node handle.
	pub fn typeref_array_len(self *Self, id TypeRefId) usize {
		let idx u32 = self.typerefs.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if idx == 0 { 0 } else { self.u64_pool.get(idx) cast usize }
	}

	/// Sets `typeref array len` on the target node.
	pub fn set_typeref_array_len(self *mut Self, id TypeRefId, n usize) {
		let c *mut TypeRefChunk = self.typerefs.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if c.extra[lane] == 0 {
			c.extra[lane] = self.u64_pool.push(&self.arena, n cast u64);
		} else {
			self.u64_pool.set(c.extra[lane], n cast u64);
		}
	}

	fn ensure_typeref_extra(self *mut Self, id TypeRefId) u32 {
		let c *mut TypeRefChunk = self.typerefs.chunk_mut(id.raw);
		let lane = (id.raw & chunk.LANE_MASK) cast usize;
		if c.extra[lane] == 0 {
			c.extra[lane] = self.u32_pool.alloc_span(&self.arena, slots.extra.TYPEREF);
		}
		c.extra[lane]
	}

	/// Returns `typeref single` for the given node handle.
	pub fn typeref_single(self *Self, id TypeRefId) []u8 {
		let ex u32 = self.typerefs.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 { "" } else { self.str(.{ raw = self.u32_pool.get(ex) }) }
	}

	/// Sets `typeref single` on the target node.
	pub fn set_typeref_single(self *mut Self, id TypeRefId, s []u8) {
		let ex = self.ensure_typeref_extra(id);
		self.u32_pool.set(ex, self.intern_str(s).raw);
	}

	/// Returns `typeref path` for the given node handle.
	pub fn typeref_path(self *Self, id TypeRefId) SpanU32 {
		let ex u32 = self.typerefs.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 {
			EMPTY_SPAN
		} else {
			.{ start = self.u32_pool.get(ex + 1), len = self.u32_pool.get(ex + 2) }
		}
	}

	/// Sets `typeref path` on the target node.
	pub fn set_typeref_path(self *mut Self, id TypeRefId, sp SpanU32) {
		let ex = self.ensure_typeref_extra(id);
		self.u32_pool.set(ex + 1, sp.start);
		self.u32_pool.set(ex + 2, sp.len);
	}

	/// Returns `typeref generic args` for the given node handle.
	pub fn typeref_generic_args(self *Self, id TypeRefId) SpanU32 {
		let ex u32 = self.typerefs.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 {
			EMPTY_SPAN
		} else {
			.{ start = self.u32_pool.get(ex + 3), len = self.u32_pool.get(ex + 4) }
		}
	}

	/// Sets `typeref generic args` on the target node.
	pub fn set_typeref_generic_args(self *mut Self, id TypeRefId, sp SpanU32) {
		let ex = self.ensure_typeref_extra(id);
		self.u32_pool.set(ex + 3, sp.start);
		self.u32_pool.set(ex + 4, sp.len);
	}

	/// Returns `typeref fn params` for the given node handle.
	pub fn typeref_fn_params(self *Self, id TypeRefId) SpanU32 {
		let ex u32 = self.typerefs.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 {
			EMPTY_SPAN
		} else {
			.{ start = self.u32_pool.get(ex), len = self.u32_pool.get(ex + 1) }
		}
	}

	/// Sets `typeref fn params` on the target node.
	pub fn set_typeref_fn_params(self *mut Self, id TypeRefId, sp SpanU32) {
		let ex = self.ensure_typeref_extra(id);
		self.u32_pool.set(ex, sp.start);
		self.u32_pool.set(ex + 1, sp.len);
	}

	/// Returns `typeref fn attrs` for the given node handle.
	pub fn typeref_fn_attrs(self *Self, id TypeRefId) SpanU32 {
		let ex u32 = self.typerefs.chunk(id.raw).extra[(id.raw & chunk.LANE_MASK) cast usize];
		if ex == 0 {
			EMPTY_SPAN
		} else {
			.{ start = self.u32_pool.get(ex + 2), len = self.u32_pool.get(ex + 3) }
		}
	}

	/// Sets `typeref fn attrs` on the target node.
	pub fn set_typeref_fn_attrs(self *mut Self, id TypeRefId, sp SpanU32) {
		let ex = self.ensure_typeref_extra(id);
		self.u32_pool.set(ex + 2, sp.start);
		self.u32_pool.set(ex + 3, sp.len);
	}

	/// Returns `typeref tuple elems` for the given node handle.
	pub fn typeref_tuple_elems(self *Self, id TypeRefId) SpanU32 {
		self.typeref_fn_params(id)
	}

	/// Sets `typeref tuple elems` on the target node.
	pub fn set_typeref_tuple_elems(self *mut Self, id TypeRefId, sp SpanU32) {
		self.set_typeref_fn_params(id, sp);
	}
}
