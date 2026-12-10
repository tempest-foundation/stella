mod bind.llvm.analysis.verify;
import "./core.sl";
import "./llvm.sl";

$[fn.abi(c), link.name]
extern fn LLVMVerifyModule(
	module *opaque,
	action bind.llvm.VerifierFailureAction,
	error_message *mut ?[*]u8
) i32;

$[fn.abi(c), link.name]
extern fn LLVMVerifyFunction(function *opaque, action bind.llvm.VerifierFailureAction) i32;

/// Verifies an LLVM module using the requested failure action.
pub fn module(
	m *bind.llvm.core.Module,
	action bind.llvm.VerifierFailureAction,
	error_message *mut ?[*]u8
) i32 {
	LLVMVerifyModule(m.handle, action, error_message)
}

/// Verifies an LLVM function using the requested failure action.
pub fn function(fn_val bind.llvm.core.Value, action bind.llvm.VerifierFailureAction) i32 {
	LLVMVerifyFunction(fn_val.handle, action)
}
