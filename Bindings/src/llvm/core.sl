mod bind.llvm.core;
import "./llvm.sl";

$[fn.abi(c), link.name]
extern fn LLVMContextCreate() *opaque;

$[fn.abi(c), link.name]
extern fn LLVMContextDispose(context *opaque);

$[fn.abi(c), link.name]
extern fn LLVMModuleCreateWithNameInContext(name [*]u8, context *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMDisposeModule(module *opaque);

$[fn.abi(c), link.name]
extern fn LLVMSetSourceFileName(module *opaque, name [*]u8, length usize);

$[fn.abi(c), link.name]
extern fn LLVMSetDataLayout(module *opaque, layout [*]u8);

$[fn.abi(c), link.name]
extern fn LLVMSetTarget(module *opaque, triple [*]u8);

$[fn.abi(c), link.name]
extern fn LLVMPrintModuleToFile(module *opaque, filename [*]u8, error_message *mut ?[*]u8) i32;

$[fn.abi(c), link.name]
extern fn LLVMPrintModuleToString(module *opaque) [*]u8;

$[fn.abi(c), link.name]
extern fn LLVMDisposeMessage(message [*]u8);

$[fn.abi(c), link.name]
extern fn LLVMVoidTypeInContext(context *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMInt1TypeInContext(context *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMInt8TypeInContext(context *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMInt16TypeInContext(context *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMInt32TypeInContext(context *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMInt64TypeInContext(context *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMIntTypeInContext(context *opaque, bits u32) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMFloatTypeInContext(context *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMDoubleTypeInContext(context *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMFunctionType(
	return_type *opaque,
	parameters ?**opaque,
	parameter_count u32,
	variadic i32
) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMStructCreateNamed(context *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMStructSetBody(structure *opaque, elements ?**opaque, element_count u32, packed i32);

$[fn.abi(c), link.name]
extern fn LLVMStructTypeInContext(
	context *opaque,
	elements ?**opaque,
	element_count u32,
	packed i32
) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMArrayType2(element *opaque, element_count u64) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMPointerTypeInContext(context *opaque, address_space u32) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMVectorType(element *opaque, element_count u32) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMScalableVectorType(element *opaque, element_count u32) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMGetTypeKind(ty *opaque) bind.llvm.TypeKind;

$[fn.abi(c), link.name]
extern fn LLVMGetIntTypeWidth(ty *opaque) u32;

$[fn.abi(c), link.name]
extern fn LLVMGetPointerAddressSpace(ty *opaque) u32;

$[fn.abi(c), link.name]
extern fn LLVMAddFunction(module *opaque, name [*]u8, function_type *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMAddGlobal(module *opaque, ty *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMSetInitializer(global_var *opaque, constant_val *opaque);

$[fn.abi(c), link.name]
extern fn LLVMSetGlobalConstant(global_var *opaque, is_constant i32);

$[fn.abi(c), link.name]
extern fn LLVMSetSection(global_obj *opaque, section [*]u8);

$[fn.abi(c), link.name]
extern fn LLVMSetAlignment(value *opaque, bytes u32);

$[fn.abi(c), link.name]
extern fn LLVMGetBasicBlockTerminator(block *opaque) ?*opaque;

$[fn.abi(c), link.name]
extern fn LLVMGetFirstInstruction(block *opaque) ?*opaque;

$[fn.abi(c), link.name]
extern fn LLVMHalfTypeInContext(context *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMFP128TypeInContext(context *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMConstStringInContext2(
	context *opaque,
	str [*]u8,
	length usize,
	dont_null_terminate i32
) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMConstStructInContext(context *opaque, vals **opaque, count u32, packed i32) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMConstArray2(elem_ty *opaque, vals **opaque, length u64) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMGetUndef(ty *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMGetNamedFunction(module *opaque, name [*]u8) ?*opaque;

$[fn.abi(c), link.name]
extern fn LLVMGetNamedFunctionWithLength(module *opaque, name [*]u8, length usize) ?*opaque;

$[fn.abi(c), link.name]
extern fn LLVMTypeOf(value *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMGetValueName2(value *opaque, length *usize) [*]u8;

$[fn.abi(c), link.name]
extern fn LLVMSetValueName2(value *opaque, name [*]u8, length usize);

$[fn.abi(c), link.name]
extern fn LLVMGetLinkage(value *opaque) bind.llvm.Linkage;

$[fn.abi(c), link.name]
extern fn LLVMSetLinkage(value *opaque, linkage bind.llvm.Linkage);

$[fn.abi(c), link.name]
extern fn LLVMGetVisibility(value *opaque) bind.llvm.Visibility;

$[fn.abi(c), link.name]
extern fn LLVMSetVisibility(value *opaque, viz bind.llvm.Visibility);

$[fn.abi(c), link.name]
extern fn LLVMIsDeclaration(value *opaque) i32;

$[fn.abi(c), link.name]
extern fn LLVMCountParams(function *opaque) u32;

$[fn.abi(c), link.name]
extern fn LLVMGetParam(function *opaque, index u32) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMGetFirstBasicBlock(function *opaque) ?*opaque;

$[fn.abi(c), link.name]
extern fn LLVMGetNextBasicBlock(block *opaque) ?*opaque;

$[fn.abi(c), link.name]
extern fn LLVMGetEntryBasicBlock(function *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMAppendBasicBlockInContext(context *opaque, function *opaque, name [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMConstNull(ty *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMConstInt(ty *opaque, value u64, sign_extend i32) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMConstReal(ty *opaque, value f64) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMConstIntGetZExtValue(value *opaque) u64;

$[fn.abi(c), link.name]
extern fn LLVMConstIntGetSExtValue(value *opaque) i64;

$[fn.abi(c), link.name]
extern fn LLVMIsAConstantInt(value *opaque) ?*opaque;

$[fn.abi(c), link.name]
extern fn LLVMGetTypeByName2(context *opaque, name [*]u8) ?*opaque;

$[fn.abi(c), link.name]
extern fn LLVMGetFirstFunction(module *opaque) ?*opaque;

$[fn.abi(c), link.name]
extern fn LLVMGetNextFunction(fn_val *opaque) ?*opaque;

$[fn.abi(c), link.name]
extern fn LLVMAddTargetDependentFunctionAttr(fn_val *opaque, attr [*]u8, val [*]u8);

$[fn.abi(c), link.name]
extern fn LLVMSetFunctionCallConv(fn_val *opaque, cc u32);

$[fn.abi(c), link.name]
extern fn LLVMSetInstructionCallConv(instr *opaque, cc u32);

$[fn.abi(c), link.name]
extern fn LLVMGetEnumAttributeKindForName(name [*]u8, slen usize) u32;

$[fn.abi(c), link.name]
extern fn LLVMCreateEnumAttribute(context *opaque, kind_id u32, val u64) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMCreateTypeAttribute(context *opaque, kind_id u32, type_ref *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMAddAttributeAtIndex(fn_val *opaque, idx u32, attr *opaque);

$[fn.abi(c), link.name]
extern fn LLVMRemoveEnumAttributeAtIndex(fn_val *opaque, idx u32, kind_id u32);

$[fn.abi(c), link.name]
extern fn LLVMAddCallSiteAttribute(call_val *opaque, idx u32, attr *opaque);

$[fn.abi(c), link.name]
extern fn LLVMSetVolatile(inst *opaque, is_volatile i32);

$[fn.abi(c), link.name]
extern fn LLVMSetExact(div_or_shr *opaque, is_exact i32);

$[fn.abi(c), link.name]
extern fn LLVMIsACallInst(val *opaque) ?*opaque;

$[fn.abi(c), link.name]
extern fn LLVMSetTailCall(call_inst *opaque, is_tail i32);

$[fn.abi(c), link.name]
extern fn LLVMSetThreadLocal(global_var *opaque, is_thread_local i32);

$[fn.abi(c), link.name]
extern fn LLVMSetThreadLocalMode(global_var *opaque, mode bind.llvm.ThreadLocalMode);

$[fn.abi(c), link.name]
extern fn LLVMCountBasicBlocks(fn_val *opaque) u32;

$[fn.abi(c), link.name]
extern fn LLVMGetMDKindIDInContext(ctx *opaque, name [*]u8, slen u32) u32;

$[fn.abi(c), link.name]
extern fn LLVMMDNodeInContext2(ctx *opaque, mds ?*mut *opaque, count usize) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMMDStringInContext2(ctx *opaque, str [*]u8, slen usize) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMMetadataAsValue(ctx *opaque, md *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMValueAsMetadata(val *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMSetMetadata(val *opaque, kind_id u32, node *opaque);

$[fn.abi(c), link.name]
extern fn LLVMGetInlineAsm(
	ty *opaque,
	asm_str [*]u8,
	asm_len usize,
	constraints [*]u8,
	constraints_len usize,
	has_side_effects i32,
	is_align_stack i32,
	dialect i32,
	can_throw i32
) *opaque;

/// Managed handle wrapping an LLVMContextRef.
pub struct Context {
	pub handle *opaque
}

/// Managed handle wrapping an LLVMModuleRef.
pub struct Module {
	pub handle *opaque
}

/// Managed handle wrapping an LLVMTypeRef.
pub struct Type {
	pub handle *opaque
}

/// Managed handle wrapping an LLVMValueRef.
pub struct Value {
	pub handle *opaque
}

/// Managed handle wrapping an LLVMMetadataRef.
pub struct Metadata {
	pub handle *opaque
}

impl bind.llvm.Disposable for Context {
	fn dispose(self *Self) {
		LLVMContextDispose(self.handle);
	}
}

impl bind.llvm.Disposable for Module {
	fn dispose(self *Self) {
		LLVMDisposeModule(self.handle);
	}
}

/// Handle wrapping helpers for LLVM core objects.
pub mod wrap {
	/// Wraps a raw `LLVMContextRef` pointer.
	pub fn context(raw *opaque) Context {
		.{ handle = raw }
	}

	/// Wraps a raw `LLVMModuleRef` pointer.
	pub fn module(raw *opaque) Module {
		.{ handle = raw }
	}

	/// Wraps a raw `LLVMTypeRef` pointer.
	pub fn ty(raw *opaque) Type {
		.{ handle = raw }
	}

	/// Wraps a raw `LLVMValueRef` pointer.
	pub fn value(raw *opaque) Value {
		.{ handle = raw }
	}

	/// Wraps a raw `LLVMMetadataRef` pointer.
	pub fn metadata(raw *opaque) Metadata {
		.{ handle = raw }
	}
}

/// LLVM `context` wrapper operations.
pub mod context {
	/// Invokes LLVM `create`.
	pub fn create() Context {
		wrap.context(LLVMContextCreate())
	}
}

/// LLVM `module` wrapper operations.
pub mod module {
	/// Invokes LLVM `create`.
	pub fn create(name [*]u8, ctx *Context) Module {
		wrap.module(LLVMModuleCreateWithNameInContext(name, ctx.handle))
	}
	/// Invokes LLVM `dispose_message`.
	pub fn dispose_message(message [*]u8) {
		LLVMDisposeMessage(message);
	}
}

// Module methods
/// Module, global, and function property setters.
pub mod set {
	/// Invokes LLVM `source_file_name`.
	pub fn source_file_name(m *Module, name [*]u8, length usize) {
		LLVMSetSourceFileName(m.handle, name, length);
	}

	/// Invokes LLVM `data_layout`.
	pub fn data_layout(m *Module, layout [*]u8) {
		LLVMSetDataLayout(m.handle, layout);
	}

	/// Invokes LLVM `target`.
	pub fn target(m *Module, triple [*]u8) {
		LLVMSetTarget(m.handle, triple);
	}

	/// Invokes LLVM `initializer`.
	pub fn initializer(global_var *Value, val Value) {
		LLVMSetInitializer(global_var.handle, val.handle);
	}

	/// Invokes LLVM `global_constant`.
	pub fn global_constant(global_var *Value, is_const bool) {
		LLVMSetGlobalConstant(global_var.handle, if is_const { 1 } else { 0 });
	}

	/// Invokes LLVM `section`.
	pub fn section(val *Value, section [*]u8) {
		LLVMSetSection(val.handle, section);
	}

	/// Invokes LLVM `alignment`.
	pub fn alignment(val *Value, bytes u32) {
		LLVMSetAlignment(val.handle, bytes);
	}

	/// Call convention setters.
	pub mod call_conv {
		/// Invokes LLVM `function_call_conv`.
		pub fn function(fn_val Value, cc u32) {
			LLVMSetFunctionCallConv(fn_val.handle, cc);
		}

		/// Invokes LLVM `instr_call_conv`.
		pub fn instr(instr Value, cc u32) {
			LLVMSetInstructionCallConv(instr.handle, cc);
		}
	}

	/// Invokes LLVM `linkage`.
	pub fn linkage(val *Value, l bind.llvm.Linkage) { LLVMSetLinkage(val.handle, l); }

	/// Invokes LLVM `visibility`.
	pub fn visibility(val *Value, v bind.llvm.Visibility) { LLVMSetVisibility(val.handle, v); }

	/// Sets the volatile flag on a load or store instruction.
	pub fn volatile_flag(inst *Value, flag bool) {
		LLVMSetVolatile(inst.handle, if flag { 1 } else { 0 });
	}

	/// Marks a division or right-shift instruction as `exact`.
	pub fn exact(inst *Value, is_exact bool) {
		LLVMSetExact(inst.handle, if is_exact { 1 } else { 0 });
	}

	/// Marks a call instruction as a tail call.
	pub fn tail_call(call_inst *Value, is_tail bool) {
		LLVMSetTailCall(call_inst.handle, if is_tail { 1 } else { 0 });
	}

	/// Thread-local storage setters on global variables.
	pub mod tls {
		/// Sets whether a global variable is thread-local.
		pub fn enable(global_var *Value, is_tl bool) {
			LLVMSetThreadLocal(global_var.handle, if is_tl { 1 } else { 0 });
		}

		/// Sets the thread-local storage model on a global variable.
		pub fn mode(global_var *Value, m bind.llvm.ThreadLocalMode) {
			LLVMSetThreadLocalMode(global_var.handle, m);
		}
	}

	/// Attaches metadata `node` of kind `kind_id` to instruction `val`.
	pub fn metadata(val *Value, kind_id u32, node Value) {
		LLVMSetMetadata(val.handle, kind_id, node.handle);
	}
}

/// Metadata construction and conversion helpers.
pub mod md {
	/// Looks up or registers a metadata kind ID in `ctx`.
	pub fn kind_id(ctx *Context, name [*]u8, slen u32) u32 {
		LLVMGetMDKindIDInContext(ctx.handle, name, slen)
	}

	/// Creates a metadata tuple node in `ctx`.
	pub fn node(ctx *Context, mds ?*mut *opaque, count usize) Metadata {
		wrap.metadata(LLVMMDNodeInContext2(ctx.handle, mds, count))
	}

	/// Creates a metadata string in `ctx`.
	pub fn string(ctx *Context, str [*]u8, slen usize) Metadata {
		wrap.metadata(LLVMMDStringInContext2(ctx.handle, str, slen))
	}

	/// Value/Metadata conversion helpers.
	pub mod val {
		/// Converts a `Metadata` node into a `Value` for `set.metadata`.
		pub fn to(ctx *Context, m Metadata) Value {
			wrap.value(LLVMMetadataAsValue(ctx.handle, m.handle))
		}

		/// Converts an LLVM `Value` into a `Metadata` node.
		pub fn from(v Value) Metadata {
			wrap.metadata(LLVMValueAsMetadata(v.handle))
		}
	}
}

/// Module printing helpers.
pub mod print {
	/// Target-specific module output helpers.
	pub mod to {
		/// Invokes LLVM `to_file`.
		pub fn file(m *Module, filename [*]u8, error_message *mut ?[*]u8) i32 {
			LLVMPrintModuleToFile(m.handle, filename, error_message)
		}

		/// Invokes LLVM `to_string`.
		pub fn string(m *Module) [*]u8 {
			LLVMPrintModuleToString(m.handle)
		}
	}
}

/// Module and attribute addition helpers.
pub mod add {
	/// Invokes LLVM `function`.
	pub fn function(m *Module, name [*]u8, function_type Type) Value {
		wrap.value(LLVMAddFunction(m.handle, name, function_type.handle))
	}

	/// Invokes LLVM `global`.
	pub fn global(m *Module, ty Type, name [*]u8) Value {
		wrap.value(LLVMAddGlobal(m.handle, ty.handle, name))
	}

	/// Attribute addition helpers.
	pub mod attr {
		/// Invokes LLVM `target_dependent_fn_attr`.
		pub fn target_dependent_fn(fn_val Value, attr [*]u8, val [*]u8) {
			LLVMAddTargetDependentFunctionAttr(fn_val.handle, attr, val);
		}

		/// Invokes LLVM `fn_attr_at_index`.
		pub fn fn_at_index(fn_val Value, idx u32, attr *opaque) {
			LLVMAddAttributeAtIndex(fn_val.handle, idx, attr);
		}

		/// Invokes LLVM `call_site_attr`.
		pub fn call_site(call_val Value, idx u32, attr *opaque) {
			LLVMAddCallSiteAttribute(call_val.handle, idx, attr);
		}
	}
}

/// Invokes LLVM `block_terminator`.
pub fn block_terminator(block *opaque) ?*opaque {
	LLVMGetBasicBlockTerminator(block)
}

/// First-element iteration helpers.
pub mod first {
	/// Invokes LLVM `instruction`.
	pub fn instruction(block *opaque) ?*opaque {
		LLVMGetFirstInstruction(block)
	}

	/// Returns the first function, or null for an empty module.
	pub fn function(m *Module) ?*opaque {
		LLVMGetFirstFunction(m.handle)
	}
}

/// Basic block helpers.
pub mod basic_block {
	/// Invokes LLVM `entry`.
	pub fn entry(fn_val Value) *opaque {
		LLVMGetEntryBasicBlock(fn_val.handle)
	}

	/// Invokes LLVM `append`.
	pub fn append(ctx *Context, function Value, name [*]u8) *opaque {
		LLVMAppendBasicBlockInContext(ctx.handle, function.handle, name)
	}
}

/// Function lookup and iteration helpers.
pub mod fn_iter {
	/// Looks up a function by name and returns null if it is absent.
	pub fn named(m *Module, name [*]u8) ?*opaque {
		LLVMGetNamedFunction(m.handle, name)
	}

	/// Advances the function iterator and returns null at the end.
	pub fn next(fn_val Value) ?*opaque {
		LLVMGetNextFunction(fn_val.handle)
	}
}

/// Invokes LLVM `enum_attr_kind`.
pub fn enum_attr_kind(name [*]u8, slen usize) u32 {
	LLVMGetEnumAttributeKindForName(name, slen)
}

/// Attribute constructors.
pub mod create {
	/// Attribute constructors.
	pub mod attr {
		/// Invokes LLVM `enum_attr`.
		pub fn enum_kind(ctx *Context, kind_id u32, val u64) *opaque {
			LLVMCreateEnumAttribute(ctx.handle, kind_id, val)
		}

		/// Invokes LLVM `type_attr`.
		pub fn ty(ctx *Context, kind_id u32, ty Type) *opaque {
			LLVMCreateTypeAttribute(ctx.handle, kind_id, ty.handle)
		}
	}
}

/// Invokes LLVM `remove_fn_enum_attr_at_index`.
pub fn remove_fn_enum_attr_at_index(fn_val Value, idx u32, kind_id u32) {
	LLVMRemoveEnumAttributeAtIndex(fn_val.handle, idx, kind_id);
}

/// Invokes LLVM `inline_asm`.
pub fn inline_asm(
	ty Type,
	asm_str [*]u8,
	asm_len usize,
	constraints [*]u8,
	constraints_len usize,
	has_side_effects bool,
	is_align_stack bool,
	dialect i32,
	can_throw bool
) Value {
	wrap.value(LLVMGetInlineAsm(
		ty.handle,
		asm_str,
		asm_len,
		constraints,
		constraints_len,
		if has_side_effects { 1 } else { 0 },
		if is_align_stack { 1 } else { 0 },
		dialect,
		if can_throw { 1 } else { 0 }
	))
}

// Type constructors
/// LLVM `type` wrapper operations.
pub mod type {
	/// Invokes LLVM `void_type`.
	pub fn void_type(ctx *Context) Type { wrap.ty(LLVMVoidTypeInContext(ctx.handle)) }
	/// Invokes LLVM `int1`.
	pub fn int1(ctx *Context) Type { wrap.ty(LLVMInt1TypeInContext(ctx.handle)) }
	/// Invokes LLVM `int8`.
	pub fn int8(ctx *Context) Type { wrap.ty(LLVMInt8TypeInContext(ctx.handle)) }
	/// Invokes LLVM `int16`.
	pub fn int16(ctx *Context) Type { wrap.ty(LLVMInt16TypeInContext(ctx.handle)) }
	/// Invokes LLVM `int32`.
	pub fn int32(ctx *Context) Type { wrap.ty(LLVMInt32TypeInContext(ctx.handle)) }
	/// Invokes LLVM `int64`.
	pub fn int64(ctx *Context) Type { wrap.ty(LLVMInt64TypeInContext(ctx.handle)) }
	/// Invokes LLVM `integer`.
	pub fn integer(ctx *Context, bits u32) Type { wrap.ty(LLVMIntTypeInContext(ctx.handle, bits)) }
	/// Invokes LLVM `half`.
	pub fn half(ctx *Context) Type { wrap.ty(LLVMHalfTypeInContext(ctx.handle)) }
	/// Invokes LLVM `float`.
	pub fn float(ctx *Context) Type { wrap.ty(LLVMFloatTypeInContext(ctx.handle)) }
	/// Invokes LLVM `double`.
	pub fn double(ctx *Context) Type { wrap.ty(LLVMDoubleTypeInContext(ctx.handle)) }
	/// Invokes LLVM `fp128`.
	pub fn fp128(ctx *Context) Type { wrap.ty(LLVMFP128TypeInContext(ctx.handle)) }
	/// Struct type helpers.
	pub mod st {
		/// Invokes LLVM `type`.
		pub fn make(ctx *Context, elements ?**opaque, count u32, packed bool) Type {
			let packed_flag = if packed { 1 } else { 0 };
			wrap.ty(LLVMStructTypeInContext(ctx.handle, elements, count, packed_flag))
		}

		/// Invokes LLVM `create_named`.
		pub fn create_named(ctx *Context, name [*]u8) Type {
			wrap.ty(LLVMStructCreateNamed(ctx.handle, name))
		}

		/// Invokes LLVM `set_body`.
		pub fn set_body(st Type, elements ?**opaque, count u32, packed bool) {
			LLVMStructSetBody(st.handle, elements, count, if packed { 1 } else { 0 });
		}
	}
	/// Looks up an identified type and returns null if it is absent.
	pub fn by_name(ctx *Context, name [*]u8) ?*opaque {
		LLVMGetTypeByName2(ctx.handle, name)
	}
	/// Invokes LLVM `pointer`.
	pub fn pointer(ctx *Context, address_space u32) Type {
		wrap.ty(LLVMPointerTypeInContext(ctx.handle, address_space))
	}
	/// Invokes LLVM `function`.
	pub fn function(
		return_type Type,
		parameters ?**opaque,
		parameter_count u32,
		variadic bool
	) Type {
		let v i32 = if variadic { 1 } else { 0 };
		wrap.ty(LLVMFunctionType(return_type.handle, parameters, parameter_count, v))
	}
	/// Invokes LLVM `array`.
	pub fn array(element Type, element_count u64) Type {
		wrap.ty(LLVMArrayType2(element.handle, element_count))
	}
	/// Invokes LLVM `vector`.
	pub fn vector(element Type, element_count u32) Type {
		wrap.ty(LLVMVectorType(element.handle, element_count))
	}
}

// Type methods
/// Invokes LLVM `kind`.
pub fn kind(ty *Type) bind.llvm.TypeKind { LLVMGetTypeKind(ty.handle) }

/// Invokes LLVM `width`.
pub fn width(ty *Type) u32 { LLVMGetIntTypeWidth(ty.handle) }

/// Invokes LLVM `pointer_address_space`.
pub fn pointer_address_space(ty *Type) u32 { LLVMGetPointerAddressSpace(ty.handle) }

// Value methods
/// Invokes LLVM `type_of`.
pub fn type_of(val *Value) Type { wrap.ty(LLVMTypeOf(val.handle)) }

/// Invokes LLVM `linkage`.
pub fn linkage(val *Value) bind.llvm.Linkage { LLVMGetLinkage(val.handle) }

/// Invokes LLVM `visibility`.
pub fn visibility(val *Value) bind.llvm.Visibility { LLVMGetVisibility(val.handle) }

/// Invokes LLVM `is_declaration`.
pub fn is_declaration(val *Value) bool { LLVMIsDeclaration(val.handle) != 0 }

/// Invokes LLVM `param_count`.
pub fn param_count(val *Value) u32 { LLVMCountParams(val.handle) }

/// Invokes LLVM `param`.
pub fn param(val *Value, index u32) Value { wrap.value(LLVMGetParam(val.handle, index)) }

/// Instruction and function inspection helpers.
pub mod inspect {
	/// Returns true if `val` is an LLVM `CallInst`.
	pub fn call_inst(val *Value) bool { LLVMIsACallInst(val.handle) != null }

	/// Returns the number of basic blocks in function `fn_val`.
	pub fn bb_count(fn_val *Value) u32 { LLVMCountBasicBlocks(fn_val.handle) }
}

// Constants
/// LLVM `constant` wrapper operations.
pub mod constant {
	/// Composite constant constructors.
	pub mod composite {
		/// Invokes LLVM `struct_val`.
		pub fn record(ctx *Context, vals **opaque, count u32, packed bool) Value {
			let p = if packed { 1 } else { 0 };
			wrap.value(LLVMConstStructInContext(ctx.handle, vals, count, p))
		}

		/// Invokes LLVM `array_val`.
		pub fn array(elem_ty Type, vals **opaque, length u64) Value {
			wrap.value(LLVMConstArray2(elem_ty.handle, vals, length))
		}
	}
	/// Invokes LLVM `null_value`.
	pub fn null_value(ty Type) Value { wrap.value(LLVMConstNull(ty.handle)) }
	/// Invokes LLVM `integer`.
	pub fn integer(ty Type, value u64, sign_extend bool) Value {
		let s i32 = if sign_extend { 1 } else { 0 };
		wrap.value(LLVMConstInt(ty.handle, value, s))
	}
	/// Invokes LLVM `real`.
	pub fn real(ty Type, value f64) Value { wrap.value(LLVMConstReal(ty.handle, value)) }
	/// Invokes LLVM `undef`.
	pub fn undef(ty Type) Value { wrap.value(LLVMGetUndef(ty.handle)) }
	/// Invokes LLVM `string`.
	pub fn string(ctx *Context, str [*]u8, length usize, dont_null_terminate bool) Value {
		wrap.value(
			LLVMConstStringInContext2(
				ctx.handle,
				str,
				length,
				if dont_null_terminate { 1 } else { 0 }
			)
		)
	}
	/// Invokes LLVM `is_constant_int`.
	pub fn is_constant_int(val Value) bool { LLVMIsAConstantInt(val.handle) != null }
	/// Integer constant value helpers.
	pub mod integer {
		/// Invokes LLVM `unsigned`.
		pub fn unsigned(val Value) u64 { LLVMConstIntGetZExtValue(val.handle) }

		/// Invokes LLVM `signed`.
		pub fn signed(val Value) i64 { LLVMConstIntGetSExtValue(val.handle) }
	}
}
