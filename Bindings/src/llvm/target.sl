mod bind.llvm.target;
import "./core.sl";
import "./llvm.sl";

/// Managed handle wrapping an LLVMTargetRef.
pub struct Target {
	pub handle *opaque
}

/// Managed handle wrapping an LLVMTargetMachineRef.
pub struct TargetMachine {
	pub handle *opaque
}

/// Managed handle wrapping an LLVMTargetDataRef.
pub struct TargetData {
	pub handle *opaque
}

impl bind.llvm.Disposable for TargetMachine {
	fn dispose(self *Self) {
		LLVMDisposeTargetMachine(self.handle);
	}
}

impl bind.llvm.Disposable for TargetData {
	fn dispose(self *Self) {
		LLVMDisposeTargetData(self.handle);
	}
}

/// Handle wrapping helpers for LLVM target objects.
pub mod wrap {
	/// Wraps a raw `LLVMTargetRef` pointer.
	pub fn target(raw *opaque) Target {
		.{ handle = raw }
	}

	/// Wraps a raw `LLVMTargetMachineRef` pointer.
	pub fn machine(raw *opaque) TargetMachine {
		.{ handle = raw }
	}

	/// Wraps a raw `LLVMTargetDataRef` pointer.
	pub fn data(raw *opaque) TargetData {
		.{ handle = raw }
	}
}

$[fn.abi(c), link.name]
extern fn LLVMGetTargetFromTriple(
	triple [*]u8,
	target *mut ?*opaque,
	error_message *mut ?[*]u8
) i32;

$[fn.abi(c), link.name]
extern fn LLVMGetTargetName(target *opaque) [*]u8;

$[fn.abi(c), link.name]
extern fn LLVMGetTargetDescription(target *opaque) [*]u8;

$[fn.abi(c), link.name]
extern fn LLVMTargetHasJIT(target *opaque) i32;

$[fn.abi(c), link.name]
extern fn LLVMTargetHasTargetMachine(target *opaque) i32;

$[fn.abi(c), link.name]
extern fn LLVMTargetHasAsmBackend(target *opaque) i32;

$[fn.abi(c), link.name]
extern fn LLVMCreateTargetMachine(
	target *opaque,
	triple [*]u8,
	cpu [*]u8,
	features [*]u8,
	level bind.llvm.CodeGenOptLevel,
	relocation bind.llvm.RelocMode,
	code_model bind.llvm.CodeModel
) ?*opaque;

$[fn.abi(c), link.name]
extern fn LLVMDisposeTargetMachine(machine *opaque);

$[fn.abi(c), link.name]
extern fn LLVMCreateTargetDataLayout(machine *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMTargetMachineEmitToFile(
	machine *opaque,
	module *opaque,
	filename [*]u8,
	file_type bind.llvm.CodeGenFileType,
	error_message *mut ?[*]u8
) i32;

$[fn.abi(c), link.name]
extern fn LLVMGetTargetMachineCPU(machine *opaque) [*]u8;

$[fn.abi(c), link.name]
extern fn LLVMGetTargetMachineFeatureString(machine *opaque) [*]u8;

$[fn.abi(c), link.name]
extern fn LLVMCreateTargetData(layout [*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMDisposeTargetData(data *opaque);

$[fn.abi(c), link.name]
extern fn LLVMSetModuleDataLayout(module *opaque, data *opaque);

$[fn.abi(c), link.name]
extern fn LLVMGetModuleDataLayout(module *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn LLVMPointerSize(data *opaque) u32;

$[fn.abi(c), link.name]
extern fn LLVMABISizeOfType(data *opaque, ty *opaque) u64;

$[fn.abi(c), link.name]
extern fn LLVMABIAlignmentOfType(data *opaque, ty *opaque) u32;

$[fn.abi(c), link.name]
extern fn LLVMOffsetOfElement(data *opaque, struct_ty *opaque, element u32) u64;

$[fn.abi(c), link.name]
extern fn LLVMCreatePassBuilderOptions() *opaque;

$[fn.abi(c), link.name]
extern fn LLVMDisposePassBuilderOptions(opts *opaque);

$[fn.abi(c), link.name]
extern fn LLVMRunPasses(m *opaque, passes [*]u8, tm *opaque, opts *opaque) ?*opaque;

$[fn.abi(c), link.name]
extern fn LLVMGetErrorMessage(err *opaque) *mut u8;

$[fn.abi(c), link.name]
extern fn LLVMDisposeErrorMessage(msg *mut u8);

$[fn.abi(c), link.name]
extern fn LLVMGetDefaultTargetTriple() [*]u8;

$[fn.abi(c), link.name]
extern fn LLVMNormalizeTargetTriple(triple [*]u8) [*]u8;

$[fn.abi(c), link.name]
extern fn LLVMGetHostCPUName() [*]u8;

$[fn.abi(c), link.name]
extern fn LLVMGetHostCPUFeatures() [*]u8;

$[fn.abi(c), link.name]
extern fn LLVMInitializeX86TargetInfo();

$[fn.abi(c), link.name]
extern fn LLVMInitializeX86Target();

$[fn.abi(c), link.name]
extern fn LLVMInitializeX86TargetMC();

$[fn.abi(c), link.name]
extern fn LLVMInitializeX86AsmPrinter();

$[fn.abi(c), link.name]
extern fn LLVMInitializeX86AsmParser();

$[fn.abi(c), link.name]
extern fn LLVMInitializeAArch64TargetInfo();

$[fn.abi(c), link.name]
extern fn LLVMInitializeAArch64Target();

$[fn.abi(c), link.name]
extern fn LLVMInitializeAArch64TargetMC();

$[fn.abi(c), link.name]
extern fn LLVMInitializeAArch64AsmPrinter();

$[fn.abi(c), link.name]
extern fn LLVMInitializeAArch64AsmParser();

$[fn.abi(c), link.name]
extern fn LLVMInitializeRISCVTargetInfo();

$[fn.abi(c), link.name]
extern fn LLVMInitializeRISCVTarget();

$[fn.abi(c), link.name]
extern fn LLVMInitializeRISCVTargetMC();

$[fn.abi(c), link.name]
extern fn LLVMInitializeRISCVAsmPrinter();

$[fn.abi(c), link.name]
extern fn LLVMInitializeRISCVAsmParser();

/// LLVM `discover` wrapper operations.
pub mod discover {
	/// TargetMachine constructors.
	pub mod from {
		/// Invokes LLVM `triple`.
		pub fn triple(
			triple [*]u8,
			target_out *mut Target,
			error_message *mut ?[*]u8
		) i32 {
			let mut raw ?*opaque = null;
			let res = LLVMGetTargetFromTriple(triple, &raw, error_message);
			if raw != null {
				target_out.handle = raw;
			}
			res
		}

		/// Invokes LLVM `module`.
		pub fn module(m *bind.llvm.core.Module) TargetData {
			wrap.data(LLVMGetModuleDataLayout(m.handle))
		}
	}
	/// Invokes LLVM `name`.
	pub fn name(t *Target) [*]u8 { LLVMGetTargetName(t.handle) }
	/// Invokes LLVM `description`.
	pub fn description(t *Target) [*]u8 { LLVMGetTargetDescription(t.handle) }
	/// Target capability queries.
	pub mod has {
		/// Invokes LLVM `jit`.
		pub fn jit(t *Target) bool { LLVMTargetHasJIT(t.handle) != 0 }

		/// Invokes LLVM `machine`.
		pub fn machine(t *Target) bool { LLVMTargetHasTargetMachine(t.handle) != 0 }

		/// Invokes LLVM `asm_backend`.
		pub fn asm_backend(t *Target) bool { LLVMTargetHasAsmBackend(t.handle) != 0 }
	}
}

/// LLVM `machine` wrapper operations.
pub mod machine {
	/// Creates a target machine, or returns null if the target cannot provide one.
	pub fn create(
		t *Target,
		triple [*]u8,
		cpu [*]u8,
		features [*]u8,
		level bind.llvm.CodeGenOptLevel,
		relocation bind.llvm.RelocMode,
		code_model bind.llvm.CodeModel
	) ?*opaque {
		LLVMCreateTargetMachine(t.handle, triple, cpu, features, level, relocation, code_model)
	}
	/// Invokes LLVM `data_layout`.
	pub fn data_layout(tm *TargetMachine) TargetData {
		wrap.data(LLVMCreateTargetDataLayout(tm.handle))
	}
	/// Invokes LLVM `emit_to_file`.
	pub fn emit_to_file(
		tm *TargetMachine,
		m *bind.llvm.core.Module,
		filename [*]u8,
		file_type bind.llvm.CodeGenFileType,
		error_message *mut ?[*]u8
	) i32 {
		LLVMTargetMachineEmitToFile(tm.handle, m.handle, filename, file_type, error_message)
	}
	/// Invokes LLVM `cpu`.
	pub fn cpu(tm *TargetMachine) [*]u8 {
		LLVMGetTargetMachineCPU(tm.handle)
	}
	/// Invokes LLVM `feature_string`.
	pub fn feature_string(tm *TargetMachine) [*]u8 {
		LLVMGetTargetMachineFeatureString(tm.handle)
	}
}

/// LLVM `data` wrapper operations.
pub mod data {
	/// Invokes LLVM `create`.
	pub fn create(layout [*]u8) TargetData { wrap.data(LLVMCreateTargetData(layout)) }
	/// Invokes LLVM `set_module`.
	pub fn set_module(m *bind.llvm.core.Module, td *TargetData) {
		LLVMSetModuleDataLayout(m.handle, td.handle);
	}
	/// Invokes LLVM `pointer_size`.
	pub fn pointer_size(td *TargetData) u32 { LLVMPointerSize(td.handle) }
	/// ABI size and alignment queries.
	pub mod abi {
		/// Invokes LLVM `size`.
		pub fn size(td *TargetData, ty bind.llvm.core.Type) u64 {
			LLVMABISizeOfType(td.handle, ty.handle)
		}

		/// Invokes LLVM `alignment`.
		pub fn alignment(td *TargetData, ty bind.llvm.core.Type) u32 {
			LLVMABIAlignmentOfType(td.handle, ty.handle)
		}
	}
	/// Invokes LLVM `offset_of_element`.
	pub fn offset_of_element(td *TargetData, struct_ty bind.llvm.core.Type, element u32) u64 {
		LLVMOffsetOfElement(td.handle, struct_ty.handle, element)
	}
}

/// LLVM `passes` wrapper operations.
pub mod passes {
	/// Invokes LLVM `run`.
	pub fn run(
		m *bind.llvm.core.Module,
		passes_str [*]u8,
		tm *TargetMachine,
		error_message ?*mut ?*mut u8
	) i32 {
		let pb_opts *opaque = LLVMCreatePassBuilderOptions();
		let err ?*opaque = LLVMRunPasses(m.handle, passes_str, tm.handle, pb_opts);
		LLVMDisposePassBuilderOptions(pb_opts);
		if err != null {
			let message *mut u8 = LLVMGetErrorMessage(err);
			if error_message != null {
				*error_message = message;
			} else {
				LLVMDisposeErrorMessage(message);
			}
			return 1;
		}
		0
	}
	/// Invokes LLVM `dispose_error_message`.
	pub fn dispose_error_message(msg *mut u8) {
		LLVMDisposeErrorMessage(msg);
	}
}

/// LLVM `host` wrapper operations.
pub mod host {
	/// Target triple helpers.
	pub mod triple {
		/// Returns an LLVM-owned copy of the normalized target triple.
		pub fn normalize(triple [*]u8) [*]u8 { LLVMNormalizeTargetTriple(triple) }

		/// Invokes LLVM `default`.
		pub fn default() [*]u8 { LLVMGetDefaultTargetTriple() }
	}
	/// Host CPU queries.
	pub mod cpu {
		/// Invokes LLVM `name`.
		pub fn name() [*]u8 { LLVMGetHostCPUName() }

		/// Invokes LLVM `features`.
		pub fn features() [*]u8 { LLVMGetHostCPUFeatures() }
	}
	/// Invokes LLVM `init_all`.
	pub fn init_all() {
		LLVMInitializeX86TargetInfo();
		LLVMInitializeX86Target();
		LLVMInitializeX86TargetMC();
		LLVMInitializeX86AsmPrinter();
		LLVMInitializeX86AsmParser();
		LLVMInitializeAArch64TargetInfo();
		LLVMInitializeAArch64Target();
		LLVMInitializeAArch64TargetMC();
		LLVMInitializeAArch64AsmPrinter();
		LLVMInitializeAArch64AsmParser();
		LLVMInitializeRISCVTargetInfo();
		LLVMInitializeRISCVTarget();
		LLVMInitializeRISCVTargetMC();
		LLVMInitializeRISCVAsmPrinter();
		LLVMInitializeRISCVAsmParser();
	}
}
