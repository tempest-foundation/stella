mod bind.llvm.ir;
import "./core.sl";
import "./llvm.sl";

$[fn.abi(c), link.name]
extern fn LLVMCreateBuilderInContext(context *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMDisposeBuilder(builder *opaque);

$[fn.abi(c), link.name]
extern fn LLVMPositionBuilderAtEnd(builder *opaque, block *opaque);

$[fn.abi(c), link.name]
extern fn LLVMGetInsertBlock(builder *opaque) ?*opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildRetVoid(builder *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildRet(builder *opaque, value *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildBr(builder *opaque, destination *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildCondBr(
	builder *opaque,
	condition *opaque,
	then_block *opaque,
	else_block *opaque
) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildAdd(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildSub(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildMul(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildAlloca(builder *opaque, ty *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildLoad2(builder *opaque, ty *opaque, pointer *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildStore(builder *opaque, value *opaque, pointer *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildGEP2(
	builder *opaque,
	ty *opaque,
	pointer *opaque,
	indices **opaque,
	index_count u32,
	name [*]u8
) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildGlobalStringPtr(builder *opaque, value [*]u8, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildBitCast(builder *opaque, value *opaque, destination *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildICmp(
	builder *opaque,
	predicate bind.llvm.IntPredicate,
	lhs *opaque,
	rhs *opaque,
	name [*]u8
) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildPhi(builder *opaque, ty *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMAddIncoming(phi_node *opaque, values **opaque, blocks **opaque, count u32);

$[fn.abi(c), link.name]
extern fn LLVMPositionBuilderBefore(builder *opaque, instr *opaque);

$[fn.abi(c), link.name]
extern fn LLVMBuildUnreachable(builder *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildSDiv(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildUDiv(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildSRem(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildURem(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildFAdd(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildFSub(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildFMul(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildFDiv(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildFRem(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildFNeg(builder *opaque, val *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildNeg(builder *opaque, val *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildNot(builder *opaque, val *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildShl(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildLShr(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildAShr(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildAnd(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildOr(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildXor(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildFCmp(
	builder *opaque,
	predicate bind.llvm.RealPredicate,
	lhs *opaque,
	rhs *opaque,
	name [*]u8
) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildTrunc(builder *opaque, val *opaque, dest *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildZExt(builder *opaque, val *opaque, dest *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildSExt(builder *opaque, val *opaque, dest *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildFPToUI(builder *opaque, val *opaque, dest *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildFPToSI(builder *opaque, val *opaque, dest *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildUIToFP(builder *opaque, val *opaque, dest *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildSIToFP(builder *opaque, val *opaque, dest *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildFPTrunc(builder *opaque, val *opaque, dest *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildFPExt(builder *opaque, val *opaque, dest *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildPtrToInt(builder *opaque, val *opaque, dest *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildIntToPtr(builder *opaque, val *opaque, dest *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildSelect(
	builder *opaque,
	cond *opaque,
	then_val *opaque,
	else_val *opaque,
	name [*]u8
) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildStructGEP2(
	builder *opaque,
	ty *opaque,
	pointer *opaque,
	index u32,
	name [*]u8
) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildExtractValue(builder *opaque, agg *opaque, index u32, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildInsertValue(
	builder *opaque,
	agg *opaque,
	elt *opaque,
	index u32,
	name [*]u8
) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildCall2(
	builder *opaque,
	function_type *opaque,
	function *opaque,
	arguments ?**opaque,
	argument_count u32,
	name [*]u8
) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildNUWAdd(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildNUWSub(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildNUWMul(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildNSWAdd(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildNSWSub(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildNSWMul(builder *opaque, lhs *opaque, rhs *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildSwitch(builder *opaque, val *opaque, else_block *opaque, num_cases u32) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMAddCase(switch_val *opaque, on_val *opaque, dest *opaque);

$[fn.abi(c), link.name]
extern fn LLVMSetOrdering(inst *opaque, ordering bind.llvm.AtomicOrdering);

$[fn.abi(c), link.name]
extern fn LLVMSetWeak(cmpxchg_inst *opaque, is_weak i32);

$[fn.abi(c), link.name]
extern fn LLVMBuildFence(
	builder *opaque,
	ordering bind.llvm.AtomicOrdering,
	single_thread i32,
	name [*]u8
) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildAtomicRMW(
	builder *opaque,
	op bind.llvm.AtomicRMWBinOp,
	ptr *opaque,
	val *opaque,
	ordering bind.llvm.AtomicOrdering,
	single_thread i32
) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMBuildAtomicCmpXchg(
	builder *opaque,
	ptr *opaque,
	cmp *opaque,
	new_val *opaque,
	success_ordering bind.llvm.AtomicOrdering,
	failure_ordering bind.llvm.AtomicOrdering,
	single_thread i32
) *opaque;

/// Managed handle wrapping an LLVMBuilderRef.
pub struct Builder {
	pub handle *opaque
}

impl bind.llvm.Disposable for Builder {
	fn dispose(self *Self) {
		LLVMDisposeBuilder(self.handle);
	}
}

/// LLVM `builder` wrapper operations.
pub mod builder {
	/// Invokes LLVM `create`.
	pub fn create(ctx *bind.llvm.core.Context) Builder {
		.{ handle = LLVMCreateBuilderInContext(ctx.handle) }
	}

	/// Invokes LLVM `wrap`.
	pub fn wrap(raw *opaque) Builder {
		.{ handle = raw }
	}
}

/// Builder positioning helpers.
pub mod position {
	/// Invokes LLVM `at_end`.
	pub fn at_end(b *Builder, block *opaque) {
		LLVMPositionBuilderAtEnd(b.handle, block);
	}

	/// Invokes LLVM `before`.
	pub fn before(b *Builder, instr *opaque) { LLVMPositionBuilderBefore(b.handle, instr); }
}

/// IR insertion helpers.
pub mod insert {
	/// Returns the insertion block, or null if the builder has no insertion point.
	pub fn block(b *Builder) ?*opaque {
		LLVMGetInsertBlock(b.handle)
	}

	/// Invokes LLVM `value`.
	pub fn value(
		b *Builder,
		agg bind.llvm.core.Value,
		elt bind.llvm.core.Value,
		index u32,
		name [*]u8
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(
			LLVMBuildInsertValue(b.handle, agg.handle, elt.handle, index, name)
		)
	}
}

/// Invokes LLVM `ret_void`.
pub fn ret_void(b *Builder) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildRetVoid(b.handle))
}

/// Invokes LLVM `ret`.
pub fn ret(b *Builder, val bind.llvm.core.Value) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildRet(b.handle, val.handle))
}

/// Invokes LLVM `branch`.
pub fn branch(b *Builder, dest *opaque) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildBr(b.handle, dest))
}

/// Invokes LLVM `cond_branch`.
pub fn cond_branch(
	b *Builder,
	cond bind.llvm.core.Value,
	then_block *opaque,
	else_block *opaque
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildCondBr(b.handle, cond.handle, then_block, else_block))
}

/// Invokes LLVM `add`.
pub fn add(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildAdd(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `sub`.
pub fn sub(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildSub(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `mul`.
pub fn mul(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildMul(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `alloca`.
pub fn alloca(b *Builder, ty bind.llvm.core.Type, name [*]u8) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildAlloca(b.handle, ty.handle, name))
}

/// Invokes LLVM `load`.
pub fn load(
	b *Builder,
	ty bind.llvm.core.Type,
	pointer bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildLoad2(b.handle, ty.handle, pointer.handle, name))
}

/// Invokes LLVM `store`.
pub fn store(
	b *Builder,
	val bind.llvm.core.Value,
	pointer bind.llvm.core.Value
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildStore(b.handle, val.handle, pointer.handle))
}

/// Invokes LLVM `gep`.
pub fn gep(
	b *Builder,
	ty bind.llvm.core.Type,
	pointer bind.llvm.core.Value,
	indices **opaque,
	index_count u32,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(
		LLVMBuildGEP2(
			b.handle,
			ty.handle,
			pointer.handle,
			indices,
			index_count,
			name
		)
	)
}

/// Invokes LLVM `global_string_pointer`.
pub fn global_string_pointer(b *Builder, val [*]u8, name [*]u8) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildGlobalStringPtr(b.handle, val, name))
}

/// Bitwise and bitcast builders.
pub mod bit {
	/// Invokes LLVM `cast_val`.
	pub fn bcast(
		b *Builder,
		val bind.llvm.core.Value,
		dest bind.llvm.core.Type,
		name [*]u8
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(LLVMBuildBitCast(b.handle, val.handle, dest.handle, name))
	}

	/// Invokes LLVM `and_val`.
	pub fn band(
		b *Builder,
		lhs bind.llvm.core.Value,
		rhs bind.llvm.core.Value,
		name [*]u8
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(LLVMBuildAnd(b.handle, lhs.handle, rhs.handle, name))
	}

	/// Invokes LLVM `or_val`.
	pub fn bor(
		b *Builder,
		lhs bind.llvm.core.Value,
		rhs bind.llvm.core.Value,
		name [*]u8
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(LLVMBuildOr(b.handle, lhs.handle, rhs.handle, name))
	}

	/// Invokes LLVM `xor_val`.
	pub fn bxor(
		b *Builder,
		lhs bind.llvm.core.Value,
		rhs bind.llvm.core.Value,
		name [*]u8
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(LLVMBuildXor(b.handle, lhs.handle, rhs.handle, name))
	}
}

/// Comparison instruction builders.
pub mod compare {
	/// Invokes LLVM `integer`.
	pub fn integer(
		b *Builder,
		pred bind.llvm.IntPredicate,
		lhs bind.llvm.core.Value,
		rhs bind.llvm.core.Value,
		name [*]u8
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(LLVMBuildICmp(b.handle, pred, lhs.handle, rhs.handle, name))
	}

	/// Invokes LLVM `real`.
	pub fn real(
		b *Builder,
		pred bind.llvm.RealPredicate,
		lhs bind.llvm.core.Value,
		rhs bind.llvm.core.Value,
		name [*]u8
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(LLVMBuildFCmp(b.handle, pred, lhs.handle, rhs.handle, name))
	}
}

/// Invokes LLVM `phi`.
pub fn phi(b *Builder, ty bind.llvm.core.Type, name [*]u8) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildPhi(b.handle, ty.handle, name))
}

/// Phi and switch helpers.
pub mod add {
	/// Invokes LLVM `incoming`.
	pub fn incoming(phi_node bind.llvm.core.Value, values **opaque, blocks **opaque, count u32) {
		LLVMAddIncoming(phi_node.handle, values, blocks, count);
	}

	/// Invokes LLVM `case`.
	pub fn case(switch_val bind.llvm.core.Value, on_val bind.llvm.core.Value, dest *opaque) {
		LLVMAddCase(switch_val.handle, on_val.handle, dest);
	}
}

/// Invokes LLVM `call`.
pub fn call(
	b *Builder,
	fn_type bind.llvm.core.Type,
	fn_val bind.llvm.core.Value,
	args ?**opaque,
	arg_count u32,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(
		LLVMBuildCall2(
			b.handle,
			fn_type.handle,
			fn_val.handle,
			args,
			arg_count,
			name
		)
	)
}

/// Control-flow instruction builders.
pub mod inst {
	/// Branch and terminator builders.
	pub mod br {
		/// Invokes LLVM `unreachable`.
		pub fn unreach(b *Builder) bind.llvm.core.Value {
			bind.llvm.core.wrap.value(LLVMBuildUnreachable(b.handle))
		}

		/// Invokes LLVM `switch_br`.
		pub fn switch_to(
			b *Builder,
			val bind.llvm.core.Value,
			else_block *opaque,
			num_cases u32
		) bind.llvm.core.Value {
			bind.llvm.core.wrap.value(LLVMBuildSwitch(b.handle, val.handle, else_block, num_cases))
		}
	}
}

/// Invokes LLVM `sdiv`.
pub fn sdiv(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildSDiv(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `udiv`.
pub fn udiv(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildUDiv(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `srem`.
pub fn srem(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildSRem(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `urem`.
pub fn urem(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildURem(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `fadd`.
pub fn fadd(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildFAdd(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `fsub`.
pub fn fsub(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildFSub(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `fmul`.
pub fn fmul(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildFMul(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `fdiv`.
pub fn fdiv(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildFDiv(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `frem`.
pub fn frem(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildFRem(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `fneg`.
pub fn fneg(b *Builder, val bind.llvm.core.Value, name [*]u8) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildFNeg(b.handle, val.handle, name))
}

/// Invokes LLVM `neg`.
pub fn neg(b *Builder, val bind.llvm.core.Value, name [*]u8) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildNeg(b.handle, val.handle, name))
}

/// Invokes LLVM `not_val`.
pub fn not_val(b *Builder, val bind.llvm.core.Value, name [*]u8) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildNot(b.handle, val.handle, name))
}

/// Invokes LLVM `shl`.
pub fn shl(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildShl(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `lshr`.
pub fn lshr(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildLShr(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `ashr`.
pub fn ashr(
	b *Builder,
	lhs bind.llvm.core.Value,
	rhs bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildAShr(b.handle, lhs.handle, rhs.handle, name))
}

/// Invokes LLVM `trunc`.
pub fn trunc(
	b *Builder,
	val bind.llvm.core.Value,
	dest bind.llvm.core.Type,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildTrunc(b.handle, val.handle, dest.handle, name))
}

/// Invokes LLVM `zext`.
pub fn zext(
	b *Builder,
	val bind.llvm.core.Value,
	dest bind.llvm.core.Type,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildZExt(b.handle, val.handle, dest.handle, name))
}

/// Invokes LLVM `sext`.
pub fn sext(
	b *Builder,
	val bind.llvm.core.Value,
	dest bind.llvm.core.Type,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildSExt(b.handle, val.handle, dest.handle, name))
}

/// Invokes LLVM `fptoui`.
pub fn fptoui(
	b *Builder,
	val bind.llvm.core.Value,
	dest bind.llvm.core.Type,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildFPToUI(b.handle, val.handle, dest.handle, name))
}

/// Invokes LLVM `fptosi`.
pub fn fptosi(
	b *Builder,
	val bind.llvm.core.Value,
	dest bind.llvm.core.Type,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildFPToSI(b.handle, val.handle, dest.handle, name))
}

/// Invokes LLVM `uitofp`.
pub fn uitofp(
	b *Builder,
	val bind.llvm.core.Value,
	dest bind.llvm.core.Type,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildUIToFP(b.handle, val.handle, dest.handle, name))
}

/// Invokes LLVM `sitofp`.
pub fn sitofp(
	b *Builder,
	val bind.llvm.core.Value,
	dest bind.llvm.core.Type,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildSIToFP(b.handle, val.handle, dest.handle, name))
}

/// Invokes LLVM `fptrunc`.
pub fn fptrunc(
	b *Builder,
	val bind.llvm.core.Value,
	dest bind.llvm.core.Type,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildFPTrunc(b.handle, val.handle, dest.handle, name))
}

/// Invokes LLVM `fpext`.
pub fn fpext(
	b *Builder,
	val bind.llvm.core.Value,
	dest bind.llvm.core.Type,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildFPExt(b.handle, val.handle, dest.handle, name))
}

/// Invokes LLVM `ptrtoint`.
pub fn ptrtoint(
	b *Builder,
	val bind.llvm.core.Value,
	dest bind.llvm.core.Type,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildPtrToInt(b.handle, val.handle, dest.handle, name))
}

/// Invokes LLVM `inttoptr`.
pub fn inttoptr(
	b *Builder,
	val bind.llvm.core.Value,
	dest bind.llvm.core.Type,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildIntToPtr(b.handle, val.handle, dest.handle, name))
}

/// Invokes LLVM `select`.
pub fn select(
	b *Builder,
	cond bind.llvm.core.Value,
	then_val bind.llvm.core.Value,
	else_val bind.llvm.core.Value,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(
		LLVMBuildSelect(b.handle,
		cond.handle,
		then_val.handle,
		else_val.handle,
		name)
	)
}

/// Invokes LLVM `struct_gep`.
pub fn struct_gep(
	b *Builder,
	ty bind.llvm.core.Type,
	pointer bind.llvm.core.Value,
	index u32,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildStructGEP2(b.handle, ty.handle, pointer.handle, index, name))
}

/// Invokes LLVM `extract_value`.
pub fn extract_value(
	b *Builder,
	agg bind.llvm.core.Value,
	index u32,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(LLVMBuildExtractValue(b.handle, agg.handle, index, name))
}

/// No-unsigned-wrap integer arithmetic builders.
pub mod nuw {
	/// Invokes LLVM `nuw.add`.
	pub fn add(
		b *Builder,
		lhs bind.llvm.core.Value,
		rhs bind.llvm.core.Value,
		name [*]u8
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(LLVMBuildNUWAdd(b.handle, lhs.handle, rhs.handle, name))
	}

	/// Invokes LLVM `nuw.sub`.
	pub fn sub(
		b *Builder,
		lhs bind.llvm.core.Value,
		rhs bind.llvm.core.Value,
		name [*]u8
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(LLVMBuildNUWSub(b.handle, lhs.handle, rhs.handle, name))
	}

	/// Invokes LLVM `nuw.mul`.
	pub fn mul(
		b *Builder,
		lhs bind.llvm.core.Value,
		rhs bind.llvm.core.Value,
		name [*]u8
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(LLVMBuildNUWMul(b.handle, lhs.handle, rhs.handle, name))
	}
}

/// No-signed-wrap integer arithmetic builders.
pub mod nsw {
	/// Invokes LLVM `nsw.add`.
	pub fn add(
		b *Builder,
		lhs bind.llvm.core.Value,
		rhs bind.llvm.core.Value,
		name [*]u8
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(LLVMBuildNSWAdd(b.handle, lhs.handle, rhs.handle, name))
	}

	/// Invokes LLVM `nsw.sub`.
	pub fn sub(
		b *Builder,
		lhs bind.llvm.core.Value,
		rhs bind.llvm.core.Value,
		name [*]u8
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(LLVMBuildNSWSub(b.handle, lhs.handle, rhs.handle, name))
	}

	/// Invokes LLVM `nsw.mul`.
	pub fn mul(
		b *Builder,
		lhs bind.llvm.core.Value,
		rhs bind.llvm.core.Value,
		name [*]u8
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(LLVMBuildNSWMul(b.handle, lhs.handle, rhs.handle, name))
	}
}

/// Instruction property setters.
pub mod set {
	/// Invokes LLVM `ordering`.
	pub fn ordering(inst bind.llvm.core.Value, ordering bind.llvm.AtomicOrdering) {
		LLVMSetOrdering(inst.handle, ordering);
	}

	/// Invokes LLVM `weak`.
	pub fn weak(cmpxchg_inst bind.llvm.core.Value, is_weak bool) {
		LLVMSetWeak(cmpxchg_inst.handle, if is_weak { 1 } else { 0 });
	}
}

/// Invokes LLVM `fence`.
pub fn fence(
	b *Builder,
	ordering bind.llvm.AtomicOrdering,
	single_thread bool,
	name [*]u8
) bind.llvm.core.Value {
	bind.llvm.core.wrap.value(
		LLVMBuildFence(
			b.handle,
			ordering,
			if single_thread { 1 } else { 0 },
			name
		)
	)
}

/// Atomic operation builders.
pub mod atomic {
	/// Invokes LLVM `rmw`.
	pub fn rmw(
		b *Builder,
		op bind.llvm.AtomicRMWBinOp,
		ptr bind.llvm.core.Value,
		val bind.llvm.core.Value,
		ordering bind.llvm.AtomicOrdering,
		single_thread bool
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(
			LLVMBuildAtomicRMW(
				b.handle,
				op,
				ptr.handle,
				val.handle,
				ordering,
				if single_thread { 1 } else { 0 }
			)
		)
	}

	/// Invokes LLVM `cmpxchg`.
	pub fn cmpxchg(
		b *Builder,
		ptr bind.llvm.core.Value,
		cmp bind.llvm.core.Value,
		new_val bind.llvm.core.Value,
		success_ordering bind.llvm.AtomicOrdering,
		failure_ordering bind.llvm.AtomicOrdering,
		single_thread bool
	) bind.llvm.core.Value {
		bind.llvm.core.wrap.value(
			LLVMBuildAtomicCmpXchg(
				b.handle,
				ptr.handle,
				cmp.handle,
				new_val.handle,
				success_ordering,
				failure_ordering,
				if single_thread { 1 } else { 0 }
			)
		)
	}
}
